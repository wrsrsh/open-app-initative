//! The executable test consumes the real CLI stream from a separate process.
//! The example provides only the listener for these cases.
#![forbid(unsafe_code)]
#[path = "../examples/local_peer.rs"]
mod local_peer;

use serde_json::{Value, json};
use std::{
    io::{self, Read, Write},
    net::{Ipv4Addr, SocketAddr, TcpStream},
    process::{Command, Stdio},
    thread,
    time::{Duration, Instant},
};
use voxel_link::wire::{Decoder, Encoder, put_string, put_var};

fn options(release: &str) -> [String; 2] {
    ["--listen".into(), release.into()]
}

fn check_ready(doc: &Value) -> SocketAddr {
    assert_eq!(doc["kind"], "local-peer-ready");
    assert_eq!(doc["synthetic"], true);
    let addr: SocketAddr = doc["address"].as_str().unwrap().parse().unwrap();
    assert_eq!(addr.ip(), Ipv4Addr::LOCALHOST);
    assert_ne!(addr.port(), 0);
    addr
}

fn via_cli(release: &str) -> (Value, Vec<Value>) {
    let mut running = None;
    let result = local_peer::run(&options(release), |ready| {
        let addr = check_ready(ready);
        let command = ready["command"].as_str().unwrap();
        assert_eq!(
            command,
            format!("voxel-link join {addr} --protocol {release} --until disconnect --stream")
        );
        let mut child = Command::new(env!("CARGO_BIN_EXE_voxel-link"))
            .args(command.split_ascii_whitespace().skip(1))
            .args(["--timeout-ms", "3500"])
            .stdin(Stdio::null())
            .stdout(Stdio::piped())
            .spawn()?;
        let pipe = child.stdout.take().unwrap();
        let output = thread::spawn(move || {
            let mut data = String::new();
            pipe.take(32768).read_to_string(&mut data).unwrap();
            data
        });
        running = Some((child, output));
        Ok(())
    });
    let (mut child, output) = running.expect("standalone process started");
    let deadline = Instant::now() + Duration::from_secs(2);
    let status = loop {
        if let Some(exit) = child.try_wait().unwrap() {
            break exit;
        }
        if Instant::now() >= deadline {
            let _ = child.kill();
            let _ = child.wait();
            panic!("CLI did not finish after the one-shot exchange");
        }
        thread::sleep(Duration::from_millis(2));
    };
    let data = output.join().unwrap();
    assert!(status.success());
    assert!(data.len() < 32768);
    assert!(!data.contains("LabVisitor") && !data.contains("Done"));
    let docs = data
        .lines()
        .map(|line| serde_json::from_str(line).unwrap())
        .collect();
    (result.unwrap(), docs)
}

#[test]
fn command_line_receipts_agree_with_the_peer_and_observer() {
    let summary =
        local_peer::run(&[], |_| panic!("in-process run started a manual listener")).unwrap();
    assert_eq!(summary["client_events_checked"], true);
    let sessions = summary["sessions"].as_array().unwrap();
    assert_eq!(sessions.len(), 3);
    for (run, (release, number)) in
        sessions
            .iter()
            .zip([("1.8.8", 47), ("1.20.4", 765), ("26.4", 778)])
    {
        let (report, docs) = via_cli(release);
        let peer = &report["session"];
        assert_eq!(report["ok"], true);
        assert_eq!(report["client_events_checked"], false);
        assert_eq!(peer["protocol"], number);
        assert_eq!(peer["release"], release);
        let mut events = vec!["join", "position", "keepalive", "position", "keepalive"];
        if number != 47 {
            events.extend(["configuration", "join", "position", "keepalive"]);
        }
        events.push("disconnect");
        assert_eq!(run["events"], json!(events));
        assert_eq!(docs.len(), events.len());
        let mut previous_us = 0;
        for (i, event) in docs.iter().enumerate() {
            assert_eq!(event["event"], events[i]);
            assert_eq!(event["protocol"], number);
            assert_eq!(event["ok"], true);
            assert_eq!(event["sequence"], i + 1);
            assert_eq!(event["schema_version"], 1);
            assert_eq!(event["final"], i + 1 == events.len());
            let elapsed = event["session_us"].as_u64().unwrap();
            assert!(elapsed >= previous_us);
            previous_us = elapsed;
        }
        assert_eq!(docs[3]["position"], json!([9.5, 70.5, -14.25]));
        assert_eq!(docs[3]["rotation"], json!([26., -6.]));
        if number != 47 {
            assert_eq!(docs[5]["joined"], false);
            assert!(docs[5]["entity"].is_null());
            assert_eq!(docs[5]["position"], json!([0., 0., 0.]));
            assert_eq!(docs[6]["entity"], 72);
            assert_eq!(docs[7]["position"], json!([1., 0.5, -2.]));
        }
        let last = docs.last().unwrap();
        assert_eq!(last["disconnected"], true);
        assert_eq!(last["position"], run["final_position"]);
        for (field, observation) in [
            ("frames_in", "peer_frames_sent"),
            ("frames_out", "peer_frames_received"),
            ("keepalives", "verified_keepalive_replies"),
            ("teleports", "verified_position_replies"),
            ("configurations", "verified_configuration_replies"),
        ] {
            assert_eq!(last[field], peer[observation]);
            assert_eq!(run[observation], peer[observation]);
        }
    }
}

