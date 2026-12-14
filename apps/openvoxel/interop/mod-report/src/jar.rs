//! Read only selected main-section JAR headers. Continuations are joined as
//! bytes before UTF-8 decoding because a fold may split a multibyte character.
use crate::{Check, Problem, archive::is_plain};
use std::collections::{BTreeMap, BTreeSet};

pub(crate) type Headers = BTreeMap<String, String>;

fn field(line: &[u8], seen: &mut BTreeSet<String>, selected: &mut Headers) -> Check<()> {
    let separator = line
        .iter()
        .position(|byte| *byte == b':')
        .ok_or_else(|| Problem::invalid("Missing colon in JAR manifest header."))?;
    let key = &line[..separator];
    let value = line[separator + 1..]
        .strip_prefix(b" ")
        .ok_or_else(|| Problem::invalid("Missing space after JAR header name."))?;
    if key.is_empty()
        || key.len() > 70
        || !key[0].is_ascii_alphanumeric()
        || !key
            .iter()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'-' | b'_'))
    {
        return Err(Problem::invalid("Invalid JAR header name."));
    }
    let name = String::from_utf8_lossy(key).to_ascii_lowercase();
    if !seen.insert(name.clone()) {
        return Err(Problem::ambiguous("Repeated main-section JAR header."));
    }
    if seen.len() > 256 {
        return Err(Problem::limit("More than 256 main-section JAR headers."));
    }
    if matches!(
        name.as_str(),
        "manifest-version"
            | "main-class"
            | "premain-class"
            | "agent-class"
            | "tweakclass"
            | "mixinconfigs"
            | "fmlcoreplugin"
            | "implementation-title"
    ) {
        if value.len() > 4096 {
            return Err(Problem::limit("A selected JAR header exceeds 4 KiB."));
        }
        let value =
            std::str::from_utf8(value).map_err(|_| Problem::invalid("Non-UTF-8 JAR metadata."))?;
        if !is_plain(value) {
            return Err(Problem::invalid(
                "Control characters in selected JAR metadata.",
            ));
        }
        selected.insert(name, value.to_owned());
    }
    Ok(())
}

pub(crate) fn parse(bytes: &[u8]) -> Check<Headers> {
    let mut selected = BTreeMap::new();
    let mut seen = BTreeSet::new();
    let mut header = Vec::new();
    let mut tail = bytes;
    while !tail.is_empty() {
        let index = tail
            .iter()
            .position(|c| matches!(c, b'\n' | b'\r'))
            .unwrap_or(tail.len());
        let line = &tail[..index];
        tail = &tail[index..];
        tail = tail.strip_prefix(b"\r").unwrap_or(tail);
        tail = tail.strip_prefix(b"\n").unwrap_or(tail);
        if line.is_empty() {
            break;
        }
        if let Some(rest) = line.strip_prefix(b" ") {
            if header.is_empty() {
                return Err(Problem::invalid("Orphan JAR header continuation."));
            }
            header.extend_from_slice(rest);
        } else {
            if !header.is_empty() {
                field(&header, &mut seen, &mut selected)?;
            }
            header.clear();
            header.extend_from_slice(line);
        }
    }
    if !header.is_empty() {
        field(&header, &mut seen, &mut selected)?;
    }
    Ok(selected)
}
