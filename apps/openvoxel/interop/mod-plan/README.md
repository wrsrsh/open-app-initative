# Native extension planning from inspection reports

`voxel-mod-plan` reads version 1 JSON from [voxel-mod-report](../mod-report/README.md). It groups work a native implementation would need, checks declared dependencies against the supplied inputs, and retains the inspection status of every row. It never follows paths inside a report, opens an archive, loads code, starts a JVM or contacts a service.

**A matching declaration does not make a mod runnable.** Files assessed as `unsupported` stay unsupported. An `undetermined` assessment remains unknown. Rejected inputs keep their original status and `not_assessed` compatibility. This tool issues no executable port, loader decision, security verdict or certification. See the [capability matrix](../mod-report/capabilities.md) for the three inspected artifacts and a native extension tested on real client telemetry.

## Run offline

Use Rust 1.89 or newer with the locked crates already in the Cargo cache. Start in `apps/openvoxel/interop/mod-plan`. The example uses an isolated temporary build directory.

```sh
set -eu
umask 077
work=$(mktemp -d)
export CARGO_TARGET_DIR="$work/target"
cargo build --offline --frozen --release
plan="$CARGO_TARGET_DIR/release/voxel-mod-plan"
"$plan" examples/workshop.json
"$plan" --json --output "$work/plan.json" < examples/workshop.json
```

Pass several reports to plan a combined set, preserving argument and archive order. To read a file beginning with a dash, use `--` before the report paths. A single `-` reads stdin. With no report argument the planner also reads stdin.

```sh
"$plan" "/path/to/client inspection.json" "/path/to/shared inspection.json"
"$plan" --json --output "$work/combined.json" -- base.json additional.json
```

The planner reads a maximum of 16 reports with **16 total archive rows** and 8 MiB of input JSON combined. Each report must contain at least one row. Only regular files and explicit stdin are accepted. Report file symlinks are refused. On Unix a new output file is created with mode 0600. Existing files and symlinks are never overwritten. If disk output fails, discard any incomplete file. Keep output private. IDs and version requirements may identify dependencies even though source paths, original reasons, class names and archive member paths are omitted.

| Exit | Meaning |
| --- | --- |
| 0 | A plan was emitted, including any missing dependencies and rejected inspections. |
| 1 | Input error, malformed report, inconsistent evidence or limit exceeded. No plan is emitted. |
| 2 | Invalid options or output error. |

## Read the example

The [workshop report](examples/workshop.json) is entirely synthetic. Compare its [expected text output](examples/workshop.txt) to the machine-readable plan.

* Input 1 declares a client requirement on `field_bus`. Input 2 supplies that alias. Its reverse requirement on `light_meter` has a client provider and no server provider.
* Inputs 1 and 2 therefore form a required-reference cycle on the client. An additional required ID, `absent_feed`, has no provider. The summary counts two missing required checks.
* Input 3 falls inside a declared `breaks` constraint and a separate `conflicts` constraint. The planner preserves both kinds. The recommendation using `^2` requires manual review.
* Input 4 retains an invalid inspection. Input 5 has no confirmed interface. Neither supplies a dependency.

The JSON plan has `plan_version: 1`. `inputs[].index` is a one-based position across the complete set. `source` and `archive` are one-based positions within the command and that source report respectively. Use them to look up the original evidence safely. `needs` describes each observed feature and its limitation. `capability_inputs` groups these features across inputs. `observer_events` lists the available event names of the [standalone read-only observer](../native-addon/README.md). The observer can analyze timings, counters and positions. The [event contract](../docs/session-events.md) exposes no renderer, JVM transformations or transport controls. A port needs an independently specified behavior that can be implemented against available data.

## How each dependency is checked

The only providers are primary Fabric IDs and aliases from inspected top-level declarations. The planner never infers providers from filenames, product hints, class paths, nested archive names or the host system. Missing means absent **among the supplied active declarations**. No platform or runtime is assumed to be present. Identical inputs supplied twice count twice. Such overlaps are visible under `repeated_ids`.

Each dependency has a `declared_by` list across the whole set and one `checks` entry per applicable environment. An environment of `*` activates a declaration on both client and server. These checks are independent. Consequently `summary.scoped_checks` may exceed `summary.declarations`.

| Declaration | No active provider | One matching declaration | One known mismatch |
| --- | --- | --- | --- |
| `depends` | `missing_required` | `declaration_matches` | `required_outside_range` |
| `recommends`, `suggests` | `missing_optional` | `declaration_matches` | `optional_outside_range` |
| `breaks` | `no_active_provider` | `matched_breaks` | `outside_negative_range` |
| `conflicts` | `no_active_provider` | `matched_conflicts` | `outside_negative_range` |

Multiple active claimants produce `ambiguous_providers`. No candidate is automatically selected, even when one has a matching numeric version. One claimant with an uncertain predicate produces `unknown_predicate`. The candidate list preserves the primary or alias route and the result of the limited comparison.

`required_reference_cycles` groups mutually reachable inputs per environment, including self-references. Each edge requires exactly one active provider for a `depends` declaration. This describes the structure of declared references even when version predicates disagree or need review. Ambiguous, optional, missing and negative references create no edges. A group is neither an execution order nor a claim that a loader would reject the cycle.

## Conservative version checks

This is a bounded numeric comparison, with no general loader evaluation.

* A lone `*` accepts any declared ID. A versioned alias needs review because the inspection has no separate alias version.
* Plain decimal versions can contain one through four unsigned 32-bit components, with no leading zeros except a single zero. Exact numeric literals and `=`, `>`, `>=`, `<`, `<=` comparisons are supported. Operators must touch their operand.
* Comparison uses the first unequal component. If all common components match but the lengths differ, the result is unknown. This avoids assuming implicit zero padding. Terminal `.x`, `.X` and `.*` match a numeric prefix with at least one more supplied component.
* Terms separated by ASCII whitespace within a string must all match. A list of alternative strings is a disjunction. A recognized match wins. Otherwise an unsupported alternative keeps the result unknown.
* Pre-release and build suffixes, overflow, malformed terms, caret, tilde, interval notation and inline `||` require review. A literal wildcard can still match an opaque version.

## Limits and verification

The strict v1 reader checks the target, summary, repeated IDs, status and evidence consistency, known fields, presence flags and identifier syntax. It refuses duplicate keys, including inside dependency maps. Each report has a 350,000-character budget for separator bytes (comma, colon, opening bracket and opening brace, including inside strings). Each Fabric declaration allows up to 256 dependency IDs across groups, 32 alternatives per ID, 256 aliases and 32 Mixin references. The data model is bounded to 16 graph vertices and 4,096 dependency declarations. Input strings are untrusted. Terminal versions and alternatives are escaped. Unsupported report changes fail closed.

```sh
cargo fmt --check
cargo clippy --offline --frozen --all-targets -- -D warnings
cargo test --offline --frozen
cargo test --offline --frozen --release
"$plan" examples/workshop.json | cmp - examples/workshop.txt
"$plan" --json examples/workshop.json | cmp - "$work/plan.json"
```

Tests include synthetic alias collisions and disjoint environments, self-loops, cycles, unknown predicates, contradictory input, private output handling, terminal escapes and the maximum 4,096-declaration case. There are no third-party archives in this crate. To check a second build, use the same toolchain, configuration and dependency cache with another fresh `CARGO_TARGET_DIR`, then compare both binaries and the two plans. Different cache paths and compilers can change executable digests.
