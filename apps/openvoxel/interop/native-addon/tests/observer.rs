use serde_json::{Value, json};
use std::io::{self, BufReader, Cursor, Write};
use std::process::{Command, Stdio};
use voxel_native_addon::{
    ANALYSIS_VERSION, MAX_BYTES, MAX_LINE, MAX_RECORDS, Observation, consume,
};

const RECORDED: &[u8] = include_bytes!("fixtures/loopback.ndjson");

fn command(data: &[u8], code: i32) -> (Vec<Value>, String) {
    let mut child = Command::new(env!("CARGO_BIN_EXE_voxel-native-addon"))
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    child.stdin.take().unwrap().write_all(data).unwrap();
    let out = child.wait_with_output().unwrap();
    let stderr = String::from_utf8(out.stderr).unwrap();
    assert_eq!(out.status.code(), Some(code), "{stderr}");
    let values = String::from_utf8(out.stdout)
        .unwrap()
        .lines()
        .map(|s| serde_json::from_str(s).unwrap())
        .collect();
    (values, stderr)
}

fn session() -> Value {
    json!({
        "ok":true,"kind":"join","protocol":775,"joined":true,"entity":71,
        "compression":256,"configurations":1,"disconnected":false,
        "position":[1.5, 4.75, -7.0],"rotation":[-18.25, 30.0],
        "session_us":250_000,"frames_in":12,"frames_out":3,"decoded_bytes":240,
        "joins":1,"keepalives":1,"teleports":1
    })
}

fn live(number: u32, terminal: bool) -> Value {
    let mut value = session();
    value["schema_version"] = json!(1);
    value["sequence"] = json!(number);
    value["event"] = json!(if terminal { "disconnect" } else { "position" });
    value["final"] = json!(terminal);
    value["disconnected"] = json!(terminal);
    value
}

fn entries(rows: &[Value]) -> String {
    rows.iter()
        .map(Value::to_string)
        .collect::<Vec<_>>()
        .join("\n")
}

fn reject(value: &str) {
    let result = consume(value.as_bytes(), |_| Ok(()));
    assert!(result.is_err(), "Unexpected success on malformed data");
}

#[test]
fn replay_real_status_keepalive_and_disconnect_for_two_wire_generations() {
    let (rows, errors) = command(RECORDED, 0);
    assert!(errors.is_empty());
    assert_eq!(rows.len(), 6);
    for (index, chunk) in rows.as_chunks::<3>().0.iter().enumerate() {
        let id = [5, 775][index];
        assert_eq!(chunk[0]["kind"], "status");
        assert_eq!(chunk[0]["protocol"], id);
        assert_eq!(
            chunk[0]["ping_ms"],
            chunk[0]["ping_us"].as_f64().unwrap() / 1000.0
        );
        assert_eq!(
            chunk[1]["compression_threshold"],
            [Value::Null, json!(256)][index]
        );
        for (i, summary) in chunk[1..].iter().enumerate() {
            assert_eq!(summary["analysis_version"], ANALYSIS_VERSION);
            assert_eq!(summary["kind"], "join");
            assert_eq!(summary["protocol"], id);
            assert_eq!(summary["joined"], true);
            assert_eq!(summary["disconnected"], i == 1);
            assert_eq!(summary["totals"]["keepalives"], 1);
            assert_eq!(summary["totals"]["teleports"], 1);
            assert_eq!(summary["totals"], summary["interval"]["delta"]);
            assert_eq!(summary["last_pose"]["rotation"], json!([27.5, -12.0]));
            assert_eq!(summary["last_pose"]["position"][1], 72.25);
            assert!(
                summary["interval"]["incoming_frames_per_second"]
                    .as_f64()
                    .unwrap()
                    > 0.0
            );
            assert!(summary.get("entity").is_none());
            assert!(summary["sequence"].is_null());
        }
    }
    assert_eq!(rows[1]["totals"]["decoded_bytes"], 105);
    assert_eq!(rows[5]["totals"]["decoded_bytes"], 108103);
}

