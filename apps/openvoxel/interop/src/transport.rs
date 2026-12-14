//! TCP transport with a single wall-clock deadline, including partial reads.
//! This build is limited to private test servers running on this machine.
use crate::wire::{Decoder, Encoder, Fields, Packet, bad, put_string, put_var};
use serde_json::Value;
use std::io::{self, BufReader, Read, Write};
use std::net::{SocketAddr, TcpStream};
use std::time::{Duration, Instant};

pub const DEFAULT_TIMEOUT: Duration = Duration::from_secs(12);

#[derive(Clone, Copy)]
pub struct Endpoint {
    pub address: SocketAddr,
    pub timeout: Duration,
}
impl Endpoint {
    pub fn local(address: SocketAddr, timeout: Duration) -> io::Result<Self> {
        if !address.ip().is_loopback() || address.port() == 0 {
            return Err(bad("choose a loopback address with a nonzero port"));
        }
        if timeout.is_zero() || timeout > Duration::from_secs(300) {
            return Err(bad(
                "the session deadline must be within 1 to 300000 milliseconds",
            ));
        }
        Ok(Self { address, timeout })
    }

    pub(crate) fn connect(self, protocol: i32, intent: i32) -> io::Result<(Incoming, Outgoing)> {
        // Validate again at the connection boundary, even for manually built options.
        Self::local(self.address, self.timeout)?;
        let deadline = Instant::now() + self.timeout;
        let stream = TcpStream::connect_timeout(&self.address, self.timeout)?;
        stream.set_nodelay(true)?;
        let mut writer = Outgoing {
            stream: Timed {
                socket: stream.try_clone()?,
                deadline,
            },
            encoder: Encoder::default(),
            compression: None,
            sent: 0,
        };
        let reader = Incoming {
            stream: BufReader::with_capacity(
                32 * 1024,
                Timed {
                    socket: stream,
                    deadline,
                },
            ),
            decoder: Decoder::default(),
            pending: 0,
            compression: None,
        };
        let mut handshake = Vec::with_capacity(48);
        put_var(&mut handshake, protocol);
        put_string(&mut handshake, &self.address.ip().to_string())?;
        handshake.extend_from_slice(&self.address.port().to_be_bytes());
        put_var(&mut handshake, intent);
        writer.send(0, &handshake)?;
        Ok((reader, writer))
    }
}

struct Timed {
    socket: TcpStream,
    deadline: Instant,
}

fn deadline_reached() -> io::Error {
    io::Error::new(io::ErrorKind::TimedOut, "session deadline reached")
}

impl Timed {
    fn remaining(&self) -> io::Result<Duration> {
        let d = self.deadline.saturating_duration_since(Instant::now());
        if d.is_zero() {
            return Err(deadline_reached());
        }
        Ok(d)
    }
}
fn normalize(r: io::Result<usize>) -> io::Result<usize> {
    r.map_err(|e| match e.kind() {
        io::ErrorKind::TimedOut | io::ErrorKind::WouldBlock => deadline_reached(),
        _ => e,
    })
}
impl Read for Timed {
    fn read(&mut self, dst: &mut [u8]) -> io::Result<usize> {
        self.socket.set_read_timeout(Some(self.remaining()?))?;
        normalize(self.socket.read(dst))
    }
}
impl Write for Timed {
    fn write(&mut self, src: &[u8]) -> io::Result<usize> {
        self.socket.set_write_timeout(Some(self.remaining()?))?;
        normalize(self.socket.write(src))
    }
    fn flush(&mut self) -> io::Result<()> {
        self.socket.flush()
    }
}

pub(crate) struct Incoming {
    stream: BufReader<Timed>,
    pending: usize,
    pub decoder: Decoder,
    pub compression: Option<usize>,
}
impl Incoming {
    pub fn next(&mut self) -> io::Result<Packet<'_>> {
        // Check the deadline for buffered packets too. Only blocking I/O
        // needs the duration remaining until that deadline.
        if Instant::now() >= self.stream.get_ref().deadline {
            return Err(deadline_reached());
        }
        self.decoder
            .read_buffered(&mut self.stream, self.compression, &mut self.pending)
    }
}

pub(crate) struct Outgoing {
    stream: Timed,
    encoder: Encoder,
    pub compression: Option<usize>,
    pub sent: u64,
}
impl Outgoing {
    pub fn send(&mut self, id: i32, bytes: &[u8]) -> io::Result<()> {
        self.stream
            .write_all(self.encoder.encode(id, bytes, self.compression)?)?;
        self.sent += 1;
        Ok(())
    }
}

#[derive(Debug)]
pub struct Status {
    pub protocol: i32,
    pub version: String,
    pub online: Option<u64>,
    pub capacity: Option<u64>,
    pub ping: Duration,
}

pub fn status(endpoint: Endpoint, requested: i32) -> io::Result<Status> {
    let (mut reader, mut writer) = endpoint.connect(requested, 1)?;
    writer.send(0, &[])?;
    let response = reader.next()?;
    if response.id != 0 {
        return Err(bad("expected a status response"));
    }
    let mut fields = Fields(response.data);
    let raw = fields.string(32767)?;
    fields.end()?;
    let doc: Value = serde_json::from_str(raw).map_err(|_| bad("malformed server status"))?;
    let protocol = doc["version"]["protocol"]
        .as_i64()
        .and_then(|id| i32::try_from(id).ok())
        .ok_or_else(|| bad("missing protocol version"))?;
    let name = doc["version"]["name"]
        .as_str()
        .ok_or_else(|| bad("missing version name"))?;
    // Keep control sequences and arbitrary descriptions out of terminal output.
    let version = name.chars().filter(|c| !c.is_control()).take(96).collect();
    let start = Instant::now();
    let nonce = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .as_nanos() as u64;
    writer.send(1, &nonce.to_be_bytes())?;
    let reply = reader.next()?;
    let ping = start.elapsed();
    if reply.id != 1 || reply.data != nonce.to_be_bytes() {
        return Err(bad("status ping response mismatch"));
    }
    Ok(Status {
        protocol,
        version,
        ping,
        online: doc["players"]["online"].as_u64(),
        capacity: doc["players"]["max"].as_u64(),
    })
}
