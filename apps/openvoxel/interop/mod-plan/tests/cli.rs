#![forbid(unsafe_code)]

use serde_json::{Value, json};
use std::fs;
use std::io::Write;
use std::path::PathBuf;
use std::process::{Command, Output, Stdio};
use std::sync::atomic::{AtomicUsize, Ordering};

const PROGRAM: &str = env!("CARGO_BIN_EXE_voxel-mod-plan");
const EXAMPLE: &[u8] = include_bytes!("../examples/workshop.json");

struct Scratch(PathBuf);

impl Scratch {
    fn new() -> Self {
        static NEXT: AtomicUsize = AtomicUsize::new(0);
        let serial = NEXT.fetch_add(1, Ordering::Relaxed);
        let dir = std::env::temp_dir().join(format!("port plan {} {serial}", std::process::id()));
        fs::create_dir(&dir).unwrap();
        Self(dir)
    }
}

impl Drop for Scratch {
    fn drop(&mut self) {
        fs::remove_dir_all(&self.0).unwrap();
    }
}

fn run(args: &[&str], input: &[u8]) -> Output {
    let mut proc = Command::new(PROGRAM)
        .args(args)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    if !input.is_empty() {
        proc.stdin.take().unwrap().write_all(input).unwrap();
    }
    proc.wait_with_output().unwrap()
}

fn example() -> Value {
    serde_json::from_slice(EXAMPLE).unwrap()
}

fn inspect(data: &Value) -> Value {
    let p = run(&["--json", "-"], &serde_json::to_vec(data).unwrap());
    assert!(p.status.success(), "{:?}", p.stderr);
    assert!(p.stderr.is_empty());
    serde_json::from_slice(&p.stdout).unwrap()
}

fn rejected(bytes: &[u8]) {
    let p = run(&["--json"], bytes);
    assert_eq!(p.status.code(), Some(1));
    assert!(p.stdout.is_empty());
    assert!(p.stderr.is_ascii());
}

fn fabric(doc: &mut Value, index: usize) -> &mut Value {
    &mut doc["archives"][index]["evidence"]["fabric"]
}

fn relation<'a>(doc: &'a Value, index: usize, key: &str) -> &'a Value {
    doc["inputs"][index]["dependencies"]
        .as_array()
        .unwrap()
        .iter()
        .find(|e| e["id"] == key)
        .unwrap()
}

#[test]
fn text_and_machine_examples_agree() {
    let p = run(&[], EXAMPLE);
    assert!(p.status.success());
    assert_eq!(p.stdout, include_bytes!("../examples/workshop.txt"));
    let doc = inspect(&example());
    assert_eq!(doc["plan_version"], 1);
    assert_eq!(
        doc["observer_events"],
        json!([
            "join",
            "position",
            "keepalive",
            "configuration",
            "disconnect"
        ])
    );
    assert_eq!(
        doc["capability_inputs"]["fabric_lifecycle"],
        json!([1, 2, 3])
    );
    assert_eq!(
        doc["capability_inputs"]["missing_nested_members"],
        json!([1])
    );
    assert_eq!(
        doc["summary"],
        json!({
            "inputs":5, "unsupported":3, "undetermined":1, "not_assessed":1,
            "declarations":7, "scoped_checks":9,
            "missing_required":2, "required_outside_range":0, "missing_optional":1,
            "optional_outside_range":0, "matched_breaks":1, "matched_conflicts":1,
            "ambiguous":0, "unknown_predicates":1
        })
    );
    assert_eq!(
        doc["required_reference_cycles"],
        json!([{"environment":"client","inputs":[1,2]}])
    );
    for (idx, row) in example()["archives"].as_array().unwrap().iter().enumerate() {
        assert_eq!(doc["inputs"][idx]["status"], row["status"]);
        assert_eq!(doc["inputs"][idx]["compatibility"], row["compatibility"]);
    }
    let alias = &relation(&doc, 0, "field_bus")["checks"][0];
    assert_eq!(
        alias["candidates"],
        json!([{"input":2,"via":"alias","predicate":"matches"}])
    );
    let target = &relation(&doc, 1, "light_meter")["checks"];
    assert_eq!(target[0]["result"], "declaration_matches");
    assert_eq!(target[1]["result"], "missing_required");
    assert_eq!(target[1]["candidates"], json!([]));
}