#[test]
fn sequence_reconfiguration_and_terminal_interval_are_measured_independently() {
    let mut first = live(1, false);
    first["event"] = json!("join");
    first["teleports"] = json!(0);
    let mut during = live(2, false);
    during["joined"] = json!(false);
    during["event"] = json!("configuration");
    during["configurations"] = json!(2);
    during["frames_in"] = json!(14);
    during["frames_out"] = json!(4);
    during["session_us"] = json!(750_000);
    during["decoded_bytes"] = json!(340);
    let mut last = live(3, true);
    last["frames_in"] = json!(18);
    last["frames_out"] = json!(7);
    last["session_us"] = json!(1_000_000);
    last["decoded_bytes"] = json!(420);
    last["joins"] = json!(2);
    last["configurations"] = json!(2);
    let (records, _) = command(entries(&[first, during, last]).as_bytes(), 0);
    assert_eq!(records.len(), 3);
    assert!(records[0]["last_pose"].is_null());
    assert_eq!(records[0]["interval"]["incoming_frames_per_second"], 48.0);
    assert_eq!(records[1]["joined"], false);
    assert_eq!(records[1]["interval"]["elapsed_us"], 500_000);
    assert_eq!(records[1]["interval"]["incoming_frames_per_second"], 4.0);
    assert_eq!(records[1]["interval"]["outgoing_frames_per_second"], 2.0);
    assert_eq!(records[1]["interval"]["decoded_bytes_per_second"], 200.0);
    assert_eq!(
        records[1]["interval"]["decoded_bytes_per_incoming_frame"],
        50.0
    );
    assert_eq!(records[2]["interval"]["delta"]["joins"], 1);
    assert_eq!(records[2]["interval"]["delta"]["decoded_bytes"], 80);
    assert_eq!(records[2]["totals"]["decoded_bytes"], 420);
    assert_eq!(records[2]["interval"]["incoming_frames_per_second"], 16.0);
    assert_eq!(records[2]["sequence"], 3);
    assert_eq!(records[2]["final"], true);
    assert_eq!(records[2]["disconnected"], true);
}

#[test]
fn equal_timestamps_and_no_frames_do_not_invent_rates() {
    let mut first = live(1, false);
    first["session_us"] = json!(0);
    let mut next = live(2, true);
    next["session_us"] = json!(0);
    let (rows, _) = command(entries(&[first, next]).as_bytes(), 0);
    for row in &rows {
        assert!(row["interval"]["decoded_bytes_per_second"].is_null());
        assert!(row["interval"]["incoming_frames_per_second"].is_null());
        assert!(row["interval"]["outgoing_frames_per_second"].is_null());
    }
    assert_eq!(
        rows[0]["interval"]["decoded_bytes_per_incoming_frame"],
        20.0
    );
    assert!(rows[1]["interval"]["decoded_bytes_per_incoming_frame"].is_null());
}

#[test]
fn catalog_counts_distinct_releases_without_inventing_protocols() {
    let doc = json!({"ok":true,"kind":"versions","versions":[
        {"protocol":5,"releases":["1.7.9","1.7.10"]},{"protocol":47,"releases":["1.8"]}]});
    let (rows, _) = command(doc.to_string().as_bytes(), 0);
    assert_eq!(rows[0]["release_count"], 3);
    assert_eq!(rows[0]["mappings"], doc["versions"]);
    for (field, replacement) in [
        ("protocol", json!(5)),
        ("releases", json!(["1.7.9"])),
        ("releases", json!([])),
    ] {
        let mut bad = doc.clone();
        bad["versions"][1][field] = replacement;
        reject(&bad.to_string());
    }
}

#[test]
fn upstream_failure_and_arbitrary_fields_do_not_leak_into_results() {
    let doc =
        json!({"ok":false,"kind":"ConnectionRefused","error":"PRIVATE endpoint","raw":"PRIVATE"});
    let (rows, errors) = command(doc.to_string().as_bytes(), 1);
    assert_eq!(rows[0]["category"], "ConnectionRefused");
    assert_eq!(rows[0]["kind"], "upstream_error");
    assert!(!rows[0].to_string().contains("PRIVATE"));
    assert!(errors.is_empty());
    let bad = br#"{"ok":true,"kind":"PRIVATE","sensitive":"PRIVATE"}"#;
    let (output, errors) = command(bad, 2);
    assert!(output.is_empty());
    assert!(errors.contains("line 1"));
    assert!(!errors.contains("PRIVATE"));
}

#[test]
fn nullable_status_counts_and_extreme_metrics_stay_numeric() {
    let status = json!({"ok":true,"kind":"status","mapped":false,"protocol":12345,
        "version":"unmapped","players":null,"capacity":null,"ping_us":0});
    let mut sample = session();
    sample["session_us"] = json!(1);
    sample["decoded_bytes"] = json!(u64::MAX);
    let (records, _) = command(entries(&[status, sample]).as_bytes(), 0);
    assert!(records[0]["players"].is_null());
    assert_eq!(records[0]["mapped"], false);
    assert_eq!(records[0]["ping_ms"], 0.0);
    assert_eq!(records[1]["totals"]["decoded_bytes"], u64::MAX);
    assert!(
        records[1]["interval"]["decoded_bytes_per_second"]
            .as_f64()
            .unwrap()
            .is_finite()
    );
}

