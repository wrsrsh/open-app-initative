//! Verify the legacy and modern command namespaces at process boundaries.
use serde_json::Value;
use std::{
    io::{Read, Write},
    net::{Ipv4Addr, TcpListener, TcpStream},
    process::Command,
    thread,
    time::Duration,
};
use voxel_link::legacy::PROTOCOLS;

fn cli(args: &[&str], success: bool) -> Value {
    let output = Command::new(env!("CARGO_BIN_EXE_voxel-link"))
        .args(args)
        .arg("--json")
        .output()
        .expect("CLI");
    let result: Value = serde_json::from_slice(&output.stdout).unwrap();
    assert_eq!(output.status.success(), success, "{args:?} {result}");
    assert_eq!(result["ok"], success);
    assert!(output.stderr.is_empty());
    result
}

#[test]
fn version_namespaces_keep_the_two_protocol_47s_distinct() {
    let data = cli(&["versions"], true);
    let earlier = data["legacy"].as_array().unwrap();
    let modern = data["versions"].as_array().unwrap();
    assert_eq!((earlier.len(), modern.len()), (13, 53));
    assert_eq!(
        earlier
            .iter()
            .filter(|r| r["offline_login"] == true)
            .count(),
        4
    );
    assert_eq!(
        earlier
            .iter()
            .map(|p| p["releases"].as_array().unwrap().len())
            .sum::<usize>(),
        20
    );
    assert_eq!(
        earlier.iter().find(|p| p["protocol"] == 47).unwrap()["releases"][0],
        "1.4.2"
    );
    let family = modern.iter().find(|p| p["protocol"] == 47).unwrap();
    assert!(
        family["releases"]
            .as_array()
            .unwrap()
            .iter()
            .any(|s| s == "1.8.8")
    );
}

fn u16_text(s: &str) -> Vec<u8> {
    let mut bytes = u16::try_from(s.encode_utf16().count())
        .unwrap()
        .to_be_bytes()
        .to_vec();
    bytes.extend(s.encode_utf16().flat_map(u16::to_be_bytes));
    bytes
}

fn with_listener(
    operation: &str,
    release: &str,
    exchange: impl FnOnce(&mut TcpStream) + Send + 'static,
) -> Value {
    let server = TcpListener::bind((Ipv4Addr::LOCALHOST, 0)).unwrap();
    let addr = server.local_addr().unwrap().to_string();
    server.set_nonblocking(true).unwrap();
    let peer = thread::spawn(move || {
        let end = std::time::Instant::now() + Duration::from_secs(4);
        let mut socket = loop {
            match server.accept() {
                Ok((socket, addr)) => {
                    assert!(addr.ip().is_loopback());
                    break socket;
                }
                Err(e)
                    if e.kind() == std::io::ErrorKind::WouldBlock
                        && std::time::Instant::now() < end =>
                {
                    thread::sleep(Duration::from_millis(1))
                }
                Err(e) => panic!("accept: {e}"),
            }
        };
        socket.set_nonblocking(false).unwrap();
        socket
            .set_read_timeout(Some(Duration::from_secs(2)))
            .unwrap();
        socket
            .set_write_timeout(Some(Duration::from_secs(2)))
            .unwrap();
        exchange(&mut socket);
    });
    let doc = cli(
        &[
            operation,
            &addr,
            "--protocol",
            release,
            "--timeout-ms",
            "3000",
        ],
        true,
    );
    peer.join().unwrap();
    doc
}

