//! A protocol 47 login challenge must stop the real CLI, including at the
//! compression transition. This peer does not use the Voxel Link codec.
use serde_json::Value;
use std::{
    collections::BTreeSet,
    io::{ErrorKind, Read, Write},
    net::{IpAddr, Ipv4Addr, Ipv6Addr, Shutdown, TcpListener},
    process::Command,
    thread,
    time::{Duration, Instant},
};

const LIMIT: Duration = Duration::from_secs(4);
// Synthetic login packet 1, empty ID, opaque placeholder and four token bytes.
const BODY: &[u8] = b"\x01\x00\x08sentinel\x04ping";
// Independent vector from zlib.compress(BODY), with its Adler-32 trailer.
const ZLIB: &[u8] = &[
    0x78, 0x9c, 0x63, 0x64, 0xe0, 0x28, 0x4e, 0xcd, 0x2b, 0xc9, 0xcc, 0x4b, 0xcd, 0x61, 0x29, 0xc8,
    0xcc, 0x4b, 0x07, 0x00, 0x25, 0x23, 0x05, 0x1e,
];

fn short(bytes: &[u8]) -> Vec<u8> {
    assert!(bytes.len() < 128);
    let mut frame = vec![bytes.len() as u8];
    frame.extend(bytes);
    frame
}

fn negotiated(threshold: u8, size: u8, data: &[u8]) -> Vec<u8> {
    // Set Compression and the next frame share a write.
    let mut bytes = short(&[3, threshold]);
    bytes.extend(short(&[&[size][..], data].concat()));
    bytes
}

fn check(ip: IpAddr, selector: &str, output: &str, bytes: &[u8], kind: &str) {
    let listener = TcpListener::bind((ip, 0)).unwrap();
    let addr = listener.local_addr().unwrap();
    listener.set_nonblocking(true).unwrap();
    let result = thread::scope(|scope| {
        let client = scope.spawn(|| {
            Command::new(env!("CARGO_BIN_EXE_voxel-link"))
                .args([
                    "join",
                    &addr.to_string(),
                    "--protocol",
                    selector,
                    output,
                    "--timeout-ms",
                    "1800",
                ])
                .output()
                .unwrap()
        });
        let until = Instant::now() + LIMIT;
        let (mut stream, from) = loop {
            match listener.accept() {
                Ok(connection) => break connection,
                Err(e) if e.kind() == ErrorKind::WouldBlock && Instant::now() < until => {
                    thread::sleep(Duration::from_millis(1));
                }
                Err(e) => panic!("accept failed for {addr}: {e}"),
            }
        };
        assert_eq!(from.ip(), ip);
        stream.set_nonblocking(false).unwrap();
        stream.set_read_timeout(Some(LIMIT)).unwrap();
        stream.set_write_timeout(Some(LIMIT)).unwrap();
        let mut hello = vec![0, 47];
        hello.extend(short(ip.to_string().as_bytes()));
        hello.extend(addr.port().to_be_bytes());
        hello.push(2);
        let mut request = short(&hello);
        request.extend(short(b"\x00\x0aLabVisitor"));
        let mut actual = vec![0; request.len()];
        stream.read_exact(&mut actual).unwrap();
        assert_eq!(actual, request);
        stream.write_all(bytes).unwrap();
        stream.shutdown(Shutdown::Write).unwrap();
        assert_eq!(stream.read(&mut [0]).unwrap(), 0, "unexpected login reply");
        client.join().unwrap()
    });
    assert_eq!(result.status.code(), Some(1));
    assert!(result.stderr.is_empty());
    // Parsing the entire stream also rejects a spurious progress record.
    let doc: Value = serde_json::from_slice(&result.stdout).unwrap();
    assert_eq!(doc["kind"], kind, "{ip} {selector} {bytes:02x?}: {doc}");
    assert_eq!(doc["ok"], false);
    assert!(doc["error"].is_string());
    assert_eq!(doc.as_object().unwrap().len(), 3);
}

#[test]
fn refuses_only_after_validating_the_whole_frame_and_never_answers() {
    let n = BODY.len() as u8;
    let complete = [
        short(BODY),
        negotiated(127, 0, BODY),
        negotiated(0, n, ZLIB),
    ];
    let mut prefixes = BTreeSet::new();
    for wire in &complete {
        for end in 0..wire.len() {
            prefixes.insert(&wire[..end]);
        }
    }
    assert_eq!(prefixes.len(), 63);

    let mut corrupt = ZLIB.to_vec();
    *corrupt.last_mut().unwrap() ^= 1;
    let malformed = [
        negotiated(0, n, &corrupt),
        negotiated(0, n, &ZLIB[..ZLIB.len() - 1]),
        negotiated(0, n, &[ZLIB, b"\x00"].concat()),
        negotiated(0, n, &[ZLIB, ZLIB].concat()),
        negotiated(0, n - 1, ZLIB),
        negotiated(0, n + 1, ZLIB),
        negotiated(n + 1, n, ZLIB),
    ];
    for ip in [
        IpAddr::V4(Ipv4Addr::LOCALHOST),
        IpAddr::V6(Ipv6Addr::LOCALHOST),
    ] {
        for (selector, mode) in [("47", "--json"), ("1.8.8", "--stream")] {
            for prefix in &prefixes {
                check(ip, selector, mode, prefix, "UnexpectedEof");
            }
            for wire in &malformed {
                check(ip, selector, mode, wire, "InvalidData");
            }
            for wire in &complete {
                check(ip, selector, mode, wire, "PermissionDenied");
            }
        }
    }
}
