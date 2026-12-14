//! One-shot synthetic peer. See docs/local-demo.md for the release commands.
#![forbid(unsafe_code)]

use serde_json::{Value, json};
use std::{
    io::{self, ErrorKind, Read, Write},
    net::{Ipv4Addr, TcpListener, TcpStream},
    thread,
    time::{Duration, Instant},
};
use voxel_link::{
    session::{Event, Pose, Report, Until, observe},
    transport::Endpoint,
    versions::{Protocol, by_version},
    wire::{Decoder, Encoder, Fields, put_string, put_var},
};

const RELEASES: [&str; 3] = ["1.8.8", "1.20.4", "26.4"];
const SESSION: Duration = Duration::from_secs(4);
const LISTEN: Duration = Duration::from_secs(30);
const PROFILE: &str = "LabVisitor";
const THRESHOLD: u8 = 16;

fn invalid(reason: &'static str) -> io::Error {
    io::Error::new(ErrorKind::InvalidData, reason)
}

fn remaining(end: Instant) -> io::Result<Duration> {
    end.checked_duration_since(Instant::now())
        .filter(|t| !t.is_zero())
        .ok_or_else(|| io::Error::new(ErrorKind::TimedOut, "local demo deadline expired"))
}

// Socket timeouts apply to individual OS calls. Recompute the remaining time
// on every partial read/write so one slow client cannot keep the peer alive.
struct Timed {
    socket: TcpStream,
    deadline: Instant,
}

impl Read for Timed {
    fn read(&mut self, bytes: &mut [u8]) -> io::Result<usize> {
        self.socket
            .set_read_timeout(Some(remaining(self.deadline)?))?;
        self.socket.read(bytes)
    }
}

impl Write for Timed {
    fn write(&mut self, bytes: &[u8]) -> io::Result<usize> {
        self.socket
            .set_write_timeout(Some(remaining(self.deadline)?))?;
        self.socket.write(bytes)
    }
    fn flush(&mut self) -> io::Result<()> {
        self.socket.flush()
    }
}

fn accept(listener: TcpListener, budget: Duration) -> io::Result<Timed> {
    listener.set_nonblocking(true)?;
    let end = Instant::now() + budget;
    loop {
        remaining(end)?;
        match listener.accept() {
            Ok((socket, addr)) => {
                if addr.ip() != Ipv4Addr::LOCALHOST {
                    return Err(invalid("unexpected source address"));
                }
                socket.set_nonblocking(false)?;
                socket.set_nodelay(true)?;
                return Ok(Timed {
                    socket,
                    deadline: Instant::now() + SESSION,
                });
            }
            Err(e) if e.kind() == ErrorKind::WouldBlock => thread::sleep(Duration::from_millis(2)),
            Err(e) => return Err(e),
        }
    }
}

// Project just the deterministic fields. The live CLI additionally emits
// elapsed time, schema metadata, per-entry details and a sequence number.
fn checkpoint(event: Event, r: &Report, finished: bool) -> Value {
    json!({
        "event": event.label(), "final": finished, "entity": r.entity,
        "joined": r.joined, "disconnected": r.disconnected,
        "joins": r.joins, "configurations": r.configurations, "keepalives": r.keepalives,
        "teleports": r.teleports, "position": r.position.xyz, "rotation": r.position.angles,
        "frames_in": r.frames_in, "frames_out": r.frames_out,
        "decoded_bytes": r.decoded_bytes, "compression": r.compression
    })
}

struct Peer {
    io: Timed,
    rx: Decoder,
    tx: Encoder,
    protocol: &'static Protocol,
    expected: Report,
    trace: Vec<Value>,
}

impl Peer {
    fn send(&mut self, id: i32, body: &[u8]) -> io::Result<()> {
        // All packet IDs sent by the three scripts are single-byte VarInts.
        if !(0..128).contains(&id) {
            return Err(invalid("unexpected fixture packet ID"));
        }
        let r = &mut self.expected;
        self.io
            .write_all(self.tx.encode(id, body, r.compression)?)?;
        r.frames_in += 1;
        r.decoded_bytes += 1 + body.len() as u64;
        Ok(())
    }