#[test]
fn greeting_observes_one_reply_per_legacy_label_without_leaking_peer_data() {
    for p in PROTOCOLS.iter().filter(|p| p.number >= 39) {
        for &release in p.releases {
            for response in ["challenge", "disconnect"] {
                let n = p.number;
                let doc = with_listener("legacy-greeting", release, move |stream| {
                    let mut request = vec![0x02, n as u8];
                    request.extend(u16_text("LabVisitor"));
                    request.extend(u16_text("127.0.0.1"));
                    request.extend(i32::from(stream.local_addr().unwrap().port()).to_be_bytes());
                    let mut received = vec![0; request.len()];
                    stream.read_exact(&mut received).unwrap();
                    assert_eq!(received, request);

                    let mut payload = Vec::new();
                    if response == "challenge" {
                        payload.push(0xfd);
                        payload.extend(u16_text("-"));
                        payload.extend(257_i16.to_be_bytes());
                        payload.extend([0x9a; 257]);
                        payload.extend(4_i16.to_be_bytes());
                        payload.extend(b"test");
                    } else {
                        payload.push(0xff);
                        payload.extend(u16_text("Private example 🌲"));
                    }
                    for fragment in payload.chunks(3) {
                        stream.write_all(fragment).unwrap();
                    }
                    // Even a "-" server ID must never produce a key response.
                    assert_eq!(stream.read(&mut [0; 1]).unwrap(), 0);
                });
                assert!(doc["elapsed_us"].is_u64());
                assert_eq!(
                    doc,
                    serde_json::json!({
                        "kind":"legacy-greeting", "requested_protocol":n,
                        "reply":response, "elapsed_us":doc["elapsed_us"],
                        "ok":true, "response_sent":false,"login":false,"play":false
                    })
                );
            }
        }
    }
}

#[test]
fn greeting_cannot_fall_back_to_a_different_login_or_modern_protocol() {
    let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, 0)).unwrap();
    listener.set_nonblocking(true).unwrap();
    let addr = listener.local_addr().unwrap().to_string();
    for (release, kind) in [
        ("1.0.0", "Unsupported"),
        ("29", "Unsupported"),
        ("1.8.8", "InvalidInput"),
        ("46", "InvalidInput"),
        ("auto", "InvalidInput"),
    ] {
        let report = cli(&["legacy-greeting", &addr, "--protocol", release], false);
        assert_eq!(report["kind"], kind);
    }
    assert_eq!(
        listener.accept().unwrap_err().kind(),
        std::io::ErrorKind::WouldBlock
    );
}

#[test]
fn every_legacy_release_selects_the_expected_wire_format() {
    for p in PROTOCOLS {
        for &release in p.releases {
            let n = p.number;
            let doc = with_listener("legacy-status", release, move |stream| {
                let mut req = vec![
                    0;
                    match n {
                        22..=39 => 1,
                        47..=61 => 2,
                        _ => 54,
                    }
                ];
                stream.read_exact(&mut req).unwrap();
                assert_eq!(req[0], 254);
                if n >= 47 {
                    assert_eq!(req[1], 1);
                }
                if n >= 73 {
                    assert_eq!(req[2], 250);
                    assert_eq!(req[29], n as u8);
                    assert_eq!(
                        req[50..],
                        u32::from(stream.local_addr().unwrap().port()).to_be_bytes()
                    );
                }
                let text = if n < 47 {
                    "Lab§2§7".to_owned()
                } else {
                    ["§1", &n.to_string(), release, "Lab", "2", "7"].join("\0")
                };
                stream
                    .write_all(&[&[255_u8][..], &u16_text(&text)].concat())
                    .unwrap();
            });
            assert_eq!(doc["kind"], "legacy-status");
            assert_eq!(doc["requested_protocol"], n);
            assert_eq!(doc["players"], 2);
            assert_eq!(doc["capacity"], 7);
            if n < 47 {
                assert!(doc["version"].is_null() && doc["protocol"].is_null());
            } else {
                assert_eq!(doc["version"], release);
                assert_eq!(doc["protocol"], n);
            }
        }
    }
}

