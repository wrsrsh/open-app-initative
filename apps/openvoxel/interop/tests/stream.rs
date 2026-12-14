//! End-to-end event delivery while the peer is still waiting.
use serde_json::Value;
use std::{
    io::{self, BufRead, BufReader, Write},
    net::{Ipv4Addr, TcpListener, TcpStream},
    process::{Command, Stdio},
    sync::mpsc,
    thread,
    time::{Duration, Instant},
};
use voxel_link::wire::{Decoder, Encoder, put_string, put_var};

const LIMIT: Duration = Duration::from_secs(4);

fn fixture(mut peer: TcpStream, until: &str, bad_disconnect: bool, observed: mpsc::Receiver<()>) {
    peer.set_nonblocking(false).unwrap();
    peer.set_read_timeout(Some(LIMIT)).unwrap();
    peer.set_write_timeout(Some(LIMIT)).unwrap();
    let mut rx = Decoder::default();
    let mut tx = Encoder::default();
    for _ in 0..2 {
        assert_eq!(rx.read(&mut peer, None).unwrap().id, 0);
    }
    let mut login = Vec::new();
    put_string(&mut login, "df4ba739-1131-4f8e-9772-c474c9acba74").unwrap();
    put_string(&mut login, "LabVisitor").unwrap();
    let mut combined = tx.encode(2, &login, None).unwrap().to_vec();
    let mut entry = 21_i32.to_be_bytes().to_vec();
    entry.extend([0x09, 0xff, 2, 23]);
    put_string(&mut entry, "default").unwrap();
    entry.push(1);
    combined.extend(tx.encode(1, &entry, None).unwrap());
    peer.write_all(&combined).unwrap();
    assert_eq!(rx.read(&mut peer, None).unwrap().id, 0x15);
    // The server sends no further bytes until the subprocess flushes event 1.
    observed
        .recv_timeout(LIMIT)
        .expect("first record arrived before the session ended");
    if until == "join" {
        return;
    }
    let mut xyz = Vec::new();
    for v in [8.125_f64, 99., -1.5] {
        xyz.extend(v.to_be_bytes());
    }
    for v in [25.5_f32, -0.125] {
        xyz.extend(v.to_be_bytes());
    }
    xyz.push(0);
    peer.write_all(tx.encode(8, &xyz, None).unwrap()).unwrap();
    let receipt = rx.read(&mut peer, None).unwrap();
    assert_eq!((receipt.id, receipt.data), (6, xyz.as_slice()));
    for challenge in [-31, 57] {
        let mut echo = Vec::new();
        put_var(&mut echo, challenge);
        peer.write_all(tx.encode(0, &echo, None).unwrap()).unwrap();
        let receipt = rx.read(&mut peer, None).unwrap();
        assert_eq!((receipt.id, receipt.data), (0, echo.as_slice()));
        if until == "keepalive" {
            return;
        }
    }
    let mut reason = Vec::new();
    put_string(
        &mut reason,
        if bad_disconnect {
            "{"
        } else {
            r#"{"text":"untrusted text must not appear"}"#
        },
    )
    .unwrap();
    peer.write_all(tx.encode(0x40, &reason, None).unwrap())
        .unwrap();
}

fn events(until: &str, bad_disconnect: bool) -> Vec<Value> {
    let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, 0)).unwrap();
    listener.set_nonblocking(true).unwrap();
    let address = listener.local_addr().unwrap().to_string();
    let (tx, rx) = mpsc::channel();
    thread::scope(|scope| {
        let server = scope.spawn(move || {
            let started = Instant::now();
            loop {
                match listener.accept() {
                    Ok((peer, source)) => {
                        assert!(source.ip().is_loopback());
                        fixture(peer, until, bad_disconnect, rx);
                        break;
                    }
                    Err(e)
                        if e.kind() == io::ErrorKind::WouldBlock && started.elapsed() < LIMIT =>
                    {
                        thread::sleep(Duration::from_millis(1))
                    }
                    Err(e) => panic!("listener: {e}"),
                }
            }
        });
        let mut proc = Command::new(env!("CARGO_BIN_EXE_voxel-link"))
            .args([
                "join",
                &address,
                "--protocol",
                "1.8.8",
                "--until",
                until,
                "--timeout-ms",
                "3750",
                "--stream",
            ])
            .stdin(Stdio::null())
            .stdout(Stdio::piped())
            .spawn()
            .unwrap();
        let mut output = Vec::new();
        let mut prior = 0;
        for row in BufReader::new(proc.stdout.take().unwrap()).lines() {
            let data = row.unwrap();
            assert!(!data.contains("untrusted"));
            let message: Value = serde_json::from_str(&data).unwrap();
            if message["ok"] == true {
                assert_eq!(message["schema_version"], 1);
                assert_eq!(message["sequence"], output.len() + 1);
                assert_eq!(message["entity"], 21);
                assert_eq!(message["dimension"], -1);
                assert_eq!(message["game_mode"], 1);
                assert_eq!(message["hardcore"], true);
                assert_eq!(message["protocol"], 47);
                assert!(message["session_us"].as_u64().unwrap() >= prior);
                prior = message["session_us"].as_u64().unwrap();
            }
            output.push(message);
            if output.len() == 1 {
                tx.send(()).unwrap();
            }
        }
        let status = proc.wait().unwrap();
        assert_eq!(status.success(), !bad_disconnect);
        server.join().unwrap();
        output
    })
}

#[test]
fn every_stop_condition_finishes_on_the_original_event() {
    for (until, n) in [("join", 1), ("keepalive", 3), ("disconnect", 5)] {
        let rows = events(until, false);
        assert_eq!(rows.len(), n);
        assert_eq!(rows.last().unwrap()["event"], until);
        assert_eq!(rows.last().unwrap()["final"], true);
        assert!(rows[..n - 1].iter().all(|v| v["final"] == false));
        assert_eq!(rows[0]["frames_in"], 2);
        assert_eq!(rows[0]["frames_out"], 3);
        assert_eq!(rows[0]["event"], "join");
        if n >= 3 {
            assert_eq!(rows[1]["position"], serde_json::json!([8.125, 99.0, -1.5]));
            assert_eq!(rows[1]["event"], "position");
            assert_eq!(rows[2]["keepalives"], 1);
        }
        if n == 5 {
            assert_eq!(rows[4]["keepalives"], 2);
            assert_eq!(rows[4]["frames_in"], 6);
            assert_eq!(rows[4]["frames_out"], 6);
            assert_eq!(rows[4]["disconnected"], true);
        }
    }
}

#[test]
fn corrupt_terminal_event_never_converts_a_partial_trace_to_success() {
    let rows = events("disconnect", true);
    assert_eq!(rows.len(), 5);
    assert!(rows.iter().all(|r| r["final"] != true));
    assert_eq!(rows[4]["ok"], false);
    assert_eq!(rows[4]["kind"], "InvalidData");
}

#[test]
fn stream_is_exclusive_to_modern_joins() {
    for args in [
        &["join", "127.0.0.1:1", "--stream", "--json"][..],
        &["join", "127.0.0.1:1", "--stream", "--stream"],
        &["versions", "--stream"],
        &["status", "127.0.0.1:1", "--stream"],
        &[
            "legacy-login",
            "127.0.0.1:1",
            "--stream",
            "--protocol",
            "29",
        ],
    ] {
        let result = Command::new(env!("CARGO_BIN_EXE_voxel-link"))
            .args(args)
            .output()
            .unwrap();
        let value: Value = serde_json::from_slice(&result.stdout).unwrap();
        assert!(!result.status.success());
        assert_eq!(value["kind"], "InvalidInput");
    }
}