#[test]
fn aliases_never_inherit_a_version_and_opaque_versions_are_unknown() {
    let mut data = example();
    fabric(&mut data, 0)["dependencies"]["depends"]["field_bus"] = json!(["2.3.0"]);
    fabric(&mut data, 2)["version"] = json!("1.1.0-alpha+extra");
    let doc = inspect(&data);
    for (index, key) in [(0, "field_bus"), (0, "old_bridge"), (1, "old_bridge")] {
        assert_eq!(
            relation(&doc, index, key)["checks"][0]["result"],
            "unknown_predicate"
        );
    }
    assert_eq!(doc["summary"]["matched_breaks"], 0);
    assert_eq!(doc["summary"]["matched_conflicts"], 0);
}

#[test]
fn overlapping_providers_are_never_chosen_even_if_versions_differ() {
    let mut data = example();
    fabric(&mut data, 2)["provides"] = json!(["signal_hub", "field_bus"]);
    fabric(&mut data, 0)["dependencies"]["recommends"]["signal_hub"] = json!(["2.3.0"]);
    data["repeated_fabric_ids"] = json!(["field_bus", "signal_hub"]);
    let doc = inspect(&data);
    assert_eq!(doc["summary"]["ambiguous"], 2);
    assert_eq!(doc["repeated_ids"]["field_bus"], json!([2, 3]));
    assert_eq!(doc["required_reference_cycles"], json!([]));
    let checks = &relation(&doc, 0, "signal_hub")["checks"][0];
    assert_eq!(checks["result"], "ambiguous_providers");
    assert_eq!(checks["candidates"][0]["predicate"], "matches");
    assert_eq!(checks["candidates"][1]["predicate"], "unknown");
}

#[test]
fn client_and_server_claims_can_resolve_independently() {
    let mut data = example();
    fabric(&mut data, 0)["environment"] = json!(["*"]);
    fabric(&mut data, 1)["environment"] = json!(["client"]);
    fabric(&mut data, 2)["environment"] = json!(["server"]);
    fabric(&mut data, 2)["provides"] = json!(["field_bus"]);
    data["repeated_fabric_ids"] = json!(["field_bus"]);
    let doc = inspect(&data);
    let rows = &relation(&doc, 0, "field_bus")["checks"];
    assert_eq!(rows[0]["candidates"][0]["input"], 2);
    assert_eq!(rows[1]["candidates"][0]["input"], 3);
    assert_eq!(doc["summary"]["ambiguous"], 0);
}

#[test]
fn negative_matches_and_outside_ranges_are_distinct() {
    let mut data = example();
    fabric(&mut data, 0)["dependencies"] = json!({
        "depends":{"signal_hub":[">3.0.0"]},
        "recommends":{"old_bridge":["2.x"]},
        "breaks":{"old_bridge":["<1.0.0"]},
        "conflicts":{"absent_feed":["*"]}
    });
    let doc = inspect(&data);
    assert_eq!(doc["summary"]["required_outside_range"], 1);
    assert_eq!(doc["summary"]["optional_outside_range"], 1);
    assert_eq!(doc["summary"]["matched_breaks"], 0);
    assert_eq!(doc["summary"]["matched_conflicts"], 1);
    let deps = doc["inputs"][0]["dependencies"].as_array().unwrap();
    assert_eq!(deps[1]["checks"][0]["result"], "outside_negative_range");
    assert_eq!(deps[2]["checks"][0]["result"], "no_active_provider");
}

#[test]
fn optional_dependencies_never_form_required_cycles() {
    let mut data = example();
    fabric(&mut data, 0)["dependencies"] = json!({"suggests":{"signal_hub":["*"]}});
    fabric(&mut data, 2)["dependencies"] = json!({"depends":{"old_bridge":["*"]}});
    let doc = inspect(&data);
    assert_eq!(
        doc["required_reference_cycles"],
        json!([{"environment":"client","inputs":[3]}])
    );
}

