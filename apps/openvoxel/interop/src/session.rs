//! State transitions and acknowledgements for isolated, volunteer test servers.
//! This transport has no account credentials. It stops on an authentication
//! challenge, transfer, mandatory terms, or an unsupported server request.
use crate::{
    transport::{Endpoint, Incoming, Outgoing},
    versions::Protocol,
    wire::{Fields, Packet, bad, put_string, put_var},
};
use md5::{Digest, Md5};
use std::io;
use std::time::{Duration, Instant};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Until {
    Join,
    KeepAlive,
    Disconnect,
}

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Pose {
    pub xyz: [f64; 3],
    pub angles: [f32; 2],
}

#[derive(Debug, Default)]
pub struct Report {
    pub joined: bool,
    pub entity: Option<i32>,
    pub entry: Option<crate::play_entry::Entry>,
    pub joins: u32,
    pub configurations: u32,
    pub keepalives: u32,
    pub teleports: u32,
    pub position: Pose,
    pub disconnected: bool,
    pub compression: Option<usize>,
    pub frames_in: u64,
    pub frames_out: u64,
    pub decoded_bytes: u64,
    pub elapsed: Duration,
}

/// Validate a local test profile before starting optional status detection.
/// Direct library sessions repeat this check before opening the login socket.
pub fn validate_name(name: &str) -> io::Result<()> {
    if !(1..=16).contains(&name.len())
        || !name.bytes().all(|b| b == b'_' || b.is_ascii_alphanumeric())
    {
        return Err(bad(
            "use 1–16 ASCII letters, digits or underscores for the local profile",
        ));
    }
    Ok(())
}

// The UUID v3 format used by offline test servers, never an account credential.
fn lab_uuid(name: &str) -> [u8; 16] {
    let mut hash = Md5::new();
    hash.update(b"OfflinePlayer:");
    hash.update(name.as_bytes());
    let mut bytes: [u8; 16] = hash.finalize().into();
    bytes[6] = (bytes[6] & 0x0f) | 0x30;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    bytes
}

fn login_start(number: i32, name: &str) -> io::Result<Vec<u8>> {
    validate_name(name)?;
    let mut buf = Vec::with_capacity(36);
    put_string(&mut buf, name)?;
    if (759..=760).contains(&number) {
        buf.push(0);
    } // no message-signing key
    if (760..=763).contains(&number) {
        buf.push(1);
    } // optional UUID present
    if number >= 760 {
        buf.extend_from_slice(&lab_uuid(name));
    }
    Ok(buf)
}

fn verify_identity(data: &[u8], version: i32, requested: &str) -> io::Result<u8> {
    let mut f = Fields(data);
    if version < 735 {
        let uuid = f.string(36)?;
        // Early peers use either 32 hex digits or an 8-4-4-4-12 identifier.
        let valid = match uuid.len() {
            32 => uuid.bytes().all(|ch| ch.is_ascii_hexdigit()),
            36 => uuid.bytes().enumerate().all(|(index, ch)| {
                if matches!(index, 8 | 13 | 18 | 23) {
                    ch == b'-'
                } else {
                    ch.is_ascii_hexdigit()
                }
            }),
            _ => false,
        };
        if !valid {
            return Err(bad("invalid profile identifier"));
        }
    } else {
        f.take(16)?;
    }
    let name = f.string(16)?;
    if name != requested {
        return Err(bad("the server selected a different profile"));
    }
    if version >= 759 {
        for _ in 0..f.length(1024)? {
            f.string(32767)?;
            f.string(32767)?;
            if f.flag()? {
                f.string(32767)?;
            }
        }
    }
    if (766..=767).contains(&version) {
        f.flag()?;
    }
    if version >= 776 {
        f.take(16)?;
    } // server session identifier
    let options = if version >= 778 { f.byte()? } else { 0 };
    f.end()?;
    Ok(options)
}

fn settings(number: i32) -> Vec<u8> {
    let mut data = Vec::with_capacity(19);
    data.extend_from_slice(if number < 335 {
        b"\x05en_US"
    } else {
        b"\x05en_us"
    });
    data.extend_from_slice(&[4, 0, 1]); // view distance, chat visibility and color
    if number < 47 {
        data.extend_from_slice(&[1, 0]);
    } else {
        data.push(0);
    }
    if number >= 107 {
        data.push(1);
    } // right-handed
    if number >= 755 {
        data.push(0);
    } // filtering
    if number >= 757 {
        data.push(0);
    } // do not list the test profile
    if number >= 768 {
        data.push(2);
    } // minimal particles
    data
}

