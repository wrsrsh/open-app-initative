//! Uncompressed synthetic sessions using the fixture's own framed encoding.
use super::{Action, Release, entries, tcp::Link};
use serde_json::{Value, json};
use std::io::{self, Write};

fn var(n: i32) -> Vec<u8> {
    let mut bits = n as u32;
    let mut out = Vec::with_capacity(5);
    while bits >= 128 {
        out.push(0x80 | (bits as u8 & 127));
        bits >>= 7;
    }
    out.push(bits as u8);
    out
}

fn field(data: &[u8]) -> Vec<u8> {
    let mut bytes = var(data.len() as i32);
    bytes.extend(data);
    bytes
}

fn frame(id: u8, data: &[u8]) -> Vec<u8> {
    let mut body = var(i32::from(id));
    body.extend(data);
    field(&body)
}

fn handshake(link: &mut Link, n: i32, intent: u8) -> io::Result<()> {
    let addr = link.addr;
    let mut packet = var(n);
    packet.extend(field(addr.ip().to_string().as_bytes()));
    packet.extend(addr.port().to_be_bytes());
    packet.push(intent);
    link.expect(&frame(0, &packet))
}

pub fn status(link: &mut Link, release: Release, detect: bool) -> io::Result<Value> {
    let n = release.number;
    handshake(link, if detect { -1 } else { n }, 1)?;
    link.expect(&[1, 0])?;
    let info =
        json!({"version":{"protocol":n,"name":release.label},"players":{"max":8,"online":1}});
    link.write_all(&frame(0, &field(info.to_string().as_bytes())))?;
    link.expect(&[9, 1])?;
    let nonce = link.receive::<8>()?;
    link.write_all(&frame(1, &nonce))?;
    Ok(
        json!({"ok":true,"kind":"status","protocol":n,"version":release.label,
              "mapped":true,"players":1,"capacity":8}),
    )
}

struct Session<'a> {
    link: &'a mut Link,
    number: i32,
    received: usize,
    sent: usize,
    decoded: usize,
}