#[test]
fn statuses_and_non_fabric_evidence_are_never_promoted() {
    for status in [
        "invalid",
        "ambiguous",
        "limit_exceeded",
        "unsupported_format",
        "read_error",
    ] {
        let mut data = example();
        data["archives"][3]["status"] = json!(status);
        let info = &mut data["archives"][4]["evidence"];
        info["product_hints"] = json!({"Sodium":["synthetic marker"]});
        let doc = inspect(&data);
        assert_eq!(doc["inputs"][3]["status"], status);
        assert_eq!(doc["inputs"][3]["compatibility"], "not_assessed");
        assert_eq!(doc["inputs"][4]["compatibility"], "undetermined");
        assert_eq!(doc["inputs"][4]["id"], Value::Null);
        assert_eq!(doc["inputs"][4]["dependencies"], json!([]));
    }
}

#[test]
fn concrete_capability_limits_use_declarations_only() {
    let mut data = example();
    let e = &mut data["archives"][0]["evidence"];
    e["entries"] = json!(10);
    e["class_entries"] = json!(3);
    e["jar_headers"] = json!({"main-class":"fixture.Main","mixinconfigs":"configs"});
    e["nested_jar_entries"] = json!(1);
    let f = &mut e["fabric"];
    f["entrypoints"][0]["adapter"] = json!("custom");
    f["language_adapters"] = json!({"custom":"fixture.Adapter"});
    f["mixins"][0]["details"]["plugin"] = json!("fixture.Plugin");
    f["mixins"][0]["details"]["common"] = json!(6);
    f["mixins"][0]["details"]["server"] = json!(2);
    f["access_widener"]["present"] = json!(false);
    let doc = inspect(&data);
    let observations = doc["inputs"][0]["needs"].as_array().unwrap();
    for (code, count) in [
        ("class_files", 3),
        ("jvm_launch_hooks", 1),
        ("jar_mixin_headers", 1),
        ("custom_adapter_calls", 1),
        ("language_adapters", 1),
        ("mixin_plugins", 1),
        ("common_mixin_entries", 6),
        ("server_mixin_entries", 2),
        ("missing_access_widener", 1),
        ("missing_nested_members", 1),
        ("nested_archives", 1),
    ] {
        assert!(
            observations
                .iter()
                .any(|v| v["capability"] == code && v["observed"] == count),
            "{code}"
        );
    }
    assert!(!doc.to_string().contains("fixture.Plugin"));
}

#[test]
fn invalid_shapes_and_inconsistent_claims_fail_closed() {
    for (pointer, wrong) in [
        ("/report_version", json!(2)),
        ("/scope", json!("")),
        ("/target", json!("other")),
        ("/summary", json!([5, 4, 1, 3, 1])),
        ("/summary/inspected", json!(3)),
        ("/repeated_fabric_ids", json!(["field_bus"])),
        ("/archives/0/compatibility", json!("supported")),
        ("/archives/0/status", json!("invalid")),
        ("/archives/0/evidence/class_entries", json!(16384)),
        ("/archives/0/evidence/fabric/name", json!("Bad\u{1b}")),
        ("/archives/0/evidence/fabric/schema_version", json!(0)),
        (
            "/archives/0/evidence/fabric/entrypoints",
            json!([["client", "default", "sample.Sensor"]]),
        ),
        (
            "/archives/0/evidence/fabric/provides",
            json!(["light_meter"]),
        ),
        ("/archives/0/evidence/fabric/environment", json!(["remote"])),
        (
            "/archives/0/evidence/fabric/dependencies",
            json!({"unknown":{}}),
        ),
        (
            "/archives/0/evidence/fabric/mixins/0/config",
            json!("../bad.json"),
        ),
        ("/archives/0/evidence/fabric/mixins/0/present", json!(false)),
        (
            "/archives/0/evidence/fabric/mixins/0/details/client",
            json!(1025),
        ),
        (
            "/archives/0/evidence/fabric/access_widener/file",
            json!("/absolute"),
        ),
        ("/archives/3/evidence", json!({})),
        ("/archives/4/evidence/class_entries", json!(1)),
    ] {
        let mut data = example();
        *data.pointer_mut(pointer).unwrap() = wrong;
        rejected(&serde_json::to_vec(&data).unwrap());
    }
    let mut data = example();
    fabric(&mut data, 0)
        .as_object_mut()
        .unwrap()
        .remove("access_widener");
    rejected(&serde_json::to_vec(&data).unwrap());
}