    fn receive(&mut self, id: i32) -> io::Result<&[u8]> {
        let packet = self.rx.read(&mut self.io, self.expected.compression)?;
        if packet.id != id {
            return Err(invalid("unexpected reply packet ID"));
        }
        self.expected.frames_out += 1;
        Ok(packet.data)
    }

    fn expect(&mut self, id: i32, body: &[u8]) -> io::Result<()> {
        if self.receive(id)? != body {
            return Err(invalid("reply payload differs from the synthetic request"));
        }
        Ok(())
    }

    fn record(&mut self, event: Event) {
        self.trace.push(checkpoint(
            event,
            &self.expected,
            event == Event::Disconnect,
        ));
    }

    fn login(&mut self, port: u16) -> io::Result<()> {
        let n = self.protocol.number;
        let mut hello = Vec::new();
        put_var(&mut hello, n);
        put_string(&mut hello, "127.0.0.1")?;
        hello.extend(port.to_be_bytes());
        hello.push(2);
        self.expect(0, &hello)?;
        let mut request = Fields(self.receive(0)?);
        if request.string(16)? != PROFILE {
            return Err(invalid("use the default local profile"));
        }
        let mut success = Vec::new();
        if n == 47 {
            put_string(&mut success, "00000000-0000-4000-8000-000000000001")?;
        } else {
            success.extend(request.take(16)?);
        }
        request.end()?;
        put_string(&mut success, PROFILE)?;
        if n == 47 {
            return self.send(2, &success);
        }
        success.push(0); // no properties
        self.send(3, &[THRESHOLD])?;
        if n == 778 {
            success.extend([0x33; 16]); // synthetic session ID
            success.push(2); // compression applies after the acknowledgement
        } else {
            self.expected.compression = Some(usize::from(THRESHOLD));
        }
        self.send(2, &success)?;
        self.expect(3, &[])?;
        self.expected.compression = Some(usize::from(THRESHOLD));
        self.configure()
    }

    fn configure(&mut self) -> io::Result<()> {
        let modern = self.protocol.number == 778;
        let mut settings = b"\x05en_us\x04\x00\x01\x00\x01\x00\x00".to_vec();
        if modern {
            settings.push(2);
        }
        self.expect(0, &settings)?;
        let finish = if modern { 3 } else { 2 };
        self.send(finish, &[])?;
        self.expect(finish, &[])?;
        self.expected.configurations += 1;
        Ok(())
    }

    fn entry(&mut self, entity: i32) -> io::Result<()> {
        let n = self.protocol.number;
        let mut body = entity.to_be_bytes().to_vec();
        if n == 47 {
            body.extend([1, 0, 1, 1]); // mode, dimension, difficulty, capacity
            put_string(&mut body, "default")?;
            body.push(0);
        } else {
            body.extend([0, 1]); // hardcore off, one synthetic world key
            put_string(&mut body, "demo:one")?;
            body.extend([1, 4, 4, 0, 1, 0]); // capacity, distances, three flags
            if n == 765 {
                put_string(&mut body, "demo:type")?;
            } else {
                body.push(0);
            }
            put_string(&mut body, "demo:one")?;
            if n == 765 {
                body.extend(0_i64.to_be_bytes());
                body.extend([1, 255, 0, 1, 0, 0]); // modes, debug, flat, death, cooldown
            } else {
                // Current mode, absent previous mode, flat, no death, cooldown,
                // sea level and the online and secure-chat flags.
                body.extend([1, 0, 1, 0, 0, 63, 0, 0]);
            }
        }
        self.send(self.protocol.join, &body)?;
        if n == 47 {
            self.expect(self.protocol.settings, b"\x05en_US\x04\x00\x01\x00")?;
        }
        self.expected.joined = true;
        self.expected.entity = Some(entity);
        self.expected.joins += 1;
        self.record(Event::Join);
        Ok(())
    }

    fn reconfigure(&mut self) -> io::Result<()> {
        let start = self
            .protocol
            .start_configuration
            .ok_or_else(|| invalid("no reconfiguration request"))?;
        let ack = self
            .protocol
            .acknowledge_configuration
            .ok_or_else(|| invalid("no reconfiguration reply"))?;
        self.send(start, &[])?;
        self.expect(ack, &[])?;
        self.configure()?;
        self.expected.entity = None;
        self.expected.joined = false;
        self.expected.position = Pose::default();
        self.record(Event::Configuration);
        Ok(())
    }

