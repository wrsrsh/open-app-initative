use std::io::{self, Write};
use std::net::TcpListener;
use std::thread;
use std::time::{Duration, Instant};
use voxel_link::transport::{Endpoint, status};
use voxel_link::wire::{Decoder, Encoder, Fields, put_string};

#[test]
fn loopback_only_before_dns_or_network() {
    for value in [
        "127.0.0.1:0",
        "0.0.0.0:25565",
        "192.0.2.1:123",
        "[::]:45",
        "[2001:db8::1]:12",
    ] {
        assert!(Endpoint::local(value.parse().unwrap(), Duration::from_secs(1)).is_err());
    }
    for value in ["127.0.0.1:25565", "[::1]:1234"] {
        assert!(Endpoint::local(value.parse().unwrap(), Duration::from_secs(1)).is_ok());
        assert!(Endpoint::local(value.parse().unwrap(), Duration::ZERO).is_err());
    }
}

fn probe(mode: &str) -> io::Result<voxel_link::transport::Status> {
    let server = TcpListener::bind("127.0.0.1:0")?;
    let address = server.local_addr()?;
    thread::scope(|s| {
        let sender = s.spawn(move || {
            let (mut peer,remote) = server.accept().unwrap();
            assert!(remote.ip().is_loopback());
            peer.set_read_timeout(Some(Duration::from_secs(3))).unwrap();
            let mut input = Decoder::default();
            let mut out = Encoder::default();
            let req = input.read(&mut peer, None).unwrap();
            assert_eq!(req.id, 0);
            let mut hello = Fields(req.data);
            assert_eq!(hello.var().unwrap(), -1);
            assert_eq!(hello.string(255).unwrap(), "127.0.0.1");
            assert_eq!(u16::from_be_bytes(hello.array().unwrap()), address.port());
            assert_eq!(hello.var().unwrap(), 1);
            hello.end().unwrap();
            let ask = input.read(&mut peer,None).unwrap();
            assert_eq!(ask.id,0);
            assert!(ask.data.is_empty());
            let mut json = vec![];
            let raw = match mode {
                "garbage" => "{",
                "missing" => "{}",
                _ => r#"{"version":{"name":"lab\u001b\n","protocol":340},"players":{"online":2,"max":9}}"#,
            };
            put_string(&mut json, raw).unwrap();
            peer.write_all(out.encode(0,&json,None).unwrap()).unwrap();
            if matches!(mode,"missing"|"garbage"){return;}
            let ping=input.read(&mut peer,None).unwrap();
            assert_eq!(ping.id,1);
            let mut nonce=ping.data.to_vec();
            assert_eq!(nonce.len(),8);
            if mode=="wrong" { nonce[0] ^= 1; }
            peer.write_all(out.encode(1,&nonce,None).unwrap()).unwrap();
        });
        let result = status(Endpoint::local(address, Duration::from_secs(2))?, -1);
        sender.join().unwrap();
        result
    })
}

#[test]
fn status_needs_a_matching_ping_and_typed_fields() {
    let value = probe("echo").unwrap();
    assert_eq!(
        (
            value.protocol,
            value.version.as_str(),
            value.online,
            value.capacity
        ),
        (340, "lab", Some(2), Some(9))
    );
    for mode in ["wrong", "missing", "garbage"] {
        assert_eq!(probe(mode).unwrap_err().kind(), io::ErrorKind::InvalidData);
    }
}

#[test]
fn a_slow_peer_cannot_renew_the_session_deadline() {
    let server = TcpListener::bind("127.0.0.1:0").unwrap();
    let address = server.local_addr().unwrap();
    let worker = thread::spawn(move || {
        let (mut stream, _) = server.accept().unwrap();
        for _ in 0..16 {
            if stream.write_all(&[20]).is_err() {
                break;
            }
            thread::sleep(Duration::from_millis(35));
        }
    });
    let start = Instant::now();
    let error = status(
        Endpoint::local(address, Duration::from_millis(125)).unwrap(),
        -1,
    )
    .unwrap_err();
    assert_eq!(error.kind(), io::ErrorKind::TimedOut);
    assert!(start.elapsed() < Duration::from_millis(500));
    worker.join().unwrap();
}
