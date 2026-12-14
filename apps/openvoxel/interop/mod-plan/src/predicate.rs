//! Deliberately narrow numeric comparisons, not a loader version solver.
use serde::Serialize;
use std::cmp::Ordering;

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Verdict {
    Matches,
    Outside,
    Unknown,
}

fn numbers(s: &str) -> Option<Vec<u32>> {
    let mut parts = Vec::new();
    for part in s.split('.') {
        if parts.len() == 4
            || part.is_empty()
            || (part.len() > 1 && part.starts_with('0'))
            || !part.bytes().all(|b| b.is_ascii_digit())
        {
            return None;
        }
        parts.push(part.parse().ok()?);
    }
    Some(parts)
}

fn test(version: Option<&[u32]>, term: &str) -> Option<bool> {
    if term == "*" {
        return Some(true);
    }
    let supplied = version?;
    if let Some((prefix, "x" | "X" | "*")) = term.rsplit_once('.') {
        let prefix = numbers(prefix)?;
        if prefix.len() > 3 || supplied.len() <= prefix.len() {
            return None;
        }
        return Some(supplied.starts_with(&prefix));
    }
    let op = [">=", "<=", ">", "<", "="]
        .into_iter()
        .find(|s| term.starts_with(s))
        .unwrap_or("");
    let wanted = numbers(&term[op.len()..])?;
    let common = wanted.len().min(supplied.len());
    let order = supplied[..common].cmp(&wanted[..common]);
    // A prefix tie could depend on implicit zero padding or exact arity.
    if order == Ordering::Equal && wanted.len() != supplied.len() {
        return None;
    }
    Some(match op {
        ">=" => !order.is_lt(),
        "<=" => !order.is_gt(),
        "<" => order.is_lt(),
        ">" => order.is_gt(),
        _ => order.is_eq(),
    })
}

pub fn evaluate(declared_version: Option<&str>, alternatives: &[String]) -> Verdict {
    let parsed = declared_version.and_then(numbers);
    let mut unknown = alternatives.is_empty();
    for alternative in alternatives {
        let mut all = true;
        let mut complete = false;
        for term in alternative.split_ascii_whitespace() {
            let Some(matched) = test(parsed.as_deref(), term) else {
                complete = false;
                break;
            };
            complete = true;
            all &= matched;
        }
        if complete && all {
            return Verdict::Matches;
        }
        unknown |= !complete;
    }
    if unknown {
        Verdict::Unknown
    } else {
        Verdict::Outside
    }
}

#[cfg(test)]
mod tests {
    use super::{Verdict::*, evaluate};

    fn compare(version: Option<&str>, expr: &[&str]) -> super::Verdict {
        evaluate(
            version,
            &expr.iter().map(|s| s.to_string()).collect::<Vec<_>>(),
        )
    }

    #[test]
    fn numerical_and_disjunctions() {
        assert_eq!(compare(Some("1.10.4"), &[">=1.9.1 <2"]), Matches);
        assert_eq!(compare(Some("1.9.9"), &[">1.10.0", "=1.9.9"]), Matches);
        assert_eq!(compare(Some("3.2"), &["1.x", "2.X", "<2"]), Outside);
        assert_eq!(compare(Some("2.0.1"), &["<2.0.1", ">2.0.1"]), Outside);
        assert_eq!(compare(Some("2.0.1"), &["<=2.0.1"]), Matches);
        assert_eq!(compare(Some("1.21.5"), &["1.20.*", "1.21.x"]), Matches);
        assert_eq!(compare(Some("4.1.0"), &["^4", "4.1.0"]), Matches);
    }

    #[test]
    fn opaque_inputs_never_guess() {
        for version in [
            "1.0-pre",
            "1.0+meta",
            "+1",
            "01.0",
            "0.1.2.3.4",
            "4294967296",
        ] {
            assert_eq!(compare(Some(version), &[version]), Unknown);
            assert_eq!(compare(Some(version), &["*"]), Matches);
        }
        for spec in [
            "1.0",
            ">=1",
            "^1",
            "~1.0",
            ">0 || <2",
            ">=1.0.0 <broken",
            "1.x.x",
            "",
        ] {
            assert_eq!(compare(Some("1.0.0"), &[spec]), Unknown, "{spec}");
        }
        assert_eq!(compare(Some("2.0.0"), &["1.2.3", "???"]), Unknown);
        assert_eq!(compare(None, &[">1"]), Unknown);
        assert_eq!(compare(None, &["*"]), Matches);
    }
}
