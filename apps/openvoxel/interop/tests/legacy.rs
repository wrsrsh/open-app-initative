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

fn text_field(value: &str) -> Vec<u8> {
    reply(value)[1..].to_vec()
}

fn check_handshake(stream: &mut TcpStream) {
    let address = stream.local_addr().unwrap();
    let expected = text_field(&format!("Bench_09;127.0.0.1:{}", address.port()));
    assert_eq!(read_n(stream, 1), [0x02]);
    assert_eq!(read_n(stream, expected.len()), expected);
}

fn check_offline_request(stream: &mut TcpStream, number: i32) {
    check_handshake(stream);
    stream.write_all(&[2, 0, 1, 0, b'-']).unwrap();
    assert_eq!(read_n(stream, 1), [0x01]);
    assert_eq!(read_n(stream, 4), number.to_be_bytes());
    let user = text_field("Bench_09");
    assert_eq!(read_n(stream, user.len()), user);
    let level = text_field("default");
    assert_eq!(read_n(stream, level.len()), level);
    assert_eq!(read_n(stream, 11), [0; 11]);
}

fn offline_receipt() -> Vec<u8> {
    let mut bytes = vec![0x01];
    bytes.extend(3481i32.to_be_bytes());
    bytes.extend(text_field(""));
    bytes.extend(text_field("default"));
    bytes.extend(0i32.to_be_bytes());
    bytes.extend((-1i32).to_be_bytes());
    bytes.extend([1, 0, 10]);
    bytes
}

// One ASCII code unit makes the complete 0x02 request five bytes. These
// literal fixtures catch a host suffix or a leaked 1.2 level placeholder.
fn early_handshake(stream: &mut TcpStream) {
    assert_eq!(read_n(stream, 5), [0x02, 0, 1, 0, b'Q']);
}

fn early_request(stream: &mut TcpStream, number: i32) {
    early_handshake(stream);
    stream.write_all(&[0x02, 0, 1, 0, b'-']).unwrap();
    // 1.0 has a zero i64 and eight more zero bytes. 1.1 adds an
    // empty string's two-byte length between those groups.
    let (wire, size) = match number {
        22 => (0x16, 25),
        23 => (0x17, 27),
        _ => unreachable!(),
    };
    let mut expected = vec![0; size];
    expected[..9].copy_from_slice(&[1, 0, 0, 0, wire, 0, 1, 0, b'Q']);
    assert_eq!(read_n(stream, size), expected);
}

fn early_receipt(number: i32) -> Vec<u8> {
    // Entity -17, reserved empty string and an arbitrary eight-byte seed.
    let mut packet = vec![
        1, 255, 255, 255, 239, 0, 0, 0x92, 0, 0x01, 0x02, 0, 0xff, 0x56, 0x78,
    ];
    if number == 23 {
        packet.extend(text_field("SUPERFLAT"));
    }
    // Mode, signed dimension byte, difficulty, height, capacity.
    packet.extend([0, 0, 0, 1, 0xff, 2, 128, 12]);
    packet
}

#[test]
fn early_seeded_replies_end_exactly_before_the_first_keep_alive() {
    for (number, id) in [(22, i32::MIN), (23, i32::MAX)] {
        let result = fixture(
            move |mut stream| {
                early_request(&mut stream, number);
                let mut receipt = early_receipt(number);
                let mut next = vec![0];
                next.extend(id.to_be_bytes());
                receipt.extend(&next);
                for part in receipt.chunks(3) {
                    stream.write_all(part).unwrap();
                }
                assert_eq!(read_n(&mut stream, 5), next);
                assert_eq!(stream.read(&mut [0]).unwrap(), 0);
            },
            |address| legacy::login(address, number, "Q", BUDGET),
        )
        .unwrap();
        assert_eq!(result.entity_id, -17);
        assert_eq!(result.keep_alive, Some(id));
        assert!(result.elapsed < BUDGET);
    }
}

fn early_exchange(number: i32, packet: Vec<u8>) -> io::Result<legacy::LegacyLogin> {
    fixture(
        move |mut stream| {
            early_request(&mut stream, number);
            stream.write_all(&packet).unwrap();
        },
        |address| legacy::login(address, number, "Q", BUDGET),
    )
}

#[test]
fn a_seeded_login_requires_every_byte_even_without_an_echo() {
    for number in [22, 23] {
        let packet = early_receipt(number);
        for end in 0..packet.len() {
            let error = early_exchange(number, packet[..end].to_vec()).unwrap_err();
            assert_eq!(
                error.kind(),
                ErrorKind::UnexpectedEof,
                "{number} prefix {end}"
            );
        }
        let result = early_exchange(number, packet.clone()).unwrap();
        assert_eq!(result.entity_id, -17);
        assert_eq!(result.keep_alive, None);
        let mut partial = packet;
        partial.extend([0, 0x7f, 0xff]);
        let error = early_exchange(number, partial).unwrap_err();
        assert_eq!(error.kind(), ErrorKind::UnexpectedEof);
    }
}

#[test]
fn early_level_and_reserved_fields_are_bounded() {
    for number in [22, 23] {
        let error = early_exchange(number, vec![1, 0, 0, 0, 1, 0, 1]).unwrap_err();
        assert_eq!(error.kind(), ErrorKind::InvalidData);
    }
    // The level type follows the seed in 1.1. A malformed field cannot be
    // consumed as the first bytes of a 1.0 server mode.
    for invalid in [&[0, 0][..], &[0, 17], &[0, 1, 0xd8, 0], &[0xff, 0xff]] {
        let mut packet = early_receipt(23);
        packet.truncate(15);
        packet.extend(invalid);
        let error = early_exchange(23, packet).unwrap_err();
        assert_eq!(error.kind(), ErrorKind::InvalidData);
    }
}