#[test]
fn duplicate_object_keys_and_trailing_data_fail() {
    let raw = String::from_utf8(EXAMPLE.into()).unwrap();
    for broken in [
        raw.replacen(
            "\"report_version\":",
            "\"report_version\":1,\"report_version\":",
            1,
        ),
        raw.replacen(
            "\"field_bus\":",
            "\"field_\\u0062us\":[\"*\"],\"field_bus\":",
            1,
        ),
        raw.replacen("\"depends\":", "\"depends\":{},\"depends\":", 1),
        format!("{raw} {{}}"),
    ] {
        assert_ne!(broken, raw);
        rejected(broken.as_bytes());
    }
    for bytes in [b"".as_slice(), b"PK\x03\x04", b"[]", b"null", b"\xff"] {
        rejected(bytes);
    }
}

#[test]
fn private_labels_and_untrusted_names_are_never_printed() {
    let mut data = example();
    data["archives"][0]["path"] = json!("/private/path/canary\u{1b}[31m");
    data["archives"][0]["reasons"] = json!(["private-canary\nerror"]);
    fabric(&mut data, 0)["version"] = json!("opaque-λ");
    let p = run(&[], &serde_json::to_vec(&data).unwrap());
    let standard = String::from_utf8(p.stdout).unwrap();
    assert!(p.status.success() && standard.is_ascii() && !standard.contains("canary"));
    assert!(!inspect(&data).to_string().contains("canary"));
    fabric(&mut data, 0)["version"] = json!("v-\u{202e}canary");
    let err = run(&[], &serde_json::to_vec(&data).unwrap());
    assert_eq!(err.status.code(), Some(1));
    assert!(err.stderr.is_ascii() && !String::from_utf8(err.stderr).unwrap().contains("canary"));
}

#[test]
fn declared_limits_are_enforced_before_emission() {
    rejected(&vec![b' '; 8 * 1024 * 1024 + 1]);
    rejected(&vec![b','; 350_001]);
    let mut data = example();
    fabric(&mut data, 0)["version"] = json!("v".repeat(1025));
    rejected(&serde_json::to_vec(&data).unwrap());
    let mut data = example();
    fabric(&mut data, 0)["dependencies"]["depends"]["field_bus"] = json!(vec!["*"; 33]);
    rejected(&serde_json::to_vec(&data).unwrap());
    let mut data = example();
    data["archives"] = json!(vec![data["archives"][0].clone(); 17]);
    rejected(&serde_json::to_vec(&data).unwrap());
}

#[test]
fn multi_report_inputs_resolve_across_boundaries_with_one_based_references() {
    let dir = Scratch::new();
    let file = dir.0.join("other source.json");
    let mut first = example();
    let split = first["archives"].as_array_mut().unwrap().split_off(1);
    first["summary"] =
        json!({"requested":1,"inspected":1,"unsupported":1,"rejected":0,"undetermined":0});
    let mut second = example();
    second["archives"] = Value::Array(split);
    second["summary"] =
        json!({"requested":4,"inspected":3,"unsupported":2,"rejected":1,"undetermined":1});
    fs::write(&file, serde_json::to_vec(&second).unwrap()).unwrap();
    let p = run(
        &["--json", "-", file.to_str().unwrap()],
        &serde_json::to_vec(&first).unwrap(),
    );
    assert!(p.status.success());
    let doc: Value = serde_json::from_slice(&p.stdout).unwrap();
    assert_eq!(doc["inputs"][1]["source"], 2);
    assert_eq!(doc["inputs"][1]["archive"], 1);
    assert_eq!(
        doc["required_reference_cycles"],
        json!([{"environment":"client","inputs":[1,2]}])
    );
    assert_eq!(
        relation(&doc, 0, "field_bus")["checks"][0]["result"],
        "declaration_matches"
    );
}

