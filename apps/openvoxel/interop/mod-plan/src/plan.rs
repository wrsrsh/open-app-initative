//! Build independent client and server views. Only top-level declarations
//! become candidates. No implicit loader, runtime or bundled dependency.
use crate::capability::{self, Need};
use crate::input::{Fabric, MAX_INPUTS, Record};
use crate::predicate::{self, Verdict};
use serde::Serialize;
use std::collections::BTreeMap;

type Index<'a> = BTreeMap<&'a str, Vec<usize>>;

#[derive(Serialize)]
pub struct Plan<'a> {
    pub plan_version: u8,
    pub source_report_version: u8,
    pub boundary: &'static str,
    pub native_surface: &'static str,
    pub observer_events: [&'static str; 5],
    pub capability_inputs: BTreeMap<&'static str, Vec<usize>>,
    pub summary: Summary,
    pub repeated_ids: Index<'a>,
    pub required_reference_cycles: Vec<Cycle>,
    pub inputs: Vec<Item<'a>>,
}

#[derive(Default, Serialize)]
pub struct Summary {
    pub inputs: usize,
    pub unsupported: usize,
    pub undetermined: usize,
    pub not_assessed: usize,
    pub declarations: usize,
    pub scoped_checks: usize,
    pub missing_required: usize,
    pub required_outside_range: usize,
    pub missing_optional: usize,
    pub optional_outside_range: usize,
    pub matched_breaks: usize,
    pub matched_conflicts: usize,
    pub ambiguous: usize,
    pub unknown_predicates: usize,
}

#[derive(Serialize)]
pub struct Item<'a> {
    pub index: usize,
    pub source: usize,
    pub archive: usize,
    pub status: &'a str,
    pub compatibility: &'a str,
    pub id: Option<&'a str>,
    pub declared_version: Option<&'a str>,
    pub provides: &'a [String],
    pub environments: &'a [String],
    pub needs: Vec<Need>,
    pub dependencies: Vec<Dependency<'a>>,
}

#[derive(Serialize)]
pub struct Dependency<'a> {
    pub kind: &'a str,
    pub id: &'a str,
    pub alternatives: &'a [String],
    // Includes providers whose environment is disjoint from the requester.
    pub declared_by: Vec<usize>,
    pub checks: Vec<Check>,
}

#[derive(Serialize)]
pub struct Check {
    pub environment: &'static str,
    pub result: &'static str,
    pub candidates: Vec<Candidate>,
}

#[derive(Serialize)]
pub struct Candidate {
    pub input: usize,
    pub via: &'static str,
    pub predicate: Verdict,
}

#[derive(Serialize, PartialEq, Debug)]
pub struct Cycle {
    pub environment: &'static str,
    pub inputs: Vec<usize>,
}

struct Graph {
    side: &'static str,
    edges: [[bool; MAX_INPUTS]; MAX_INPUTS],
}

impl Graph {
    fn new(side: &'static str) -> Self {
        Self {
            side,
            edges: [[false; MAX_INPUTS]; MAX_INPUTS],
        }
    }

    fn add(&mut self, from: usize, to: usize) {
        self.edges[from - 1][to - 1] = true;
    }

    // The report caps the graph at 16 nodes. Compute transitive closure,
    // then group mutually reachable vertices, including explicit self-loops.
    fn cycles(mut self) -> Vec<Cycle> {
        for through in 0..MAX_INPUTS {
            let via = self.edges[through];
            for edges in &mut self.edges {
                if edges[through] {
                    for (dst, reachable) in edges.iter_mut().zip(via) {
                        *dst |= reachable;
                    }
                }
            }
        }
        let mut cycles = Vec::new();
        let mut seen = [false; MAX_INPUTS];
        for (v, edges) in self.edges.iter().enumerate() {
            if seen[v] || !edges[v] {
                continue;
            }
            let mut members = Vec::new();
            for (other, &here) in edges.iter().enumerate() {
                if here && self.edges[other][v] {
                    seen[other] = true;
                    members.push(other + 1);
                }
            }
            cycles.push(Cycle {
                environment: self.side,
                inputs: members,
            });
        }
        cycles
    }
}

fn active(f: &Fabric, side: &str) -> bool {
    f.environment
        .iter()
        .any(|value| value == "*" || value == side)
}

fn index(records: &[Record]) -> Index<'_> {
    let mut index = Index::new();
    for (i, record) in records.iter().enumerate() {
        if let Some(f) = record.fabric() {
            for id in std::iter::once(&f.id).chain(&f.provides) {
                index.entry(id.as_str()).or_default().push(i + 1);
            }
        }
    }
    index
}

