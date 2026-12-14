//! Private, loopback-only wire fixtures. No external server, package or runtime.
use std::io::{self, ErrorKind, Read, Write};
use std::net::{Ipv4Addr, SocketAddr, TcpListener, TcpStream};
use std::thread;
use std::time::{Duration, Instant};
use voxel_link::legacy::{self, LegacyStatus};

const BUDGET: Duration = Duration::from_secs(3);

fn fixture<R>(
    peer: impl FnOnce(TcpStream) + Send + 'static,
    operation: impl FnOnce(SocketAddr) -> R,
) -> R {
    let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, 0)).unwrap();
    let address = listener.local_addr().unwrap();
    listener.set_nonblocking(true).unwrap();
    let worker = thread::spawn(move || {
        let start = Instant::now();
        loop {
            match listener.accept() {
                Ok((stream, remote)) => {
                    assert!(remote.ip().is_loopback());
                    stream.set_nonblocking(false).unwrap();
                    stream.set_read_timeout(Some(BUDGET)).unwrap();
                    stream.set_write_timeout(Some(BUDGET)).unwrap();
                    peer(stream);
                    return;
                }
                Err(e) if e.kind() == ErrorKind::WouldBlock && start.elapsed() < BUDGET => {
                    thread::sleep(Duration::from_millis(1));
                }
                Err(e) => panic!("fixture could not accept: {e}"),
            }
        }
    });
    let result = operation(address);
    worker.join().unwrap();
    result
}

fn read_n(stream: &mut TcpStream, count: usize) -> Vec<u8> {
    let mut result = vec![0; count];
    stream.read_exact(&mut result).unwrap();
    result
}

fn reply(text: &str) -> Vec<u8> {
    let mut bytes = vec![0xff];
    let units: Vec<_> = text.encode_utf16().collect();
    bytes.extend(u16::try_from(units.len()).unwrap().to_be_bytes());
    bytes.extend(units.into_iter().flat_map(u16::to_be_bytes));
    bytes
}

fn exchange(protocol: i32, expected: &'static [u8], bytes: Vec<u8>) -> io::Result<LegacyStatus> {
    fixture(
        move |mut stream| {
            assert_eq!(read_n(&mut stream, expected.len()), expected);
            stream.write_all(&bytes).unwrap();
        },
        |address| legacy::status(address, protocol, BUDGET),
    )
}

#[test]
fn legacy_single_byte_ping_with_formatted_message() {
    for n in [22, 23, 28, 29, 39] {
        let result = exchange(n, &[0xfe], reply("§1Local §a🦀§3§64")).unwrap();
        assert_eq!((result.protocol, result.version), (None, None));
        assert_eq!((result.online, result.capacity), (3, 64));
        assert!(result.elapsed < BUDGET);
    }
}

#[test]
fn two_byte_ping_keeps_reported_release_even_when_different() {
    for n in [47, 49, 51, 60, 61] {
        let body = ["§1", "61", "1.5.2", "§eLocal", "1", "20"].join("\0");
        let result = exchange(n, &[0xfe, 1], reply(&body)).unwrap();
        assert_eq!(result.protocol, Some(61));
        assert_eq!(result.version.as_deref(), Some("1.5.2"));
        assert_eq!((result.online, result.capacity), (1, 20));
    }
}

#[test]
fn host_ping_encodes_its_actual_address_then_reads_fragmented_utf16() {
    for n in [73, 74, 78] {
        let result = fixture(
            move |mut stream| {
                let port = stream.local_addr().unwrap().port();
                let packet = read_n(&mut stream, 54);
                assert_eq!(&packet[0..5], &[0xfe, 1, 0xfa, 0, 11]);
                assert_eq!(&packet[5..27], b"\0M\0C\0|\0P\0i\0n\0g\0H\0o\0s\0t");
                assert_eq!(&packet[27..32], &[0, 25, n as u8, 0, 9]);
                assert_eq!(&packet[32..50], b"\x001\x002\x007\0.\x000\0.\x000\0.\x001");
                assert_eq!(&packet[50..54], &u32::from(port).to_be_bytes());
                let response = reply(&["§1", "78", "1.6.4", "local 🦀", "4", "90"].join("\0"));
                for part in response.chunks(3) {
                    stream.write_all(part).unwrap();
                    thread::sleep(Duration::from_millis(1));
                }
            },
            |address| legacy::status(address, n, BUDGET),
        )
        .unwrap();
        assert_eq!(result.protocol, Some(78));
        assert_eq!(result.version.as_deref(), Some("1.6.4"));
        assert_eq!((result.online, result.capacity), (4, 90));
    }
}

#[test]
fn malformed_and_short_replies_are_not_status_reports() {
    for bytes in [
        vec![0x00],
        vec![0xff, 0x80, 0x00],
        vec![0xff, 0xff, 0xff],
        vec![0xff, 0, 1, 0xd8, 0],
        vec![0xff, 0, 0],
        reply("not a status"),
        reply("§1\0wrong"),
        reply("x§2§-1"),
    ] {
        assert_eq!(
            exchange(22, &[0xfe], bytes).unwrap_err().kind(),
            ErrorKind::InvalidData
        );
    }
    for bytes in [vec![], vec![0xff, 0], vec![0xff, 0, 2, 0, 88, 0]] {
        assert_eq!(
            exchange(22, &[0xfe], bytes).unwrap_err().kind(),
            ErrorKind::UnexpectedEof
        );
    }
}

#[test]
fn partial_reads_do_not_extend_the_total_budget() {
    let result = fixture(
        |mut stream| {
            assert_eq!(read_n(&mut stream, 1), [0xfe]);
            for byte in reply("long enough message§0§20") {
                if stream.write_all(&[byte]).is_err() {
                    return;
                }
                thread::sleep(Duration::from_millis(20));
            }
        },
        |address| legacy::status(address, 39, Duration::from_millis(150)),
    );
    assert_eq!(result.unwrap_err().kind(), ErrorKind::TimedOut);
}

#[test]
fn bad_parameters_are_rejected_before_opening_a_socket() {
    let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, 0)).unwrap();
    listener.set_nonblocking(true).unwrap();
    let address = listener.local_addr().unwrap();
    assert_eq!(
        legacy::status(address, 4, BUDGET).unwrap_err().kind(),
        ErrorKind::Unsupported
    );
    for timeout in [Duration::ZERO, Duration::MAX] {
        assert_eq!(
            legacy::status(address, 78, timeout).unwrap_err().kind(),
            ErrorKind::InvalidInput
        );
    }
    let zero_port = SocketAddr::from((Ipv4Addr::LOCALHOST, 0));
    assert_eq!(
        legacy::status(zero_port, 78, BUDGET).unwrap_err().kind(),
        ErrorKind::InvalidInput
    );
    assert_eq!(listener.accept().unwrap_err().kind(), ErrorKind::WouldBlock);
}