fn no_cookie(data: &[u8]) -> io::Result<Vec<u8>> {
    let mut f = Fields(data);
    let key = f.string(32767)?;
    f.end()?;
    let mut reply = Vec::with_capacity(key.len() + 6);
    put_string(&mut reply, key)?;
    reply.push(0);
    Ok(reply)
}

// As of protocol 778 the threshold and its activation are separate messages.
// Send the acknowledgement in the current framing. A buffered next frame must
// be parsed with the new setting even if it arrived with the request.
fn acknowledge(
    reader: &mut Incoming,
    writer: &mut Outgoing,
    id: i32,
    options: u8,
    pending: usize,
) -> io::Result<()> {
    if options & 1 != 0 {
        return Err(io::Error::new(
            io::ErrorKind::PermissionDenied,
            "server requests encryption",
        ));
    }
    if options & !3 != 0 {
        return Err(bad("unrecognized connection options"));
    }
    writer.send(id, &[])?;
    if options & 2 != 0 {
        reader.compression = Some(pending);
        writer.compression = Some(pending);
    }
    Ok(())
}

fn login(reader: &mut Incoming, writer: &mut Outgoing, number: i32, name: &str) -> io::Result<()> {
    let mut pending = 0;
    for _ in 0..128 {
        let packet = reader.next()?;
        match packet.id {
            0 => return Err(bad("server rejected login")),
            1 => {
                return Err(io::Error::new(
                    io::ErrorKind::PermissionDenied,
                    "server requires an authenticated or encrypted session",
                ));
            }
            2 => {
                let options = verify_identity(packet.data, number, name)?;
                if number >= 764 {
                    acknowledge(reader, writer, 3, options, pending)?;
                }
                return Ok(());
            }
            3 if number >= 47 => {
                let mut f = Fields(packet.data);
                let n = f.var()?;
                f.end()?;
                if number >= 778 {
                    pending = usize::try_from(n).map_err(|_| bad("invalid staged threshold"))?;
                } else {
                    let threshold = usize::try_from(n).ok();
                    reader.compression = threshold;
                    writer.compression = threshold;
                }
            }
            4 if number >= 393 => {
                let mut f = Fields(packet.data);
                let sequence = f.var()?;
                f.string(32767)?;
                let mut response = Vec::with_capacity(6);
                put_var(&mut response, sequence);
                response.push(0); // extension unsupported
                writer.send(2, &response)?;
            }
            5 if number >= 766 => writer.send(4, &no_cookie(packet.data)?)?,
            6 if number >= 778 => {
                let options = exact(packet.data, 1)?[0];
                acknowledge(reader, writer, 5, options, pending)?;
            }
            _ => return Err(bad("unexpected login packet")),
        }
    }
    Err(bad("login exchange exceeded the packet budget"))
}

fn exact(data: &[u8], n: usize) -> io::Result<&[u8]> {
    if data.len() != n {
        return Err(bad("incorrect control packet width"));
    }
    Ok(data)
}

fn verify_reason(data: &[u8], number: i32) -> io::Result<()> {
    if number >= 765 {
        return crate::play_entry::validate_reason_nbt(data);
    }
    let mut fields = Fields(data);
    let reason = fields.string(262144)?;
    fields.end()?;
    let doc: serde_json::Value =
        serde_json::from_str(reason).map_err(|_| bad("invalid JSON disconnect reason"))?;
    match doc {
        serde_json::Value::String(_) | serde_json::Value::Object(_) => Ok(()),
        serde_json::Value::Array(items) if !items.is_empty() => Ok(()),
        _ => Err(bad("expected a disconnect text component")),
    }
}

