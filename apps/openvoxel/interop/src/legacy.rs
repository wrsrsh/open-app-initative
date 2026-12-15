//! Explicit, single-address probes for the pre-Netty wire format.
//!
//! This is a separate number space. In particular, 47 denotes legacy 1.4.2
//! here and modern 1.8.x in the post-Netty index. Never negotiate by guessing.

use std::io::{self, ErrorKind, Read, Write};
use std::net::{SocketAddr, TcpStream};
use std::time::{Duration, Instant};

#[derive(Copy, Clone, Debug, Eq, PartialEq)]
pub struct LegacyProtocol {
    pub number: i32,
    pub releases: &'static [&'static str],
}

/// Exact stable release labels, in the legacy protocol number space.
pub static PROTOCOLS: &[LegacyProtocol] = &[
    LegacyProtocol {
        number: 22,
        releases: &["1.0.0"],
    },
    LegacyProtocol {
        number: 23,
        releases: &["1.1"],
    },
    LegacyProtocol {
        number: 28,
        releases: &["1.2.1", "1.2.2", "1.2.3"],
    },
    LegacyProtocol {
        number: 29,
        releases: &["1.2.4", "1.2.5"],
    },
    LegacyProtocol {
        number: 39,
        releases: &["1.3.1", "1.3.2"],
    },
    LegacyProtocol {
        number: 47,
        releases: &["1.4.2"],
    },
    LegacyProtocol {
        number: 49,
        releases: &["1.4.4", "1.4.5"],
    },
    LegacyProtocol {
        number: 51,
        releases: &["1.4.6", "1.4.7"],
    },
    LegacyProtocol {
        number: 60,
        releases: &["1.5", "1.5.1"],
    },
    LegacyProtocol {
        number: 61,
        releases: &["1.5.2"],
    },
    LegacyProtocol {
        number: 73,
        releases: &["1.6.1"],
    },
    LegacyProtocol {
        number: 74,
        releases: &["1.6.2"],
    },
    LegacyProtocol {
        number: 78,
        releases: &["1.6.4"],
    },
];

pub fn by_number(number: i32) -> Option<&'static LegacyProtocol> {
    PROTOCOLS.iter().find(|p| p.number == number)
}

pub fn by_version(version: &str) -> Option<&'static LegacyProtocol> {
    PROTOCOLS.iter().find(|p| p.releases.contains(&version))
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct LegacyStatus {
    /// The server's advertised number. Simple responses have no number.
    pub protocol: Option<i32>,
    /// The server's reported label, which can differ from the requested one.
    pub version: Option<String>,
    pub online: u32,
    pub capacity: u32,
    /// Time from starting the connection through receipt of the full response.
    pub elapsed: Duration,
}

#[cold]
fn invalid(detail: &'static str) -> io::Error {
    io::Error::new(ErrorKind::InvalidData, detail)
}

fn expired() -> io::Error {
    io::Error::new(ErrorKind::TimedOut, "legacy exchange deadline elapsed")
}

fn normalize_timeout(error: io::Error) -> io::Error {
    match error.kind() {
        ErrorKind::WouldBlock | ErrorKind::TimedOut => expired(),
        _ => error,
    }
}

// Each actual read or write, including a partial read inside read_exact,
// receives only the time remaining on the original monotonic deadline.
struct Exchange {
    socket: TcpStream,
    started: Instant,
    deadline: Instant,
}

impl Exchange {
    fn connect(address: SocketAddr, timeout: Duration) -> io::Result<Self> {
        if !address.ip().is_loopback() {
            return Err(io::Error::new(
                ErrorKind::PermissionDenied,
                "legacy probes require a loopback address",
            ));
        }
        if address.port() == 0 || timeout.is_zero() {
            return Err(io::Error::new(
                ErrorKind::InvalidInput,
                "expected a nonzero port and timeout",
            ));
        }
        let started = Instant::now();
        let deadline = started.checked_add(timeout).ok_or_else(|| {
            io::Error::new(ErrorKind::InvalidInput, "legacy timeout is too large")
        })?;
        let socket = TcpStream::connect_timeout(&address, timeout).map_err(normalize_timeout)?;
        Ok(Self {
            socket,
            started,
            deadline,
        })
    }

    fn remaining(&self) -> io::Result<Duration> {
        self.deadline
            .checked_duration_since(Instant::now())
            .filter(|left| !left.is_zero())
            .ok_or_else(expired)
    }

    fn elapsed(&self) -> io::Result<Duration> {
        self.remaining()?;
        Ok(self.started.elapsed())
    }