#[test]
fn exclusive_private_output_and_duplicate_report_ambiguity() {
    let dir = Scratch::new();
    let file = dir.0.join("batch report.json");
    let output = dir.0.join("port plan.json");
    fs::write(&file, EXAMPLE).unwrap();
    let name = file.to_str().unwrap();
    let destination = output.to_str().unwrap();
    let args = ["--json", "--output", destination, "--", name, name];
    let p = run(&args, b"");
    assert!(p.status.success() && p.stdout.is_empty());
    let sealed = fs::read(&output).unwrap();
    let doc: Value = serde_json::from_slice(&sealed).unwrap();
    assert_eq!(doc["repeated_ids"]["field_bus"], json!([2, 7]));
    assert_eq!(doc["required_reference_cycles"], json!([]));
    assert_eq!(run(&args, b"").status.code(), Some(2));
    assert_eq!(fs::read(&output).unwrap(), sealed);
    #[cfg(unix)]
    {
        use std::os::unix::fs::{PermissionsExt, symlink};
        assert_eq!(
            fs::metadata(&output).unwrap().permissions().mode() & 0o777,
            0o600
        );
        let link = dir.0.join("link");
        symlink(&file, &link).unwrap();
        assert_eq!(run(&[link.to_str().unwrap()], b"").status.code(), Some(1));
        assert_eq!(
            run(&["--output", link.to_str().unwrap(), name], b"")
                .status
                .code(),
            Some(2)
        );
        assert_eq!(fs::read(&file).unwrap(), EXAMPLE);
    }
    assert_eq!(run(&[name, name, name, name], b"").status.code(), Some(1));
}

#[test]
fn full_archive_and_dependency_limits_are_inclusive() {
    let mut data = example();
    let mut required = serde_json::Map::new();
    for i in 0..256 {
        required.insert(format!("provider_{i}"), json!(["*"]));
    }
    fabric(&mut data, 0)["dependencies"] = json!({"depends":required});
    let mut rows = Vec::new();
    for i in 0..16 {
        let mut row = data["archives"][0].clone();
        row["evidence"]["fabric"]["id"] = json!(format!("meter_{i}"));
        rows.push(row);
    }
    data["archives"] = Value::Array(rows);
    data["summary"] =
        json!({"requested":16,"inspected":16,"unsupported":16,"rejected":0,"undetermined":0});
    let plan = inspect(&data);
    assert_eq!(plan["summary"]["declarations"], 4096);
    assert_eq!(plan["summary"]["missing_required"], 4096);
    fabric(&mut data, 0)["dependencies"]["depends"]["over_limit"] = json!(["*"]);
    rejected(&serde_json::to_vec(&data).unwrap());
}

#[test]
fn named_mixin_files_alone_provide_no_identity() {
    let mut data = example();
    data["archives"][4]["evidence"]["mixin_named_entries"] = json!(1);
    let doc = inspect(&data);
    assert_eq!(doc["inputs"][4]["id"], Value::Null);
    assert_eq!(doc["inputs"][4]["compatibility"], "undetermined");
    assert_eq!(doc["capability_inputs"]["mixin_filename_hint"], json!([5]));
}

#[test]
fn cli_errors_never_leave_a_plan() {
    let dir = Scratch::new();
    let destination = dir.0.join("must stay absent");
    assert_eq!(
        run(&["--output", destination.to_str().unwrap()], b"{}")
            .status
            .code(),
        Some(1)
    );
    assert!(!destination.exists());
    for flags in [
        vec!["--json", "--json"],
        vec!["-", "-"],
        vec!["--unknown"],
        vec!["--output"],
        vec!["--output", "--json"],
        vec!["--output", "-"],
    ] {
        assert_eq!(run(&flags, b"").status.code(), Some(2));
    }
    assert!(run(&["--help"], b"").status.success());
}