fn configure(reader: &mut Incoming, writer: &mut Outgoing, number: i32) -> io::Result<()> {
    writer.send(0, &settings(number))?;
    let modern = number >= 766;
    let offset = i32::from(modern);
    // Post-processing data was inserted at 0x0a in 777.
    let extension = i32::from(number >= 777);
    for _ in 0..16384 {
        let packet = reader.next()?;
        match packet.id - offset {
            -1 if modern => writer.send(1, &no_cookie(packet.data)?)?,
            1 => {
                verify_reason(packet.data, number)?;
                return Err(bad("disconnected during configuration"));
            }
            2 => {
                exact(packet.data, 0)?;
                writer.send(2 + offset, &[])?;
                return Ok(());
            }
            3 => writer.send(3 + offset, exact(packet.data, 8)?)?,
            4 => writer.send(4 + offset, exact(packet.data, 4)?)?,
            id if modern && id == 13 + extension => {
                // No built-in data packs. The peer must send all required registries.
                let mut f = Fields(packet.data);
                for _ in 0..f.length(65536)? {
                    for _ in 0..3 {
                        f.string(32767)?;
                    }
                }
                f.end()?;
                writer.send(7, &[0])?;
            }
            id if modern && id == 10 + extension => {
                return Err(bad("server transfers are disabled"));
            }
            id if modern && id == 18 + extension => {
                return Err(bad("the server requires manual acceptance of its rules"));
            }
            _ => {} // consume registry, tag and channel payloads without installing content
        }
    }
    Err(bad("configuration exceeded the packet budget"))
}

fn position(packet: Packet<'_>, number: i32, previous: Pose) -> io::Result<(Pose, Option<i32>)> {
    let mut f = Fields(packet.data);
    let mut id = None;
    if number >= 768 {
        id = Some(f.var()?);
    }
    let mut result = Pose::default();
    for v in &mut result.xyz {
        *v = f64::from_be_bytes(f.array()?);
    }
    if number >= 768 {
        for _ in 0..3 {
            if !f64::from_be_bytes(f.array()?).is_finite() {
                return Err(bad("non-finite position delta"));
            }
        }
    } // velocity is validated without predicting movement
    for v in &mut result.angles {
        *v = f32::from_be_bytes(f.array()?);
    }
    let flags: u32 = if number >= 768 {
        u32::from_be_bytes(f.array()?)
    } else if number < 47 {
        f.flag()?;
        0
    } else {
        u32::from(f.byte()?)
    };
    if (107..768).contains(&number) {
        id = Some(f.var()?);
    }
    if (755..=761).contains(&number) {
        f.flag()?;
    }
    f.end()?;
    for i in 0..3 {
        if flags & (1 << i) != 0 {
            result.xyz[i] += previous.xyz[i];
        }
    }
    for i in 0..2 {
        if flags & (8 << i) != 0 {
            result.angles[i] += previous.angles[i];
        }
    }
    if !result.xyz.iter().all(|n| n.is_finite()) || !result.angles.iter().all(|n| n.is_finite()) {
        return Err(bad("non-finite position"));
    }
    Ok((result, id))
}

fn put_pose(bytes: &mut Vec<u8>, pose: &Pose, stance: bool) {
    bytes.extend_from_slice(&pose.xyz[0].to_be_bytes());
    if stance {
        bytes.extend_from_slice(&(pose.xyz[1] + 1.62).to_be_bytes());
    }
    bytes.extend_from_slice(&pose.xyz[1].to_be_bytes());
    bytes.extend_from_slice(&pose.xyz[2].to_be_bytes());
    bytes.extend_from_slice(&pose.angles[0].to_be_bytes());
    bytes.extend_from_slice(&pose.angles[1].to_be_bytes());
}

fn check_echo(version: i32, data: &[u8]) -> io::Result<()> {
    if version < 47 {
        exact(data, 4)?;
    } else if version < 340 {
        let mut f = Fields(data);
        f.var()?;
        f.end()?;
    } else {
        exact(data, 8)?;
    }
    Ok(())
}

/// A checkpoint emitted after a successful state change or control reply.
/// No server data is retained beyond the displayed numeric report.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Event {
    Join,
    Position,
    KeepAlive,
    Configuration,
    Disconnect,
}

impl Event {
    pub fn label(self) -> &'static str {
        match self {
            Self::Join => "join",
            Self::Position => "position",
            Self::KeepAlive => "keepalive",
            Self::Configuration => "configuration",
            Self::Disconnect => "disconnect",
        }
    }
}

