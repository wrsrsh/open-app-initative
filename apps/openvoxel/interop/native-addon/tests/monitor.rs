//! Render to memory with the same display policy as the executable. All
//! inputs pass through the library parser and its stream checks first.
#[path = "../examples/monitor.rs"]
mod screen;

use screen::{Display, monitor};
use serde_json::{Value, json};
use std::io::{self, Write};

const REAL: &[u8] = include_bytes!("fixtures/loopback.ndjson");

fn render(data: &[u8], terminal: bool, no_color: bool, columns: usize) -> String {
    let mut bytes = Vec::new();
    monitor(
        data,
        &mut bytes,
        Display::new(terminal, no_color, Some(columns)),
    )
    .unwrap();
    String::from_utf8(bytes).unwrap()
}

fn event(n: u32, final_event: bool, elapsed: u64, frames: u64) -> Value {
    json!({
        "ok": true, "schema_version":1, "kind":"join", "protocol":775, "sequence":n,
        "event": if final_event { "disconnect" } else { "keepalive" }, "final":final_event,
        "session_us":elapsed, "joined":true, "disconnected":final_event, "entity":4123456,
        "frames_in":frames, "frames_out":2*n, "decoded_bytes":frames*20,
        "joins":1, "keepalives":n, "teleports":1, "configurations":1, "compression":256,
        "position":[112.125,72.25,-49.5], "rotation":[27.5,-12.0]
    })
}

fn input(records: &[Value]) -> String {
    records
        .iter()
        .map(Value::to_string)
        .collect::<Vec<_>>()
        .join("\n")
}

#[test]
fn real_client_rows_are_plain_single_line_logs_when_piped() {
    let plain = render(REAL, false, false, 12);
    assert_eq!(plain, render(REAL, false, true, 160));
    assert!(!plain.contains(['\x1b', '\r']));
    let lines = plain.lines().collect::<Vec<_>>();
    assert_eq!(lines.len(), 6);
    assert!(lines[0].contains("STATUS p=5 version=1.7.10"));
    assert!(lines[0].contains("ping=0.821ms"));
    assert!(lines[1].contains("LINK p=5 entry=1 snapshot phase=play"));
    assert!(lines[1].contains("t=0.079563s"));
    assert!(lines[1].contains("frames=4/5 keepalives=1 positions=1 configs=0"));
    assert!(lines[5].contains("p=775 entry=1 snapshot phase=disconnected"));
    assert!(lines[5].contains("compression=256B"));
    assert_eq!(plain.matches("ping=").count(), 2);
    assert!(!plain.contains("RX ["));
    assert!(!plain.contains("112.125"));
}

#[test]
fn live_intervals_use_deltas_and_distinguish_configuration() {
    let first = event(1, false, 1_000_000, 20);
    let mut second = event(2, false, 1_500_000, 22);
    second["event"] = json!("configuration");
    second["joined"] = json!(false);
    second["configurations"] = json!(2);
    let mut third = event(3, true, 1_750_000, 27);
    third["joins"] = json!(2);
    third["configurations"] = json!(2);
    let records = input(&[first, second, third]);
    let log = render(records.as_bytes(), false, false, 80);
    let lines = log.lines().collect::<Vec<_>>();
    assert_eq!(lines.len(), 3);
    assert!(lines[1].contains("#2 phase=configuration"));
    assert!(lines[1].contains("dt=500000us"));
    assert!(lines[1].contains("RX/s=4.0 TX/s=4.0 decoded_B/s=80.0"));
    assert!(lines[2].contains("entry=2 #3 phase=disconnected"));
    assert!(lines[2].contains("t=1.750000s event=disconnect final=true"));
    assert!(lines[2].contains("RX/s=20.0 TX/s=8.0 decoded_B/s=400.0"));
    assert!(!log.contains("ping="));
    let visual = render(records.as_bytes(), true, true, 80);
    assert!(visual.ends_with("-:-]\n"));
}

#[test]
fn chart_marks_no_elapsed_time_differently_from_idle() {
    let rows = input(&[
        event(1, false, 0, 6),
        event(2, false, 1_000_000, 6),
        event(3, true, 2_000_000, 106),
    ]);
    let screen = render(rows.as_bytes(), true, true, 48);
    assert!(screen.contains("RX/s=n/a"));
    assert!(screen.contains("RX/s=0.0"));
    assert!(screen.ends_with("?.+]\n"));
}

#[test]
fn scale_covers_both_quiet_and_submillisecond_bursts() {
    let mut frames = 0;
    let intervals = [0, 1, 5, 25, 100, 500, 2_000, 8_000];
    let values: Vec<_> = intervals
        .iter()
        .enumerate()
        .map(|(i, bump)| {
            frames += bump;
            event(
                (i + 1) as u32,
                i + 1 == intervals.len(),
                (i + 1) as u64 * 1_000_000,
                frames,
            )
        })
        .collect();
    let screen = render(input(&values).as_bytes(), true, true, 64);
    assert!(screen.ends_with(".:-=+*#@]\n"));
}