#[test]
fn cannot_select_an_arbitrary_release_or_external_address() {
    for args in [
        options("1.8.9"),
        options("example.invalid:1"),
        ["--host".into(), "0.0.0.0".into()],
    ] {
        let error = local_peer::run(&args, |_| panic!("must reject before listening")).unwrap_err();
        assert_eq!(error.kind(), io::ErrorKind::InvalidInput);
    }
}

// A well-framed reply with one altered byte must fail even if the client
// sends the right packet ID and the correct number of bytes.
fn changed_reply(addr: SocketAddr, change_pose: bool) {
    let timeout = Duration::from_secs(3);
    let mut socket = TcpStream::connect_timeout(&addr, timeout).unwrap();
    socket.set_write_timeout(Some(timeout)).unwrap();
    socket.set_read_timeout(Some(timeout)).unwrap();
    let mut tx = Encoder::default();
    let mut rx = Decoder::default();
    let mut hello = vec![47];
    put_string(&mut hello, "127.0.0.1").unwrap();
    hello.extend(addr.port().to_be_bytes());
    hello.push(2);
    socket
        .write_all(tx.encode(0, &hello, None).unwrap())
        .unwrap();
    let mut profile = Vec::new();
    put_string(&mut profile, "LabVisitor").unwrap();
    socket
        .write_all(tx.encode(0, &profile, None).unwrap())
        .unwrap();
    assert_eq!(rx.read(&mut socket, None).unwrap().id, 2);
    assert_eq!(rx.read(&mut socket, None).unwrap().id, 1);
    socket
        .write_all(tx.encode(0x15, b"\x05en_US\x04\x00\x01\x00", None).unwrap())
        .unwrap();
    let pose = rx.read(&mut socket, None).unwrap();
    assert_eq!(pose.id, 8);
    let mut body = pose.data.to_vec();
    if change_pose {
        body[0] ^= 1;
    }
    socket
        .write_all(tx.encode(6, &body, None).unwrap())
        .unwrap();
    if !change_pose {
        let prompt = rx.read(&mut socket, None).unwrap();
        assert_eq!(prompt.id, 0);
        let mut wrong = Vec::new();
        put_var(&mut wrong, -32);
        assert_eq!(prompt.data.len(), wrong.len());
        assert_ne!(prompt.data, wrong);
        socket
            .write_all(tx.encode(0, &wrong, None).unwrap())
            .unwrap();
    }
}

#[test]
fn byte_mismatch_prevents_peer_confirmation() {
    for change_pose in [true, false] {
        thread::scope(|scope| {
            let error = local_peer::run(&options("1.8.8"), |ready| {
                let addr = check_ready(ready);
                scope.spawn(move || changed_reply(addr, change_pose));
                Ok(())
            })
            .unwrap_err();
            assert_eq!(error.kind(), io::ErrorKind::InvalidData);
            assert!(error.to_string().contains("reply payload"));
        });
    }
}