pub fn join(
    endpoint: Endpoint,
    protocol: &Protocol,
    name: &str,
    until: Until,
) -> io::Result<Report> {
    observe(endpoint, protocol, name, until, |_, _, _| Ok(()))
}

/// Runs one session. The callback is synchronous, never runs on another thread
/// and may return an error to end the session. Callers must consume records
/// promptly. The transport deadline continues to run while observers work.
pub fn observe(
    endpoint: Endpoint,
    protocol: &Protocol,
    name: &str,
    until: Until,
    mut notify: impl FnMut(Event, &Report, bool) -> io::Result<()>,
) -> io::Result<Report> {
    let start = Instant::now();
    let number = protocol.number;
    let hello = login_start(number, name)?;
    let (mut reader, mut writer) = endpoint.connect(number, 2)?;
    writer.send(0, &hello)?;
    login(&mut reader, &mut writer, number, name)?;
    let mut stats = Report {
        compression: reader.compression,
        ..Report::default()
    };
    if number >= 764 {
        configure(&mut reader, &mut writer, number)?;
        stats.configurations += 1;
    }
    let controls = protocol.controls();
    let mut pending_loaded = false;
    let mut response = Vec::with_capacity(48);
    loop {
        if reader.decoder.frames > 1_000_000 || reader.decoder.body_bytes > (2u64 << 30) {
            return Err(bad("session exceeded the packet budget"));
        }
        let packet = reader.next()?;
        let id = packet.id;
        if let Some(ids) = controls {
            if id == ids.transfer {
                return Err(io::Error::new(
                    io::ErrorKind::PermissionDenied,
                    "server transfers are disabled",
                ));
            }
            if id == ids.cookie_request {
                writer.send(ids.cookie_response, &no_cookie(packet.data)?)?;
                continue;
            }
        }
        let event = if id == protocol.disconnect {
            verify_reason(packet.data, number)?;
            if !stats.joined || until != Until::Disconnect {
                return Err(bad("server disconnected before the requested checkpoint"));
            }
            stats.disconnected = true;
            Event::Disconnect
        } else if id == protocol.join {
            let entry = crate::play_entry::parse(number, packet.data)?;
            stats.entity = Some(entry.entity);
            stats.entry = Some(entry);
            stats.joins += 1;
            stats.joined = true;
            pending_loaded = protocol.player_loaded.is_some();
            if number < 764 {
                writer.send(protocol.settings, &settings(number))?;
            }
            Event::Join
        } else if id == protocol.keep_alive {
            check_echo(number, packet.data)?;
            writer.send(protocol.send_keep_alive, packet.data)?;
            if !stats.joined {
                continue;
            }
            stats.keepalives += 1;
            Event::KeepAlive
        } else if Some(id) == protocol.ping {
            writer.send(
                protocol.pong.ok_or_else(|| bad("missing pong mapping"))?,
                exact(packet.data, 4)?,
            )?;
            continue;
        } else if id == protocol.position {
            if !stats.joined {
                return Err(bad("received position before play entry"));
            }
            let (next, seq) = position(packet, number, stats.position)?;
            response.clear();
            match (protocol.teleport_confirm, seq) {
                (Some(reply), Some(index)) => {
                    put_var(&mut response, index);
                    if number >= 777 {
                        put_pose(&mut response, &next, false);
                    }
                    writer.send(reply, &response)?;
                }
                (None, None) => {
                    put_pose(&mut response, &next, number < 47);
                    response.push(0);
                    writer.send(protocol.move_position_look, &response)?;
                }
                _ => {
                    return Err(bad(
                        "position acknowledgement does not match negotiated protocol",
                    ));
                }
            }
            if let Some(loaded) = protocol.player_loaded.filter(|_| pending_loaded) {
                writer.send(loaded, &[])?;
                pending_loaded = false;
            }
            stats.position = next;
            stats.teleports += 1;
            Event::Position
        } else if Some(id) == protocol.chunk_batch_finished {
            let mut f = Fields(packet.data);
            f.length(1_000_000)?;
            f.end()?;
            let ack = protocol
                .chunk_batch_received
                .ok_or_else(|| bad("missing chunk feedback mapping"))?;
            writer.send(ack, &8.0f32.to_be_bytes())?;
            continue;
        } else if Some(id) == protocol.start_configuration {
            exact(packet.data, 0)?;
            writer.send(
                protocol
                    .acknowledge_configuration
                    .ok_or_else(|| bad("missing reconfiguration mapping"))?,
                &[],
            )?;
            configure(&mut reader, &mut writer, number)?;
            stats.configurations += 1;
            stats.joined = false;
            stats.entry = None;
            stats.entity = None;
            stats.position = Pose::default();
            pending_loaded = false;
            if stats.joins == 0 {
                continue;
            }
            Event::Configuration
        } else {
            continue;
        };
        let finished = matches!(
            (until, event),
            (Until::Join, Event::Join)
                | (Until::KeepAlive, Event::KeepAlive)
                | (Until::Disconnect, Event::Disconnect)
        );
        stats.frames_in = reader.decoder.frames;
        stats.frames_out = writer.sent;
        stats.decoded_bytes = reader.decoder.body_bytes;
        stats.elapsed = start.elapsed();
        notify(event, &stats, finished)?;
        if finished {
            return Ok(stats);
        }
    }
}