#[test]
fn history_is_bounded_and_independent_snapshots_reset_it() {
    let rows: Vec<_> = (1..=40)
        .map(|n| event(n, n == 40, u64::from(n) * 1_000_000, u64::from(n) * 10))
        .collect();
    let log = render(input(&rows).as_bytes(), true, true, 160);
    assert_eq!(
        log.lines().last().unwrap(),
        format!("RX [{}]", "-".repeat(24))
    );
    let snapshots = render(REAL, true, true, 80);
    for row in snapshots.lines().filter(|s| s.starts_with("RX [")) {
        assert_eq!(
            row.trim_start_matches("RX [")
                .trim_end_matches(']')
                .trim()
                .len(),
            1
        );
    }
}

#[test]
fn no_color_never_emits_controls_and_narrow_layout_respects_width() {
    let rows = input(&[
        event(1, false, 1, 1_000_000),
        event(2, true, u64::MAX, 1_000_010),
    ]);
    for cols in [8, 12, 17, 24, 32, 40, 60, 80, 160] {
        let output = render(rows.as_bytes(), true, true, cols);
        assert!(
            output
                .lines()
                .all(|line| line.is_ascii() && line.len() < cols),
            "{output}"
        );
        assert!(output.chars().all(|c| !c.is_control() || c == '\n'));
        assert_eq!(output.lines().filter(|s| s.starts_with("RX [")).count(), 2);
    }
}

#[test]
fn only_live_tty_refreshes_and_no_fullscreen_escape_is_used() {
    let rows = input(&[
        event(1, false, 1_000_000, 20),
        event(2, true, 2_000_000, 31),
    ]);
    let output = render(rows.as_bytes(), true, false, 80);
    assert!(output.contains("\x1b[1;36m"));
    assert!(output.contains("\x1b[0m"));
    assert!(output.contains("\x1b[5A"));
    assert!(!output.contains("\x1b[2J"));
    assert!(!output.contains("\x1b[?"));
    assert_eq!(
        output.matches("\x1b[1;36m").count(),
        output.matches("\x1b[0m").count()
    );
}

#[test]
fn missing_fields_versions_and_source_failures_are_handled_quietly() {
    let rows = input(&[
        json!({"ok":true,"kind":"status","version":"local copy","protocol":999,"mapped":false,
            "ping_us":0,"players":null,"capacity":null}),
        json!({"ok":true,"kind":"versions","versions":[{"protocol":5,"releases":["1.7.9","1.7.10"]}]}),
        json!({"ok":false,"kind":"TimedOut","error":"private detail\n\u{1b}[2J"}),
    ]);
    let mut out = Vec::new();
    let report = monitor(rows.as_bytes(), &mut out, Display::new(false, false, None)).unwrap();
    assert_eq!(report.records, 3);
    assert_eq!(report.upstream_errors, 1);
    let lines = String::from_utf8(out).unwrap();
    assert!(lines.contains("version=unlisted mapped=false | players=?/? ping=0.000ms"));
    assert!(lines.contains("VERSIONS protocols=1 releases=2"));
    assert!(lines.contains("SOURCE ERROR category=TimedOut"));
    assert!(!lines.contains("private detail"));
    assert!(!lines.contains('\x1b'));
}

#[test]
fn malformed_stream_never_prints_rejected_input_or_a_false_finish() {
    let mut invalid = event(2, true, 2_000_000, 20);
    invalid["event"] = json!("\u{1b}]0;untrusted");
    let stream = input(&[event(1, false, 1_000_000, 10), invalid]);
    let mut output = Vec::new();
    let result = monitor(
        stream.as_bytes(),
        &mut output,
        Display::new(false, false, None),
    );
    assert_eq!(result.unwrap_err().kind(), io::ErrorKind::InvalidData);
    let log = String::from_utf8(output).unwrap();
    assert_eq!(log.lines().count(), 1);
    assert!(log.contains("final=false"));
    assert!(!log.contains("untrusted"));
    for text in ["".to_owned(), event(1, false, 42, 6).to_string()] {
        let result = monitor(text.as_bytes(), io::sink(), Display::new(true, true, None));
        assert_eq!(result.unwrap_err().kind(), io::ErrorKind::UnexpectedEof);
    }
}

#[test]
fn writing_to_closed_sink_stops_promptly() {
    struct Closed;
    impl Write for Closed {
        fn write(&mut self, _: &[u8]) -> io::Result<usize> {
            Err(io::ErrorKind::BrokenPipe.into())
        }
        fn flush(&mut self) -> io::Result<()> {
            Ok(())
        }
    }
    let error = monitor(REAL, Closed, Display::new(false, false, None)).unwrap_err();
    assert_eq!(error.kind(), io::ErrorKind::BrokenPipe);
}