#[test]
fn early_login_never_answers_a_non_offline_handshake() {
    for number in [22, 23] {
        for marker in ["", "+", "--", "- ", "7b"] {
            let result = fixture(
                move |mut stream| {
                    early_handshake(&mut stream);
                    let mut response = vec![2];
                    response.extend(text_field(marker));
                    stream.write_all(&response).unwrap();
                    assert_eq!(stream.read(&mut [0]).unwrap(), 0);
                },
                |address| legacy::login(address, number, "Q", BUDGET),
            );
            assert_eq!(result.unwrap_err().kind(), ErrorKind::Unsupported);
        }
    }
}

#[test]
fn offline_login_and_keep_alive_preserve_signed_ids() {
    for (number, id) in [(28, i32::MIN), (29, 0), (29, 0x10203040)] {
        let result = fixture(
            move |mut stream| {
                check_offline_request(&mut stream, number);
                let mut response = offline_receipt();
                response.push(0x00);
                response.extend(id.to_be_bytes());
                for part in response.chunks(2) {
                    stream.write_all(part).unwrap();
                }
                assert_eq!(read_n(&mut stream, 1), [0x00]);
                assert_eq!(read_n(&mut stream, 4), id.to_be_bytes());
            },
            |address| legacy::login(address, number, "Bench_09", BUDGET),
        )
        .unwrap();
        assert_eq!(result.entity_id, 3481);
        assert_eq!(result.keep_alive, Some(id));
        assert!(result.elapsed < BUDGET);
    }
}

#[test]
fn only_an_explicit_offline_marker_permits_login() {
    for (packet, expected) in [
        (vec![0x02, 0, 0], ErrorKind::Unsupported),
        (vec![0x02, 0, 1, 0, b'?'], ErrorKind::Unsupported),
        (vec![0xfd], ErrorKind::Unsupported),
        (vec![0xff], ErrorKind::ConnectionAborted),
        (vec![0x02, 0, 65], ErrorKind::InvalidData),
        (vec![0x01], ErrorKind::InvalidData),
    ] {
        let result = fixture(
            move |mut stream| {
                check_handshake(&mut stream);
                stream.write_all(&packet).unwrap();
                let mut one = [0; 1];
                assert_eq!(stream.read(&mut one).unwrap(), 0);
            },
            |address| legacy::login(address, 29, "Bench_09", BUDGET),
        );
        assert_eq!(result.unwrap_err().kind(), expected);
    }
}

#[test]
fn a_full_login_is_required_and_truncated_keep_alive_fails() {
    let mut short_login = offline_receipt();
    short_login.pop();
    let mut short_ping = offline_receipt();
    short_ping.extend([0x00, 0x11, 0x22]);
    for (packet, expected) in [
        (short_login, ErrorKind::UnexpectedEof),
        (short_ping, ErrorKind::UnexpectedEof),
        (vec![0x01, 0, 0, 0, 7, 0, 17], ErrorKind::InvalidData),
        (vec![0xff], ErrorKind::ConnectionAborted),
        (vec![0xfd], ErrorKind::Unsupported),
    ] {
        let result = fixture(
            move |mut stream| {
                check_offline_request(&mut stream, 29);
                stream.write_all(&packet).unwrap();
            },
            |address| legacy::login(address, 29, "Bench_09", BUDGET),
        );
        assert_eq!(result.unwrap_err().kind(), expected);
    }
}

#[test]
fn login_alone_does_not_claim_a_keep_alive() {
    for next in [vec![], vec![0x06, 0, 0, 0, 0, 0]] {
        let result = fixture(
            move |mut stream| {
                check_offline_request(&mut stream, 29);
                let mut packet = offline_receipt();
                packet.extend(next);
                stream.write_all(&packet).unwrap();
            },
            |address| legacy::login(address, 29, "Bench_09", BUDGET),
        )
        .unwrap();
        assert_eq!(result.entity_id, 3481);
        assert_eq!(result.keep_alive, None);
    }
}

#[test]
fn unsupported_logins_and_invalid_names_do_not_connect() {
    let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, 0)).unwrap();
    listener.set_nonblocking(true).unwrap();
    let address = listener.local_addr().unwrap();
    for n in [21, 24, 27, 30, 39, 47, 78, 778] {
        assert_eq!(
            legacy::login(address, n, "Bench_09", BUDGET)
                .unwrap_err()
                .kind(),
            ErrorKind::Unsupported
        );
    }
    for name in [
        "",
        "bad;host",
        "two words",
        "12345678901234567",
        "nonascii🦀",
    ] {
        for number in [22, 23, 28, 29] {
            assert_eq!(
                legacy::login(address, number, name, BUDGET)
                    .unwrap_err()
                    .kind(),
                ErrorKind::InvalidInput
            );
        }
    }
    assert_eq!(listener.accept().unwrap_err().kind(), ErrorKind::WouldBlock);
}

#[test]
fn receipt_stays_distinct_from_a_missing_follow_up() {
    let result = fixture(
        |mut stream| {
            check_offline_request(&mut stream, 29);
            stream.write_all(&offline_receipt()).unwrap();
            // Do not supply any post-login control packet. The bounded probe
            // must close the connection when the original budget expires.
            let mut byte = [0];
            assert_eq!(stream.read(&mut byte).unwrap(), 0);
        },
        |address| legacy::login(address, 29, "Bench_09", Duration::from_millis(400)),
    )
    .unwrap();
    assert_eq!(result.entity_id, 3481);
    assert_eq!(result.keep_alive, None);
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