    fn read_bytes<const N: usize>(&mut self) -> io::Result<[u8; N]> {
        let mut bytes = [0; N];
        self.read_exact(&mut bytes)?;
        Ok(bytes)
    }

    fn read_text(&mut self, max_units: usize) -> io::Result<String> {
        let size = i16::from_be_bytes(self.read_bytes()?);
        if size < 0 || size as usize > max_units {
            return Err(invalid("invalid legacy UTF-16 length"));
        }
        let mut bytes = vec![0; 2 * size as usize];
        self.read_exact(&mut bytes)?;
        let units = bytes
            .as_chunks::<2>()
            .0
            .iter()
            .map(|pair| u16::from_be_bytes([pair[0], pair[1]]));
        char::decode_utf16(units)
            .collect::<Result<String, _>>()
            .map_err(|_| invalid("invalid legacy UTF-16 data"))
    }
}

impl Read for Exchange {
    fn read(&mut self, buffer: &mut [u8]) -> io::Result<usize> {
        self.socket.set_read_timeout(Some(self.remaining()?))?;
        self.socket.read(buffer).map_err(normalize_timeout)
    }
}

impl Write for Exchange {
    fn write(&mut self, bytes: &[u8]) -> io::Result<usize> {
        self.socket.set_write_timeout(Some(self.remaining()?))?;
        self.socket.write(bytes).map_err(normalize_timeout)
    }

    fn flush(&mut self) -> io::Result<()> {
        self.socket.flush()
    }
}

fn put_text(out: &mut Vec<u8>, value: &str) -> io::Result<()> {
    let size = i16::try_from(value.encode_utf16().count()).map_err(|_| {
        io::Error::new(
            ErrorKind::InvalidInput,
            "legacy text exceeds signed short length",
        )
    })?;
    out.extend(size.to_be_bytes());
    for unit in value.encode_utf16() {
        out.extend(unit.to_be_bytes());
    }
    Ok(())
}

fn status_request(address: SocketAddr, protocol: i32) -> io::Result<Vec<u8>> {
    let mut request = vec![0xfe];
    match protocol {
        22 | 23 | 28 | 29 | 39 => {}
        47 | 49 | 51 | 60 | 61 => request.push(1),
        73 | 74 | 78 => {
            request.extend([1, 0xfa]);
            put_text(&mut request, "MC|PingHost")?;
            let mut payload = vec![protocol as u8];
            put_text(&mut payload, &address.ip().to_string())?;
            payload.extend(i32::from(address.port()).to_be_bytes());
            // The channel payload length counts bytes. String lengths count
            // UTF-16 code units. A numeric IP address is at most 45 bytes here.
            request.extend((payload.len() as i16).to_be_bytes());
            request.extend(payload);
        }
        _ => {
            return Err(io::Error::new(
                ErrorKind::Unsupported,
                "unknown legacy protocol number",
            ));
        }
    }
    Ok(request)
}

fn decimal(field: &str) -> io::Result<u32> {
    if !field.bytes().all(|b| b.is_ascii_digit()) {
        return Err(invalid("legacy status count is not decimal"));
    }
    field
        .parse()
        .map_err(|_| invalid("missing or out-of-range legacy status number"))
}

fn parse_status(body: &str, elapsed: Duration) -> io::Result<LegacyStatus> {
    let (protocol, version, online, capacity) = if let Some(rest) = body.strip_prefix("§1\0") {
        let mut fields = rest.split('\0');
        let (Some(number), Some(label), Some(_motd), Some(current), Some(maximum), None) = (
            fields.next(),
            fields.next(),
            fields.next(),
            fields.next(),
            fields.next(),
            fields.next(),
        ) else {
            return Err(invalid("wrong number of extended status fields"));
        };
        if label.trim().is_empty() || label.chars().any(char::is_control) {
            return Err(invalid("invalid legacy version label"));
        }
        let number = i32::try_from(decimal(number)?)
            .map_err(|_| invalid("legacy protocol number out of range"))?;
        (Some(number), Some(label.to_owned()), current, maximum)
    } else {
        if body.contains('\0') {
            return Err(invalid("unexpected legacy status format"));
        }
        // The message can have embedded section signs for color codes.
        let mut fields = body.rsplitn(3, '§');
        let (Some(maximum), Some(current), Some(_motd)) =
            (fields.next(), fields.next(), fields.next())
        else {
            return Err(invalid("missing legacy player counts"));
        };
        (None, None, current, maximum)
    };
    Ok(LegacyStatus {
        protocol,
        version,
        online: decimal(online)?,
        capacity: decimal(capacity)?,
        elapsed,
    })
}

