//! Three unframed status layouts, explicit offline login and first replies.
use super::{Action, Release, tcp::Link};
use serde_json::{Value, json};
use std::io::{self, Write};

fn text(s: &str) -> Vec<u8> {
    let mut v = (s.encode_utf16().count() as u16).to_be_bytes().to_vec();
    v.extend(s.encode_utf16().flat_map(u16::to_be_bytes));
    v
}

fn status(link: &mut Link, release: Release) -> io::Result<Value> {
    let n = release.number;
    let mut req = vec![0xfe];
    if n >= 47 {
        req.push(1);
    }
    if n >= 73 {
        let addr = link.addr;
        let mut payload = vec![n as u8];
        payload.extend(text(&addr.ip().to_string()));
        payload.extend(i32::from(addr.port()).to_be_bytes());
        req.push(0xfa);
        req.extend(text("MC|PingHost"));
        req.extend((payload.len() as u16).to_be_bytes());
        req.extend(payload);
    }
    link.expect(&req)?;
    let message = if n < 47 {
        "Local§1§8".to_owned()
    } else {
        format!("§1\0{n}\0{}\0Local\0{}\0{}", release.label, 1, 8)
    };
    link.write_all(&[0xff])?;
    link.write_all(&text(&message))?;
    Ok(
        json!({"kind":"legacy-status","ok":true,"players":1,"capacity":8,
        "requested_protocol":n,"protocol":(n>=47).then_some(n),
        "version":(n>=47).then_some(release.label)}),
    )
}

fn early(link: &mut Link, n: i32, stop: bool) -> io::Result<Value> {
    let seeded = n <= 23;
    let suffix = if seeded {
        String::new()
    } else {
        format!(";{}", link.addr)
    };
    link.expect(&[2])?;
    link.expect(&text(&format!("LabVisitor{suffix}")))?;
    if stop {
        link.write_all(&[2, 0, 1, 0, b'+'])?;
        return Ok(json!({"ok":false,"kind":"Unsupported",
            "error":"legacy peer did not explicitly offer offline login"}));
    }
    link.write_all(&[2, 0, 1, 0, b'-'])?;
    link.expect(&[1])?;
    link.expect(&n.to_be_bytes())?;
    link.expect(&text("LabVisitor"))?;
    let mut reply = vec![1];
    reply.extend((-17i32).to_be_bytes());
    reply.extend(text(""));
    if seeded {
        link.expect(if n == 22 { &[0; 16] } else { &[0; 18] })?;
        reply.extend(42i64.to_be_bytes());
        if n == 23 {
            reply.extend(text("DEFAULT"));
        }
        reply.extend([0, 0, 0, 1, 0, 1, 128, 8]);
    } else {
        link.expect(&text("default"))?;
        link.expect(&[0; 11])?;
        reply.extend(text("default"));
        reply.extend([0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 8]);
    }
    let echo = [0, 0xff, 0xff, 0xff, 0xd1];
    reply.extend(echo);
    link.write_all(&reply)?;
    link.expect(&echo)?;
    Ok(json!({"kind":"legacy-login","ok":true,"protocol":n,
        "login":true,"entity":-17,"keepalives":1}))
}

fn greeting(link: &mut Link, n: i32, stop: bool) -> io::Result<Value> {
    let addr = link.addr;
    link.expect(&[2, n as u8])?;
    link.expect(&text("LabVisitor"))?;
    link.expect(&text(&addr.ip().to_string()))?;
    link.expect(&i32::from(addr.port()).to_be_bytes())?;
    let reply = if stop {
        link.write_all(&[0xff])?;
        link.write_all(&text("Local stop"))?;
        "disconnect"
    } else {
        // Opaque fixture bytes only. The dash here is never a login invitation.
        link.write_all(&[0xfd, 0, 1, 0, b'-', 0, 1, 0x41, 0, 4, 1, 2, 3, 4])?;
        "challenge"
    };
    Ok(
        json!({"kind":"legacy-greeting","ok":true,"requested_protocol":n,
        "reply":reply,"response_sent":false,"login":false,"play":false}),
    )
}

pub fn exercise(link: &mut Link, release: Release, action: Action) -> io::Result<Value> {
    if action == Action::Status {
        status(link, release)
    } else if release.number <= 29 {
        early(link, release.number, action == Action::Refusal)
    } else {
        greeting(link, release.number, action == Action::Refusal)
    }
}