#[test]
fn source_failure_after_play_is_terminal_without_fabricating_success() {
    let interim = live(1, false);
    for category in [
        "UnexpectedEof",
        "TimedOut",
        "InvalidData",
        "PermissionDenied",
    ] {
        let failure = json!({
            "ok": false, "kind": category, "error": "PRIVATE endpoint\n\u{1b}[2J"
        });
        let (rows, diagnostic) =
            command(entries(&[interim.clone(), failure.clone()]).as_bytes(), 1);
        assert!(diagnostic.is_empty());
        assert_eq!(rows.len(), 2);
        assert_eq!(rows[0]["final"], false);
        assert_eq!(
            rows[1],
            json!({"line": 2, "analysis_version": 1, "kind": "upstream_error", "category": category})
        );
        for trailing in [live(2, true), live(1, true), session(), failure.clone()] {
            reject(&entries(&[interim.clone(), failure.clone(), trailing]));
        }
    }

    for bad in [
        json!({"ok":false, "kind":"TimedOut"}),
        json!({"ok":false, "kind":"TimedOut", "error":""}),
        json!({"ok":false, "kind":"TimedOut", "error":"reason", "sequence":2}),
        json!({"ok":false, "kind":"TimedOut", "error":"reason", "final":true}),
        json!({"ok":false, "kind":"\u{1b}[2J", "error":"reason"}),
        json!({"ok":false, "kind":"TimedOut", "error":-1}),
    ] {
        reject(&entries(&[interim.clone(), bad]));
    }
    for key in [
        "sequence",
        "session_us",
        "teleports",
        "frames_in",
        "keepalives",
    ] {
        let mut invalid = live(2, true);
        invalid[key] = json!(-1);
        reject(&entries(&[interim.clone(), invalid]));
    }
}

#[test]
fn pose_requires_a_fresh_position_in_each_play_entry_even_at_the_origin() {
    let first = live(1, false);
    let mut configure = live(2, false);
    configure["event"] = json!("configuration");
    configure["configurations"] = json!(2);
    configure["joined"] = json!(false);
    configure["position"] = json!([0.0, 0.0, 0.0]);
    configure["rotation"] = json!([0.0, 0.0]);
    let mut reentry = configure.clone();
    reentry["event"] = json!("join");
    reentry["sequence"] = json!(3);
    reentry["joined"] = json!(true);
    reentry["joins"] = json!(2);
    let mut idle = reentry.clone();
    idle["event"] = json!("keepalive");
    idle["sequence"] = json!(4);
    idle["keepalives"] = json!(2);
    let mut origin = idle.clone();
    origin["event"] = json!("position");
    origin["sequence"] = json!(5);
    origin["teleports"] = json!(2);
    let mut last = origin.clone();
    last["sequence"] = json!(6);
    last["event"] = json!("disconnect");
    last["disconnected"] = json!(true);
    last["final"] = json!(true);
    let (rows, _) = command(
        entries(&[first, configure, reentry, idle, origin, last]).as_bytes(),
        0,
    );
    assert!(rows[0]["last_pose"].is_object());
    for row in &rows[1..=3] {
        assert!(row["last_pose"].is_null());
        assert_eq!(row["totals"]["teleports"], 1);
    }
    assert_eq!(rows[4]["last_pose"]["position"], json!([0.0, 0.0, 0.0]));
    assert_eq!(rows[5]["last_pose"], rows[4]["last_pose"]);
}

#[test]
fn reject_gaps_repeats_cross_session_data_and_missing_terminators() {
    reject(&live(2, true).to_string());
    reject(&live(1, false).to_string());
    reject(&entries(&[live(1, false), live(1, true)]));
    reject(&entries(&[live(1, false), live(3, true)]));
    reject(&entries(&[live(1, false), session()]));
    reject(&entries(&[session(), live(1, true)]));
    reject(&entries(&[live(1, true), live(2, true)]));
    let mut other = live(2, true);
    other["protocol"] = json!(5);
    reject(&entries(&[live(1, false), other]));
    let (rows, errors) = command(live(1, false).to_string().as_bytes(), 2);
    assert_eq!(rows.len(), 1);
    assert_eq!(rows[0]["final"], false);
    assert!(errors.contains("without a final snapshot"));
}

#[test]
fn reject_partial_null_and_unspecified_stream_markers() {
    for field in ["sequence", "event", "final", "schema_version"] {
        let mut absent = live(1, true);
        absent.as_object_mut().unwrap().remove(field);
        reject(&absent.to_string());
        absent[field] = Value::Null;
        reject(&absent.to_string());
    }
    let mut other = live(1, true);
    other["schema_version"] = json!(2);
    reject(&other.to_string());
    let mut not_a_stream = session();
    not_a_stream["event"] = Value::Null;
    reject(&not_a_stream.to_string());
}

