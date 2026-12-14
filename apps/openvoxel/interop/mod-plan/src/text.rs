use crate::plan::Plan;
use crate::predicate::Verdict;
use std::io::{self, Write};

fn quoted(s: &str) -> String {
    format!("\"{}\"", s.escape_default())
}

fn numbers(indices: &[usize]) -> String {
    indices
        .iter()
        .map(|i| format!("#{i}"))
        .collect::<Vec<_>>()
        .join(", ")
}

pub fn write(plan: &Plan<'_>, out: &mut impl Write) -> io::Result<()> {
    let s = &plan.summary;
    writeln!(out, "NATIVE PORT REVIEW   |   {} inputs", s.inputs)?;
    writeln!(out, "{}\n{}\n", plan.boundary, plan.native_surface)?;
    writeln!(
        out,
        "Unsupported {}   Undetermined {}   Not assessed {}",
        s.unsupported, s.undetermined, s.not_assessed
    )?;
    writeln!(
        out,
        "{} declarations   {} client/server checks",
        s.declarations, s.scoped_checks
    )?;
    writeln!(
        out,
        "Required missing {}   Outside range {}   Ambiguous {}   Unknown predicates {}",
        s.missing_required, s.required_outside_range, s.ambiguous, s.unknown_predicates
    )?;
    writeln!(
        out,
        "Matched breaks {}   Matched conflicts {}   Optional missing {}   Optional outside range {}",
        s.matched_breaks, s.matched_conflicts, s.missing_optional, s.optional_outside_range
    )?;
    if s.unknown_predicates > 0 {
        writeln!(
            out,
            "Review uncertain constraints. Aliases carry no independent version in this report."
        )?;
    }
    if s.ambiguous > 0 {
        writeln!(
            out,
            "Multiple declarations share an active ID. No provider was selected for those checks."
        )?;
    }
    for (capability, inputs) in &plan.capability_inputs {
        if inputs.len() > 1 {
            writeln!(
                out,
                "Shared concern   {}   {}",
                capability.replace('_', " "),
                numbers(inputs)
            )?;
        }
    }
    for (id, providers) in &plan.repeated_ids {
        writeln!(out, "Repeated ID {id}   {}", numbers(providers))?;
    }
    if !plan.required_reference_cycles.is_empty() {
        writeln!(
            out,
            "Cycle groups describe unique required ID references. Check ranges separately."
        )?;
    }
    for cycle in &plan.required_reference_cycles {
        writeln!(
            out,
            "Required reference cycle ({})   {}",
            cycle.environment,
            numbers(&cycle.inputs)
        )?;
    }
    for item in &plan.inputs {
        writeln!(
            out,
            "\n#{}   report {} / archive {}   {}   {}",
            item.index,
            item.source,
            item.archive,
            item.status.replace('_', " "),
            item.compatibility.replace('_', " ")
        )?;
        if let (Some(id), Some(version)) = (item.id, item.declared_version) {
            writeln!(
                out,
                "  {id} {}   environments {}",
                quoted(version),
                item.environments.join(", ")
            )?;
            if !item.provides.is_empty() {
                writeln!(out, "  Also declares {}", item.provides.join(", "))?;
            }
        }
        for need in &item.needs {
            writeln!(
                out,
                "  {} ({})   {}",
                need.capability.replace('_', " "),
                need.observed,
                need.limitation
            )?;
        }
        for dep in &item.dependencies {
            let choices = dep
                .alternatives
                .iter()
                .map(|s| quoted(s))
                .collect::<Vec<_>>()
                .join(" or ");
            writeln!(out, "  {} {}   {}", dep.kind, dep.id, choices)?;
            for check in &dep.checks {
                write!(
                    out,
                    "    {}   {}",
                    check.environment,
                    check.result.replace('_', " ")
                )?;
                for candidate in &check.candidates {
                    let verdict = match candidate.predicate {
                        Verdict::Matches => "matches",
                        Verdict::Outside => "outside",
                        Verdict::Unknown => "unknown",
                    };
                    write!(
                        out,
                        "   #{} via {} ({verdict})",
                        candidate.input, candidate.via
                    )?;
                }
                if check.candidates.is_empty() && !dep.declared_by.is_empty() {
                    write!(
                        out,
                        "   declared for another environment by {}",
                        numbers(&dep.declared_by)
                    )?;
                }
                writeln!(out)?;
            }
        }
    }
    Ok(())
}