/// Request the status of one explicit loopback endpoint. No discovery,
/// fallback connection, login or externally supplied host name is used.
pub fn status(address: SocketAddr, protocol: i32, timeout: Duration) -> io::Result<LegacyStatus> {
    let request = status_request(address, protocol)?;
    let mut exchange = Exchange::connect(address, timeout)?;
    exchange.write_all(&request)?;
    if exchange.read_bytes::<1>()? != [0xff] {
        return Err(invalid("unexpected legacy status packet ID"));
    }
    let text = exchange.read_text(i16::MAX as usize)?;
    parse_status(&text, exchange.elapsed()?)
}

fn validate_username(username: &str) -> io::Result<()> {
    if !(1..=16).contains(&username.len())
        || !username
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'_')
    {
        return Err(io::Error::new(
            ErrorKind::InvalidInput,
            "use a 1–16 character local name with ASCII letters, digits or underscores",
        ));
    }
    Ok(())
}

/// A complete first reply. No key exchange or account login is attempted.
#[derive(Copy, Clone, Debug, Eq, PartialEq)]
pub enum GreetingReply {
    Challenge,
    Disconnect,
}

/// An observation of the first packet only. No peer text or key bytes escape.
#[derive(Copy, Clone, Debug, Eq, PartialEq)]
pub struct LegacyGreeting {
    pub reply: GreetingReply,
    pub elapsed: Duration,
}

fn read_greeting(exchange: &mut Exchange) -> io::Result<GreetingReply> {
    match exchange.read_bytes::<1>()?[0] {
        0xfd => {
            // Treat every ID, including the empty string and "-", identically.
            // The size limits are local parser policy, not a key validation.
            let id = exchange.read_text(20)?;
            if !id.bytes().all(|b| matches!(b, b' '..=b'~')) {
                return Err(invalid("invalid legacy server identifier"));
            }
            let size = i16::from_be_bytes(exchange.read_bytes()?);
            if !(1..=4096).contains(&size) {
                return Err(invalid("invalid legacy key length"));
            }
            // Consume the declared bytes without retaining or interpreting the key.
            let mut scratch = [0; 256];
            let mut left = size as usize;
            while left != 0 {
                let n = left.min(scratch.len());
                exchange.read_exact(&mut scratch[..n])?;
                left -= n;
            }
            if i16::from_be_bytes(exchange.read_bytes()?) != 4 {
                return Err(invalid("unexpected legacy challenge length"));
            }
            exchange.read_bytes::<4>()?;
            Ok(GreetingReply::Challenge)
        }
        0xff => {
            exchange.read_text(256)?;
            Ok(GreetingReply::Disconnect)
        }
        _ => Err(invalid("unexpected legacy greeting packet")),
    }
}

/// Send one pre-Netty greeting to an isolated local listener. Success means
/// one bounded envelope was read. It never means the peer accepted a login.
pub fn greeting(
    address: SocketAddr,
    protocol: i32,
    username: &str,
    timeout: Duration,
) -> io::Result<LegacyGreeting> {
    if !matches!(protocol, 39 | 47 | 49 | 51 | 60 | 61 | 73 | 74 | 78) {
        return Err(io::Error::new(
            ErrorKind::Unsupported,
            "choose a mapped legacy protocol from 39 through 78",
        ));
    }
    validate_username(username)?;
    let mut request = vec![0x02, protocol as u8];
    put_text(&mut request, username)?;
    put_text(&mut request, &address.ip().to_string())?;
    request.extend(i32::from(address.port()).to_be_bytes());
    let mut exchange = Exchange::connect(address, timeout)?;
    exchange.write_all(&request)?;
    let reply = read_greeting(&mut exchange)?;
    Ok(LegacyGreeting {
        reply,
        elapsed: exchange.elapsed()?,
    })
}

/// Evidence for a single pre-encryption, offline-only login exchange.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct LegacyLogin {
    /// Identifier from a complete server Login response.
    pub entity_id: i32,
    /// Set only after the server sent a keep-alive and we wrote its exact echo.
    pub keep_alive: Option<i32>,
    /// Time to the complete Login packet, excluding the optional echo.
    pub elapsed: Duration,
}

fn require_login_packet(exchange: &mut Exchange, expected: u8) -> io::Result<()> {
    match exchange.read_bytes::<1>()?[0] {
        id if id == expected => Ok(()),
        0xff => Err(io::Error::new(
            ErrorKind::ConnectionAborted,
            "legacy peer rejected login",
        )),
        0xfc | 0xfd => Err(io::Error::new(
            ErrorKind::Unsupported,
            "legacy key exchange unsupported",
        )),
        _ => Err(invalid("unexpected legacy login packet ID")),
    }
}