fn decision(kind: &str, options: &[Candidate], totals: &mut Summary) -> &'static str {
    totals.scoped_checks += 1;
    let single = match options {
        [] => {
            return match kind {
                "depends" => {
                    totals.missing_required += 1;
                    "missing_required"
                }
                "suggests" | "recommends" => {
                    totals.missing_optional += 1;
                    "missing_optional"
                }
                _ => "no_active_provider",
            };
        }
        [only] => only.predicate,
        _ => {
            totals.ambiguous += 1;
            return "ambiguous_providers";
        }
    };
    match (kind, single) {
        (_, Verdict::Unknown) => {
            totals.unknown_predicates += 1;
            "unknown_predicate"
        }
        ("breaks", Verdict::Matches) => {
            totals.matched_breaks += 1;
            "matched_breaks"
        }
        ("conflicts", Verdict::Matches) => {
            totals.matched_conflicts += 1;
            "matched_conflicts"
        }
        (_, Verdict::Matches) => "declaration_matches",
        ("depends", Verdict::Outside) => {
            totals.required_outside_range += 1;
            "required_outside_range"
        }
        ("suggests" | "recommends", Verdict::Outside) => {
            totals.optional_outside_range += 1;
            "optional_outside_range"
        }
        (_, Verdict::Outside) => "outside_negative_range",
    }
}

impl Dependency<'_> {
    fn evaluate(
        &mut self,
        records: &[Record],
        from: usize,
        graph: &mut Graph,
        totals: &mut Summary,
    ) {
        let candidates: Vec<_> = self
            .declared_by
            .iter()
            .filter_map(|&input| {
                let f = records[input - 1].fabric()?;
                if !active(f, graph.side) {
                    return None;
                }
                let primary = self.id == f.id;
                // The v1 report has no version attached to an alias.
                let version = primary.then_some(f.version.as_str());
                Some(Candidate {
                    input,
                    via: if primary { "primary" } else { "alias" },
                    predicate: predicate::evaluate(version, self.alternatives),
                })
            })
            .collect();
        if self.kind == "depends"
            && let [one] = candidates.as_slice()
        {
            graph.add(from, one.input);
        }
        self.checks.push(Check {
            environment: graph.side,
            result: decision(self.kind, &candidates, totals),
            candidates,
        });
    }
}

pub fn build(records: &[Record]) -> Plan<'_> {
    let declarations = index(records);
    let mut graphs = [Graph::new("client"), Graph::new("server")];
    let mut summary = Summary {
        inputs: records.len(),
        ..Summary::default()
    };
    let mut inputs = Vec::new();
    for (i, record) in records.iter().enumerate() {
        let f = record.fabric();
        let mut item = Item {
            index: i + 1,
            source: record.source,
            archive: record.archive,
            status: &record.item.status,
            compatibility: &record.item.compatibility,
            id: f.map(|m| m.id.as_str()),
            declared_version: f.map(|m| m.version.as_str()),
            provides: f.map_or(&[], |m| &m.provides),
            environments: f.map_or(&[], |m| &m.environment),
            needs: capability::needs(record),
            dependencies: Vec::new(),
        };
        match item.compatibility {
            "unsupported" => summary.unsupported += 1,
            "undetermined" => summary.undetermined += 1,
            _ => summary.not_assessed += 1,
        }
        if let Some(f) = f {
            for kind in ["depends", "breaks", "conflicts", "recommends", "suggests"] {
                let Some(entries) = f.dependencies.0.get(kind) else {
                    continue;
                };
                for (id, alternatives) in &entries.0 {
                    let mut dependency = Dependency {
                        kind,
                        id,
                        alternatives,
                        declared_by: Vec::new(),
                        checks: Vec::new(),
                    };
                    if let Some(providers) = declarations.get(id.as_str()) {
                        dependency.declared_by.clone_from(providers);
                    }
                    summary.declarations += 1;
                    for graph in &mut graphs {
                        if active(f, graph.side) {
                            dependency.evaluate(records, i + 1, graph, &mut summary);
                        }
                    }
                    item.dependencies.push(dependency);
                }
            }
        }
        inputs.push(item);
    }
    let mut capability_inputs = BTreeMap::new();
    for item in &inputs {
        for need in &item.needs {
            capability_inputs
                .entry(need.capability)
                .or_insert_with(Vec::new)
                .push(item.index);
        }
    }
    Plan {
        plan_version: 1,
        source_report_version: 1,
        boundary: capability::LIMITS,
        native_surface: capability::SURFACE,
        observer_events: [
            "join",
            "position",
            "keepalive",
            "configuration",
            "disconnect",
        ],
        capability_inputs,
        summary,
        repeated_ids: declarations
            .into_iter()
            .filter(|(_, v)| v.len() > 1)
            .collect(),
        required_reference_cycles: graphs.into_iter().flat_map(Graph::cycles).collect(),
        inputs,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn mutually_reachable_members_once_and_no_dangling_vertices() {
        let mut graph = Graph::new("client");
        for (from, to) in [(1, 2), (2, 4), (4, 1), (4, 3), (5, 5), (6, 2)] {
            graph.add(from, to);
        }
        assert_eq!(
            graph.cycles(),
            vec![
                Cycle {
                    environment: "client",
                    inputs: vec![1, 2, 4]
                },
                Cycle {
                    environment: "client",
                    inputs: vec![5]
                },
            ]
        );
    }
}