#[test]
fn every_cumulative_metric_must_remain_monotonic() {
    for metric in [
        "joins",
        "teleports",
        "keepalives",
        "configurations",
        "frames_in",
        "frames_out",
        "decoded_bytes",
        "session_us",
    ] {
        let mut first = live(1, false);
        first[metric] = json!(1_000_000);
        reject(&entries(&[first, live(2, true)]));
    }
}

#[test]
fn finite_coordinates_exact_shapes_unsigned_counts_and_known_keys() {
    for (key, value) in [
        ("frames_in", json!(-1)),
        ("frames_out", json!(2.5)),
        ("teleports", json!(4294967296_u64)),
        ("position", json!([0, 0])),
        ("position", json!([0, 0, null])),
        ("rotation", json!([0, 0, 0])),
        ("rotation", json!([0, 1e40])),
        ("protocol", json!(-1)),
        ("joins", json!(0)),
        ("session_us", json!("1")),
        ("compression", json!(-1)),
        ("disconnected", json!("true")),
    ] {
        let mut invalid = session();
        invalid[key] = value;
        reject(&invalid.to_string());
    }
    let source = session().to_string();
    reject(&source.replacen("1.5", "1e999", 1));
    reject(&source.replacen("1.5", "NaN", 1));
    reject(&source.replacen("{", r#"{"frames_in":4,"#, 1));
    reject(&source.replacen("{", r#"{"kind":"join","#, 1));
    reject("[]");
    reject("{}");
    reject("");
    reject("\n");
    reject(&format!("{source}{source}"));
    assert!(consume([255u8, 254].as_slice(), |_| Ok(())).is_err());
}

#[test]
fn exact_line_and_total_byte_limits_with_and_without_newlines() {
    let mut line = session().to_string().into_bytes();
    line.resize(MAX_LINE - 1, b' ');
    line.push(b'\n');
    let count = MAX_BYTES / MAX_LINE;
    let mut full = line.repeat(count);
    let outcome = consume(full.as_slice(), |_| Ok(())).unwrap();
    assert_eq!(outcome.records, count);
    full.push(b' ');
    assert!(consume(full.as_slice(), |_| Ok(())).is_err());
    line[MAX_LINE - 1] = b' ';
    assert_eq!(consume(line.as_slice(), |_| Ok(())).unwrap().records, 1);
    line.push(b'\n');
    assert!(consume(line.as_slice(), |_| Ok(())).is_err());
}

#[test]
fn record_budget_bounds_small_inputs() {
    let error = br#"{"ok":false,"kind":"TimedOut","error":"timeout"}
"#;
    let mut records = error.repeat(MAX_RECORDS);
    let result = consume(records.as_slice(), |_| Ok(())).unwrap();
    assert_eq!(result.records, MAX_RECORDS);
    assert_eq!(result.upstream_errors, MAX_RECORDS);
    records.extend_from_slice(error);
    assert!(consume(records.as_slice(), |_| Ok(())).is_err());
}

#[test]
fn typed_callback_handles_partial_reads_and_returns_downstream_errors() {
    let source = entries(&[session(), session()]).replace('\n', "\r\n");
    let mut keepalives = 0;
    let outcome = consume(BufReader::with_capacity(1, Cursor::new(source)), |item| {
        if let Observation::Join(data) = &item.observation {
            keepalives += data.interval.delta.keepalives;
        }
        Ok(())
    })
    .unwrap();
    assert_eq!(outcome.records, 2);
    assert_eq!(keepalives, 2);
    let mut calls = 0;
    let err = consume(RECORDED, |_| {
        calls += 1;
        Err(io::Error::from(io::ErrorKind::BrokenPipe))
    })
    .unwrap_err();
    assert_eq!(err.kind(), io::ErrorKind::BrokenPipe);
    assert_eq!(calls, 1);
}

#[test]
fn invalid_labels_and_oversize_catalogs_fail_without_printing_input() {
    let mut status =
        json!({"ok":true,"kind":"status","protocol":1,"version":"","mapped":false,"ping_us":100});
    for text in [
        "\u{1b}[1m".to_owned(),
        "spoof\u{202e}".to_owned(),
        "x".repeat(97),
    ] {
        status["version"] = json!(text);
        reject(&status.to_string());
    }
    let oversized: Vec<_> = (0..513)
        .map(|p| json!({"protocol":p,"releases":[p.to_string()]}))
        .collect();
    reject(&json!({"ok":true,"kind":"versions","versions":oversized}).to_string());
}