#[test]
fn all_seven_early_login_labels_stop_at_login() {
    for (n, release) in [
        (22_i32, "1.0.0"),
        (23, "1.1"),
        (28, "1.2.1"),
        (28, "1.2.2"),
        (28, "1.2.3"),
        (29, "1.2.4"),
        (29, "1.2.5"),
    ] {
        let doc = with_listener("legacy-login", release, move |stream| {
            let addr = stream.local_addr().unwrap();
            let mut expect = vec![2];
            if n <= 23 {
                expect.extend(u16_text("LabVisitor"));
            } else {
                expect.extend(u16_text(&format!("LabVisitor;{addr}")));
            }
            let mut bytes = vec![0; expect.len()];
            stream.read_exact(&mut bytes).unwrap();
            assert_eq!(bytes, expect);
            stream.write_all(&[2, 0, 1, 0, b'-']).unwrap();
            expect = vec![1];
            expect.extend(n.to_be_bytes());
            expect.extend(u16_text("LabVisitor"));
            if n <= 23 {
                expect.extend(0_i64.to_be_bytes());
                if n == 23 {
                    expect.extend(u16_text(""));
                }
                expect.extend([0; 8]);
            } else {
                expect.extend(u16_text("default"));
                expect.extend([0; 11]);
            }
            bytes.resize(expect.len(), 0);
            stream.read_exact(&mut bytes).unwrap();
            assert_eq!(bytes, expect);
            let mut reply = vec![1];
            reply.extend(51_i32.to_be_bytes());
            reply.extend(u16_text(""));
            if n <= 23 {
                reply.extend((-2_i64).to_be_bytes());
                if n == 23 {
                    reply.extend(u16_text("DEFAULT"));
                }
                reply.extend(1_i32.to_be_bytes());
                reply.extend([0xff, 1, 128, 9]);
            } else {
                reply.extend(u16_text("default"));
                reply.extend([0; 8]);
                reply.extend([1, 0, 9]);
            }
            reply.extend([0, 0xff, 0xff, 0xff, 0xce]);
            stream.write_all(&reply).unwrap();
            let mut echo = [0; 5];
            stream.read_exact(&mut echo).unwrap();
            assert_eq!(echo, [0, 0xff, 0xff, 0xff, 0xce]);
        });
        assert_eq!(doc["kind"], "legacy-login");
        assert_eq!(doc["protocol"], n);
        assert_eq!(doc["entity"], 51);
        assert_eq!(doc["keepalives"], 1);
        assert_eq!(doc["login"], true);
        assert!(doc.get("joined").is_none());
    }
}

#[test]
fn unsupported_and_ambiguous_modes_fail_before_tcp() {
    const ADDR: &str = "127.0.0.1:1";
    for args in [
        &["legacy-status", ADDR][..],
        &["legacy-status", ADDR, "--protocol", "auto"],
        &["legacy-status", ADDR, "--protocol", "1.8.8"],
        &["legacy-login", ADDR, "--protocol", "29", "--until", "join"],
        &["join", ADDR, "--protocol", "1.4.2"],
        &[
            "legacy-login",
            ADDR,
            "--protocol",
            "1.2.5",
            "--protocol",
            "28",
        ],
    ] {
        let doc = cli(args, false);
        assert_eq!(doc["kind"], "InvalidInput");
    }
}

#[test]
fn invalid_profiles_fail_before_status_detection_or_login() {
    for selector in [None, Some("auto"), Some("47"), Some("1.8.8")] {
        for name in ["", "not-valid", "béta", "abcdefghijklmnopq"] {
            let server = TcpListener::bind((Ipv4Addr::LOCALHOST, 0)).unwrap();
            server.set_nonblocking(true).unwrap();
            let addr = server.local_addr().unwrap().to_string();
            let mut args = vec!["join", &addr, "--name", name, "--timeout-ms", "200"];
            if let Some(label) = selector {
                args.extend(["--protocol", label]);
            }
            let report = cli(&args, false);
            assert!(
                server
                    .accept()
                    .is_err_and(|e| e.kind() == std::io::ErrorKind::WouldBlock),
                "invalid profile caused a connection with {selector:?}"
            );
            assert_eq!(
                report,
                serde_json::json!({
                    "ok": false, "kind": "InvalidData",
                    "error": "use 1–16 ASCII letters, digits or underscores for the local profile"
                })
            );
        }
    }
}