#[cfg(test)]
mod validation {
    use super::*;

    #[test]
    fn disconnect_reason_is_complete_in_the_negotiated_format() {
        let encoded = |text: &str| {
            let mut bytes = Vec::new();
            put_string(&mut bytes, text).unwrap();
            bytes
        };
        for number in [4, 47, 340, 763, 764] {
            for value in [
                r#""log out""#,
                r#"{"text":"end"}"#,
                r#"["bye", {"text":"…"}]"#,
            ] {
                let mut data = encoded(value);
                verify_reason(&data, number).unwrap();
                for n in 0..data.len() {
                    assert!(verify_reason(&data[..n], number).is_err());
                }
                data.push(0);
                assert!(verify_reason(&data, number).is_err());
            }
            for text in ["", "{", "0", "null", "[]", "false", "{}{}", "{broken}"] {
                assert!(verify_reason(&encoded(text), number).is_err());
            }
        }
        for number in [765, 766, 777, 778] {
            verify_reason(&[8, 0, 1, 65], number).unwrap();
            for data in [&[][..], &[0], &[8, 0, 2, 65], &[8, 0, 1, 65, 66]] {
                assert!(verify_reason(data, number).is_err());
            }
        }
    }

    #[test]
    fn textual_profile_id_requires_either_complete_format() {
        fn profile(uuid: &str) -> Vec<u8> {
            let mut bytes = Vec::new();
            put_string(&mut bytes, uuid).unwrap();
            put_string(&mut bytes, "Dawn").unwrap();
            bytes
        }
        for version in [4, 47, 340, 578] {
            for text in [
                "ab02cd34ef5678901234567890abcdef",
                "AB02cd34-EF56-7890-1234-567890ABCDEF",
            ] {
                assert!(verify_identity(&profile(text), version, "Dawn").is_ok());
                assert!(verify_identity(&profile(text), version, "Noon").is_err());
            }
            for text in [
                "--ab02cd34ef5678901234567890abcdef",
                "-ab02cd34-ef56-7890-1234567890abcdef",
                "ab02cd34ef5678901234567890abcde-",
                "ab02cd34-ef56-7890-12345-67890abcdef",
                "ab02cd34-ef56-7890-1234-567890abcdeg",
                "",
            ] {
                assert_eq!(
                    verify_identity(&profile(text), version, "Dawn")
                        .unwrap_err()
                        .kind(),
                    io::ErrorKind::InvalidData
                );
            }
        }
    }

    #[test]
    fn position_checks_all_coordinate_and_delta_fields_before_replying() {
        let mut frame = [0u8; 61];
        for n in [768, 775, 777, 778] {
            let read = |data: &[u8]| position(Packet { id: 0, data }, n, Pose::default());
            for i in 0..6 {
                let field = 1 + i * 8;
                for invalid in [f64::NAN, f64::INFINITY, f64::NEG_INFINITY] {
                    frame[field..field + 8].copy_from_slice(&invalid.to_be_bytes());
                    assert!(read(&frame).is_err());
                }
                frame[field..field + 8].copy_from_slice(&0.25f64.to_be_bytes());
                assert!(read(&frame).is_ok());
            }
        }
    }
}