    fn position(&mut self, step: usize) -> io::Result<()> {
        // The second pose is relative on all axes. After reconfiguration the
        // same relative packet must be interpreted from zero again.
        let (xyz, angles, flags) = if step == 0 {
            ([8.5_f64, 70., -12.25], [27_f32, -8.], 0_u8)
        } else {
            ([1., 0.5, -2.], [-1., 2.], 31)
        };
        let final_pose = if step == 1 {
            Pose {
                xyz: [9.5, 70.5, -14.25],
                angles: [26., -6.],
            }
        } else {
            Pose { xyz, angles }
        };
        let mut sequence = Vec::new();
        put_var(&mut sequence, [127, 128, 16384][step]);
        let n = self.protocol.number;
        let mut body = Vec::new();
        if n == 778 {
            body.extend(&sequence);
        }
        body.extend(xyz.into_iter().flat_map(f64::to_be_bytes));
        if n == 778 {
            body.extend([0; 24]);
        } // three velocity doubles
        body.extend(angles.into_iter().flat_map(f32::to_be_bytes));
        if n == 778 {
            body.extend(u32::from(flags).to_be_bytes());
        } else {
            body.push(flags);
        }
        if n == 765 {
            body.extend(&sequence);
        }
        self.send(self.protocol.position, &body)?;

        let mut receipt = Vec::new();
        if n != 47 {
            receipt.extend(sequence);
        }
        if n != 765 {
            receipt.extend(final_pose.xyz.into_iter().flat_map(f64::to_be_bytes));
            receipt.extend(final_pose.angles.into_iter().flat_map(f32::to_be_bytes));
        }
        if n == 47 {
            receipt.push(0);
        }
        let reply = self
            .protocol
            .teleport_confirm
            .unwrap_or(self.protocol.move_position_look);
        self.expect(reply, &receipt)?;
        if step != 1
            && let Some(id) = self.protocol.player_loaded
        {
            self.expect(id, &[])?;
        }
        self.expected.position = final_pose;
        self.expected.teleports += 1;
        self.record(Event::Position);
        Ok(())
    }

    fn keep_alive(&mut self, step: usize) -> io::Result<()> {
        let mut data = Vec::new();
        if self.protocol.number == 47 {
            put_var(&mut data, [-31, 16384][step]);
        } else {
            // Ensure the peer can distinguish a full-width integer from a
            // round-trip through a floating-point number.
            data.extend([i64::MIN + 1, i64::MAX, -97][step].to_be_bytes());
        }
        self.send(self.protocol.keep_alive, &data)?;
        self.expect(self.protocol.send_keep_alive, &data)?;
        self.expected.keepalives += 1;
        self.record(Event::KeepAlive);
        Ok(())
    }

    fn exchange(mut self, port: u16) -> io::Result<Vec<Value>> {
        self.login(port)?;
        self.entry(71)?;
        for step in 0..2 {
            self.position(step)?;
            self.keep_alive(step)?;
        }
        if self.protocol.number != 47 {
            self.reconfigure()?;
            self.entry(72)?;
            self.position(2)?;
            self.keep_alive(2)?;
        }
        let mut reason = Vec::new();
        if self.protocol.number == 47 {
            put_string(&mut reason, r#"{"text":"Done"}"#)?;
        } else {
            reason.extend(b"\x08\x00\x04Done");
        }
        self.send(self.protocol.disconnect, &reason)?;
        self.expected.disconnected = true;
        self.record(Event::Disconnect);
        // Confirm there are no extra replies and that the client shut down.
        if self.io.read(&mut [0])? != 0 {
            return Err(invalid("unexpected data after disconnect"));
        }
        Ok(self.trace)
    }
}

fn script(label: &str) -> io::Result<&'static Protocol> {
    if !RELEASES.contains(&label) {
        return Err(io::Error::new(
            ErrorKind::InvalidInput,
            "choose 1.8.8, 1.20.4 or 26.4",
        ));
    }
    by_version(label).ok_or_else(|| invalid("missing local demo protocol"))
}

