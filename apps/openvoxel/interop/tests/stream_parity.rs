//! Byte compatibility with the original JSON snapshot, including when stdout
//! drains slowly. Only the measured session time may differ across executions.
#![forbid(unsafe_code)]

use serde_json::{Value, json};
use std::{
    io::{self, Read, Write},
    net::{Ipv4Addr, TcpListener},
    process::{Command, Stdio},
    thread,
    time::{Duration, Instant},
};
use voxel_link::wire::{Decoder, Encoder, put_string};

const ECHOES: usize = 3072;
const LIMIT: Duration = Duration::from_secs(5);
const POSITION: [f64; 3] = [0.0, 70.0, -12.25];
const ANGLES: [f32; 2] = [0.1, -8.017];

fn session(mode: &str, pause: bool) -> String {
    let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, 0)).unwrap();
    listener.set_nonblocking(true).unwrap();
    let deadline = Instant::now() + LIMIT;
    let mut child = Command::new(env!("CARGO_BIN_EXE_voxel-link"))
        .args([
            "join",
            &listener.local_addr().unwrap().to_string(),
            "--protocol",
            "1.8.8",
            "--until",
            "disconnect",
            "--timeout-ms",
            "4000",
            mode,
        ])
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    let (mut peer, addr) = loop {
        match listener.accept() {
            Ok(pair) => break pair,
            Err(e) if e.kind() == io::ErrorKind::WouldBlock && Instant::now() < deadline => {
                thread::sleep(Duration::from_millis(1));
            }
            Err(e) => panic!("accept: {e}"),
        }
    };
    assert!(addr.ip().is_loopback());
    peer.set_nonblocking(false).unwrap();
    peer.set_read_timeout(Some(LIMIT)).unwrap();
    peer.set_write_timeout(Some(LIMIT)).unwrap();
    let mut rx = Decoder::default();
    let mut tx = Encoder::default();
    for _ in 0..2 {
        assert_eq!(rx.read(&mut peer, None).unwrap().id, 0);
    }
    let mut login = Vec::new();
    put_string(&mut login, "00000000-0000-4000-8000-000000000001").unwrap();
    put_string(&mut login, "LabVisitor").unwrap();
    let mut entry = 71_i32.to_be_bytes().to_vec();
    entry.extend([1, 0, 1, 1]);
    put_string(&mut entry, "default").unwrap();
    entry.push(0);
    let mut pose = Vec::new();
    for coordinate in POSITION {
        pose.extend(coordinate.to_be_bytes());
    }
    for angle in ANGLES {
        pose.extend(angle.to_be_bytes());
    }
    pose.push(0);
    let mut burst = Vec::new();
    burst.extend(tx.encode(2, &login, None).unwrap());
    burst.extend(tx.encode(1, &entry, None).unwrap());
    burst.extend(tx.encode(8, &pose, None).unwrap());
    for i in 0..ECHOES {
        burst.extend(tx.encode(0, &[(i % 128) as u8], None).unwrap());
    }
    let mut reason = Vec::new();
    put_string(&mut reason, r#"{"text":"Done"}"#).unwrap();
    burst.extend(tx.encode(64, &reason, None).unwrap());
    peer.write_all(&burst).unwrap();
    assert_eq!(rx.read(&mut peer, None).unwrap().id, 0x15);
    let reply = rx.read(&mut peer, None).unwrap();
    assert_eq!((reply.id, reply.data), (6, pose.as_slice()));

    // Over 1 MiB of progress output is now due. Delay the drain until
    // after the first acknowledgement; never assume a platform pipe size.
    if pause {
        thread::sleep(Duration::from_millis(60));
    }
    let pipe = child.stdout.take().unwrap();
    let drain = thread::spawn(move || {
        let mut text = String::new();
        pipe.take(2 << 20).read_to_string(&mut text).unwrap();
        text
    });
    for i in 0..ECHOES {
        let reply = rx.read(&mut peer, None).unwrap();
        assert_eq!(reply.id, 0);
        assert_eq!(reply.data, [(i % 128) as u8]);
    }
    loop {
        if let Some(status) = child.try_wait().unwrap() {
            assert!(status.success());
            break;
        }
        if Instant::now() >= deadline {
            let _ = child.kill();
            let _ = child.wait();
            panic!("client did not finish");
        }
        thread::sleep(Duration::from_millis(1));
    }
    let output = drain.join().unwrap();
    assert!(output.ends_with('\n') && output.len() < 2 << 20);
    output
}

#[test]
fn direct_and_delayed_output_match_value_bytes_and_final_json() {
    for delayed in [false, true] {
        let output = session("--stream", delayed);
        assert!(output.len() > 1 << 20);
        let mut lines = output.split_terminator('\n');
        let mut previous = 0;
        let mut last = Value::Null;
        for index in 0..ECHOES + 3 {
            let line = lines.next().unwrap();
            let doc: Value = serde_json::from_str(line).unwrap();
            let elapsed = doc["session_us"].as_u64().unwrap();
            assert!(elapsed >= previous);
            previous = elapsed;
            let finished = index == ECHOES + 2;
            let moved = index > 0;
            let echoes = index.saturating_sub(1).min(ECHOES);
            let event = match index {
                0 => "join",
                1 => "position",
                _ if finished => "disconnect",
                _ => "keepalive",
            };
            // Frame bodies include the ID. Login and entry use 67 bytes
            // together, the position 34, each echo 2 and the disconnect 17.
            let mut expected = json!({
                "ok":true, "kind":"join", "protocol":47, "joined":true, "entity":71,
                "game_mode":1, "hardcore":false, "dimension":0,
                "view_distance":null, "simulation_distance":null, "joins":1,
                "keepalives":echoes, "teleports":usize::from(moved),
                "position":if moved { POSITION } else { [0.0; 3] },
                "rotation":if moved { ANGLES } else { [0.0; 2] },
                "configurations":0, "disconnected":finished, "compression":null,
                "frames_in":2+index, "frames_out":3+index-usize::from(finished),
                "decoded_bytes":67+34*usize::from(moved)+2*echoes+17*usize::from(finished),
                "session_us":elapsed
            });
            if finished {
                last = expected.clone();
            }
            expected["event"] = event.into();
            expected["final"] = finished.into();
            expected["sequence"] = (index + 1).into();
            expected["schema_version"] = 1.into();
            assert_eq!(line, expected.to_string());
        }
        assert_eq!(lines.next(), None);
        let one = session("--json", false);
        let result: Value = serde_json::from_str(&one).unwrap();
        last["session_us"] = result["session_us"].as_u64().unwrap().into();
        assert_eq!(one, format!("{last}\n"));
    }
}