/// Probe one explicit offline loopback peer on protocol 22, 23, 28 or 29.
///
/// Never answers an authentication challenge. After accepting a full Login
/// packet, echo at most one immediately following keep-alive. Stop at the
/// first other unframed packet. No packet body is scanned for control IDs.
pub fn login(
    address: SocketAddr,
    protocol: i32,
    username: &str,
    timeout: Duration,
) -> io::Result<LegacyLogin> {
    let seeded = matches!(protocol, 22 | 23);
    if !seeded && !matches!(protocol, 28 | 29) {
        return Err(io::Error::new(
            ErrorKind::Unsupported,
            "legacy login requires protocol 22, 23, 28 or 29",
        ));
    }
    validate_username(username)?;
    let mut handshake = vec![0x02];
    if seeded {
        // The endpoint suffix first appears in the 1.2 series.
        put_text(&mut handshake, username)?;
    } else {
        put_text(&mut handshake, &format!("{username};{address}"))?;
    }
    let mut exchange = Exchange::connect(address, timeout)?;
    exchange.write_all(&handshake)?;
    require_login_packet(&mut exchange, 0x02)?;
    if exchange.read_text(64)? != "-" {
        return Err(io::Error::new(
            ErrorKind::Unsupported,
            "legacy peer did not explicitly offer offline login",
        ));
    }

    let mut request = vec![0x01];
    request.extend(protocol.to_be_bytes());
    put_text(&mut request, username)?;
    if seeded {
        request.extend(0_i64.to_be_bytes());
        if protocol == 23 {
            // 1.1 added a level type. The client sends an empty placeholder.
            put_text(&mut request, "")?;
        }
        request.extend([0; 8]); // one i32 and four bytes
    } else {
        put_text(&mut request, "default")?;
        request.extend([0; 11]); // two i32 fields and three bytes
    }
    exchange.write_all(&request)?;
    require_login_packet(&mut exchange, 0x01)?;
    let entity_id = i32::from_be_bytes(exchange.read_bytes()?);
    if seeded {
        // The 1.0 and 1.1 reply has a reserved empty string and signed seed.
        exchange.read_text(0)?;
        exchange.read_bytes::<8>()?;
        if protocol == 23 && exchange.read_text(16)?.is_empty() {
            return Err(invalid("missing legacy level type"));
        }
        // Mode i32, dimension i8, difficulty i8, height u8, player limit u8.
        exchange.read_bytes::<8>()?;
    } else {
        exchange.read_text(16)?;
        exchange.read_text(16)?;
        // The dimension widened to i32 and the seed left this packet in 1.2.
        exchange.read_bytes::<11>()?;
    }
    let elapsed = exchange.elapsed()?;

    let keep_alive = match exchange.read_bytes::<1>() {
        Ok([0x00]) => {
            let id = exchange.read_bytes::<4>()?;
            let mut echo = [0; 5];
            echo[1..].copy_from_slice(&id);
            exchange.write_all(&echo)?;
            Some(i32::from_be_bytes(id))
        }
        Ok([0xff]) => {
            return Err(io::Error::new(
                ErrorKind::ConnectionAborted,
                "legacy peer disconnected after login",
            ));
        }
        Ok([0xfc | 0xfd]) => {
            return Err(io::Error::new(
                ErrorKind::Unsupported,
                "legacy key exchange unsupported",
            ));
        }
        Ok(_) => None,
        Err(error) if matches!(error.kind(), ErrorKind::UnexpectedEof | ErrorKind::TimedOut) => {
            None
        }
        Err(error) => return Err(error),
    };

    Ok(LegacyLogin {
        entity_id,
        keep_alive,
        elapsed,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn release_numbers_and_wire_formats_are_explicit() {
        let address = SocketAddr::from(([127, 0, 0, 1], 25565));
        let expected = [
            ("1.0.0", 22),
            ("1.1", 23),
            ("1.2.1", 28),
            ("1.2.2", 28),
            ("1.2.3", 28),
            ("1.2.4", 29),
            ("1.2.5", 29),
            ("1.3.1", 39),
            ("1.3.2", 39),
            ("1.4.2", 47),
            ("1.4.4", 49),
            ("1.4.5", 49),
            ("1.4.6", 51),
            ("1.4.7", 51),
            ("1.5", 60),
            ("1.5.1", 60),
            ("1.5.2", 61),
            ("1.6.1", 73),
            ("1.6.2", 74),
            ("1.6.4", 78),
        ];
        assert_eq!(PROTOCOLS.len(), 13);
        assert_eq!(
            PROTOCOLS.iter().map(|p| p.releases.len()).sum::<usize>(),
            expected.len()
        );
        assert!(PROTOCOLS.windows(2).all(|a| a[0].number < a[1].number));
        for (name, number) in expected {
            let entry = by_version(name).unwrap();
            assert_eq!(entry.number, number);
            assert_eq!(by_number(number), Some(entry));
            let bytes = status_request(address, number).unwrap();
            match number {
                22..=39 => assert_eq!(bytes, [0xfe]),
                47..=61 => assert_eq!(bytes, [0xfe, 1]),
                _ => {
                    assert_eq!(&bytes[0..5], &[0xfe, 1, 0xfa, 0, 11]);
                    assert_eq!(bytes[29], number as u8);
                }
            }
        }
        for name in [
            "",
            "1.2",
            "1.3",
            "1.4.3",
            "1.6",
            "1.6.3",
            "1.6.4-pre",
            "1.7.2",
            "1.8",
            "47",
        ] {
            assert!(by_version(name).is_none());
        }
        for n in [
            i32::MIN,
            0,
            4,
            5,
            21,
            24,
            26,
            40,
            45,
            48,
            59,
            72,
            77,
            79,
            778,
            i32::MAX,
        ] {
            assert!(by_number(n).is_none());
            assert_eq!(
                status_request(address, n).unwrap_err().kind(),
                ErrorKind::Unsupported
            );
        }
    }

    #[test]
    fn extended_status_request_has_two_different_length_units() {
        let address = SocketAddr::from(([127, 0, 0, 1], 25565));
        // UTF-16BE channel and address. Payload = 1 + 2 + 18 + 4 bytes.
        assert_eq!(
            status_request(address, 78).unwrap(),
            [
                0xfe, 0x01, 0xfa, 0, 11, 0, b'M', 0, b'C', 0, b'|', 0, b'P', 0, b'i', 0, b'n', 0,
                b'g', 0, b'H', 0, b'o', 0, b's', 0, b't', 0, 25, 78, 0, 9, 0, b'1', 0, b'2', 0,
                b'7', 0, b'.', 0, b'0', 0, b'.', 0, b'0', 0, b'.', 0, b'1', 0, 0, 0x63, 0xdd,
            ]
        );
        let address = SocketAddr::from((std::net::Ipv6Addr::LOCALHOST, 65535));
        let bytes = status_request(address, 73).unwrap();
        assert_eq!(
            &bytes[27..],
            &[0, 13, 73, 0, 3, 0, b':', 0, b':', 0, b'1', 0, 0, 255, 255]
        );
    }

    #[test]
    fn simple_reply_preserves_absence_of_unreported_metadata() {
        for line in ["§1Blue §lcolor§8§7", "🦀§8§7", "§8§7"] {
            let result = parse_status(line, Duration::ZERO).unwrap();
            assert_eq!((result.online, result.capacity), (8, 7));
            assert_eq!((result.protocol, result.version), (None, None));
        }
    }

    #[test]
    fn extended_reply_uses_reported_number_without_clamping() {
        let reply = parse_status("§1\0 99\0Other\0note\0x\0y", Duration::ZERO);
        assert!(reply.is_err());
        let body = ["§1", "340", "Other build", "§e🦀", "0", "20"].join("\0");
        let result = parse_status(&body, Duration::ZERO).unwrap();
        assert_eq!(result.protocol, Some(340));
        assert_eq!(result.version.as_deref(), Some("Other build"));
        assert_eq!((result.online, result.capacity), (0, 20));
    }

    #[test]
    fn reject_invalid_status_shapes_and_numbers() {
        for body in [
            "",
            "disconnected",
            "§1",
            "x§1",
            "§§0",
            "x§-1§0",
            "x§+1§1",
            "x§1§ 0",
            "x§1§4294967296",
            "§1\0",
            "v\0name§0§2",
            "§1\0n\0version\0x\0a\0b",
            "§1|7|bad\nversion|x|0|1",
            "§1|7||x|0|1",
            "§1|7|version|x|0|1|extra",
            "§1|7|version|x|1",
            "§1|2147483648|v|x|0|1",
        ] {
            let err = parse_status(&body.replace('|', "\0"), Duration::ZERO).unwrap_err();
            assert_eq!(err.kind(), ErrorKind::InvalidData, "{body:?}");
        }
    }
}