impl Session<'_> {
    fn expect(&mut self, id: u8, body: &[u8]) -> io::Result<()> {
        self.link.expect(&frame(id, body))?;
        self.received += 1;
        Ok(())
    }

    fn send(&mut self, id: u8, body: &[u8]) -> io::Result<()> {
        self.link.write_all(&frame(id, body))?;
        self.sent += 1;
        self.decoded += var(i32::from(id)).len() + body.len();
        Ok(())
    }

    fn start(&mut self) -> io::Result<()> {
        // Fixed offline UUID v3 for the synthetic name LabVisitor.
        let mut request = field(b"LabVisitor");
        match self.number {
            759 => request.push(0),
            760 => request.extend([0, 1]),
            761..=763 => request.push(1),
            _ => {}
        }
        if self.number >= 760 {
            request.extend(entries::bytes("48ebe510844439628d7e026bd063d83f"));
        }
        self.expect(0, &request)
    }

    fn admit(&mut self, entry: u8, settings: u8) -> io::Result<()> {
        let n = self.number;
        let mut profile = match n {
            4 => field(b"48ebe510844439628d7e026bd063d83f"),
            5..=578 => field(b"48ebe510-8444-3962-8d7e-026bd063d83f"),
            _ => entries::bytes("48ebe510844439628d7e026bd063d83f"),
        };
        profile.extend(field(b"LabVisitor"));
        if n >= 759 {
            profile.push(0); // no properties
        }
        if matches!(n, 766 | 767) {
            profile.push(0);
        }
        if n >= 776 {
            profile.extend([0x17; 16]);
        }
        if n >= 778 {
            profile.push(0); // neither compression nor encryption
        }
        self.send(2, &profile)?;
        let preferences: &[u8] = match n {
            4 | 5 => b"\x05en_US\x04\x00\x01\x01\x00",
            47 => b"\x05en_US\x04\x00\x01\x00",
            107..=316 => b"\x05en_US\x04\x00\x01\x00\x01",
            335..=754 => b"\x05en_us\x04\x00\x01\x00\x01",
            755..=756 => b"\x05en_us\x04\x00\x01\x00\x01\x00",
            757..=767 => b"\x05en_us\x04\x00\x01\x00\x01\x00\x00",
            _ => b"\x05en_us\x04\x00\x01\x00\x01\x00\x00\x02",
        };
        if n >= 764 {
            self.expect(3, &[])?;
            self.expect(0, preferences)?;
            let finish = if n >= 766 { 3 } else { 2 };
            self.send(finish, &[])?;
            self.expect(finish, &[])?;
        }
        self.send(entry, &entries::sample(n))?;
        if n < 764 {
            self.expect(settings, preferences)?;
        }
        Ok(())
    }

    fn pose(&mut self, id: u8, reply: u8, loaded: u8) -> io::Result<()> {
        let n = self.number;
        let mut packet = Vec::new();
        let mut coords = Vec::new();
        for v in [-1.5_f64, 67., 8.25] {
            coords.extend(v.to_be_bytes());
        }
        let angles = [90_f32, -15.]
            .into_iter()
            .flat_map(f32::to_be_bytes)
            .collect::<Vec<_>>();
        let sequence = [0xac, 0x02]; // 300
        if n >= 768 {
            packet.extend(sequence);
        }
        packet.extend(&coords);
        if n >= 768 {
            packet.extend([0; 24]); // velocities
        }
        packet.extend(&angles);
        packet.push(0); // absolute pose, or on-ground field for 1.7
        if n >= 768 {
            packet.extend([0; 3]);
        } else if n >= 107 {
            packet.extend(sequence);
            if (755..=761).contains(&n) {
                packet.push(0); // no dismount
            }
        }
        self.send(id, &packet)?;
        let mut ack = Vec::new();
        if n >= 107 {
            ack.extend(sequence);
        }
        if !(107..777).contains(&n) {
            ack.extend(&coords[..8]);
            if n < 47 {
                ack.extend(68.62_f64.to_be_bytes()); // stance
            }
            ack.extend(&coords[8..]);
            ack.extend(angles);
        }
        if n < 107 {
            ack.push(0);
        }
        self.expect(reply, &ack)?;
        if loaded != 255 {
            self.expect(loaded, &[])?;
        }
        Ok(())
    }

    fn record(&self, event: &str, index: u8) -> Value {
        let n = self.number;
        let dimension = match n {
            ..=578 => Some(-1),
            766.. => Some(7),
            _ => None,
        };
        json!({"ok":true,"kind":"join","schema_version":1,"protocol":n,
            "event":event,"sequence":index,"final":index==4,"disconnected":index==4,
            "joined":true,"joins":1,"entity":-17,"game_mode":1,"hardcore":true,
            "dimension":dimension,"view_distance":(n>=477).then_some(12),
            "simulation_distance":(n>=757).then_some(9),"compression":null,
            "configurations":u8::from(n>=764),"keepalives":u8::from(index>=3),
            "teleports":u8::from(index>=2),"frames_in":self.sent,
            "frames_out":self.received,"decoded_bytes":self.decoded,
            "position":if index==1 {[0.,0.,0.]} else {[-1.5,67.,8.25]},
            "rotation":if index==1 {[0.,0.]} else {[90.,-15.]}})
    }
}

pub fn exercise(link: &mut Link, release: Release, action: Action) -> io::Result<Vec<Value>> {
    if action == Action::Status {
        return Ok(vec![status(link, release, false)?]);
    }
    let n = release.number;
    handshake(link, n, 2)?;
    let mut s = Session {
        link,
        number: n,
        received: 1,
        sent: 0,
        decoded: 0,
    };
    s.start()?;
    if action == Action::Refusal {
        // An encryption request is a hard stop even with no usable key.
        let request: &[u8] = match n {
            4 | 5 => &[0, 0, 1, 0x41, 0, 4, 1, 2, 3, 4],
            47..=765 => &[0, 1, 0x41, 4, 1, 2, 3, 4],
            766..=777 => &[0, 1, 0x41, 4, 1, 2, 3, 4, 1],
            _ => &[0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0x41, 1],
        };
        s.send(1, request)?;
        return Ok(vec![json!({"kind":"PermissionDenied","ok":false,
            "error":"server requires an authenticated or encrypted session"})]);
    }

    let [entry, pose, keep, end, answer, echo, settings, loaded] = release.play.unwrap();
    s.admit(entry, settings)?;
    let mut records = vec![s.record("join", 1)];
    s.pose(pose, answer, loaded)?;
    records.push(s.record("position", 2));
    let value = match n {
        ..=5 => (-47_i32).to_be_bytes().to_vec(),
        47..=338 => var(-47),
        _ => (i64::MIN + 47).to_be_bytes().to_vec(),
    };
    s.send(keep, &value)?;
    s.expect(echo, &value)?;
    records.push(s.record("keepalive", 3));
    let reason = if n >= 765 {
        b"\x08\x00\x03end".to_vec()
    } else {
        field(br#"{"text":"end"}"#)
    };
    s.send(end, &reason)?;
    records.push(s.record("disconnect", 4));
    Ok(records)
}