fn serve(
    listener: TcpListener,
    protocol: &'static Protocol,
    wait: Duration,
) -> io::Result<Vec<Value>> {
    let port = listener.local_addr()?.port();
    let io = accept(listener, wait)?;
    Peer {
        io,
        protocol,
        rx: Decoder::default(),
        tx: Encoder::default(),
        expected: Report::default(),
        trace: Vec::new(),
    }
    .exchange(port)
}

fn summary(label: &str, protocol: &Protocol, trace: &[Value]) -> io::Result<Value> {
    let last = trace
        .last()
        .ok_or_else(|| invalid("missing peer observations"))?;
    let response = match protocol.number {
        47 => "position_look",
        765 => "teleport_id",
        778 => "teleport_id_and_pose",
        _ => return Err(invalid("unexpected demo protocol")),
    };
    Ok(json!({
        "release": label, "protocol": protocol.number, "position_reply": response,
        "verified_position_replies": last["teleports"],
        "verified_keepalive_replies": last["keepalives"],
        "verified_configuration_replies": last["configurations"],
        "peer_frames_received": last["frames_out"], "peer_frames_sent": last["frames_in"]
    }))
}

fn combined(label: &str) -> io::Result<Value> {
    let protocol = script(label)?;
    let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, 0))?;
    let endpoint = Endpoint::local(listener.local_addr()?, SESSION)?;
    let mut client = Vec::new();
    let wire = thread::scope(|scope| -> io::Result<Vec<Value>> {
        let worker = scope.spawn(move || serve(listener, protocol, SESSION));
        let session = observe(
            endpoint,
            protocol,
            PROFILE,
            Until::Disconnect,
            |event, r, finished| {
                if client.len() >= 10 {
                    return Err(invalid("too many demo events"));
                }
                client.push(checkpoint(event, r, finished));
                Ok(())
            },
        );
        let peer = worker
            .join()
            .map_err(|_| io::Error::other("local peer stopped"))??;
        session?;
        Ok(peer)
    })?;
    if client != wire {
        return Err(invalid("client events and peer observations differ"));
    }
    let mut row = summary(label, protocol, &wire)?;
    row["events"] = json!(client.iter().map(|item| &item["event"]).collect::<Vec<_>>());
    row["final_position"] =
        client.last().ok_or_else(|| invalid("no client event"))?["position"].clone();
    Ok(row)
}

// Shared entry point for the example and the real CLI integration test.
pub fn run(args: &[String], ready: impl FnOnce(&Value) -> io::Result<()>) -> io::Result<Value> {
    match args {
        [] => {
            let runs = RELEASES
                .into_iter()
                .map(combined)
                .collect::<io::Result<Vec<_>>>()?;
            Ok(json!({
                "kind": "local-demo", "schema_version": 1, "synthetic": true,
                "ok": true, "client_events_checked": true, "sessions": runs
            }))
        }
        [option, label] if option == "--listen" => {
            let protocol = script(label)?;
            let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, 0))?;
            let address = listener.local_addr()?;
            let command =
                format!("voxel-link join {address} --protocol {label} --until disconnect --stream");
            ready(&json!({
                "kind": "local-peer-ready", "schema_version": 1, "synthetic": true,
                "address": address.to_string(), "release": label, "protocol": protocol.number,
                "accept_seconds": LISTEN.as_secs(), "command": command
            }))?;
            let wire = serve(listener, protocol, LISTEN)?;
            Ok(json!({
                "kind": "local-peer", "schema_version": 1, "synthetic": true, "ok": true,
                "client_events_checked": false, "session": summary(label, protocol, &wire)?
            }))
        }
        _ => Err(io::Error::new(
            ErrorKind::InvalidInput,
            "usage: local_peer [--listen RELEASE]",
        )),
    }
}

#[cfg(not(test))]
fn main() -> std::process::ExitCode {
    use std::process::ExitCode;
    let emit = |value: &Value| -> io::Result<()> {
        let mut out = io::stdout().lock();
        writeln!(out, "{value}")?;
        out.flush()
    };
    let args = std::env::args().skip(1).collect::<Vec<_>>();
    match run(&args, emit).and_then(|v| emit(&v)) {
        Ok(()) => ExitCode::SUCCESS,
        Err(err) => {
            let _ = emit(&json!({
                "kind": "local-demo", "schema_version": 1, "synthetic": true,
                "ok": false, "error": err.to_string()
            }));
            ExitCode::FAILURE
        }
    }
}
