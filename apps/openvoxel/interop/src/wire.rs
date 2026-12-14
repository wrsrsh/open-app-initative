//! A reusable, bounded packet codec. Read exactly one frame without seeking.
//! The returned body borrows the connection's buffers until the next read.
use flate2::{Compress, Compression, Decompress, FlushCompress, FlushDecompress, Status};
use std::io::{self, Read};

pub const MAX_FRAME: usize = (1 << 21) - 1;
pub const MAX_BODY: usize = 8 << 20;

pub(crate) fn bad(msg: &'static str) -> io::Error {
    io::Error::new(io::ErrorKind::InvalidData, msg)
}

#[inline]
pub fn put_var(buf: &mut Vec<u8>, value: i32) {
    let mut bits = value as u32;
    while bits >= 128 {
        buf.push((bits as u8) | 0x80);
        bits >>= 7;
    }
    buf.push(bits as u8);
}

pub fn put_string(buf: &mut Vec<u8>, value: &str) -> io::Result<()> {
    let n = i32::try_from(value.len()).map_err(|_| bad("string length exceeds VarInt"))?;
    put_var(buf, n);
    buf.extend_from_slice(value.as_bytes());
    Ok(())
}

#[derive(Clone, Copy, Debug)]
pub struct Fields<'a>(pub &'a [u8]);

impl<'a> Fields<'a> {
    pub fn take(&mut self, n: usize) -> io::Result<&'a [u8]> {
        let (prefix, rest) = self
            .0
            .split_at_checked(n)
            .ok_or_else(|| bad("truncated packet field"))?;
        self.0 = rest;
        Ok(prefix)
    }
    pub fn array<const N: usize>(&mut self) -> io::Result<[u8; N]> {
        self.take(N)?
            .try_into()
            .map_err(|_| bad("wrong field size"))
    }
    pub fn byte(&mut self) -> io::Result<u8> {
        Ok(self.take(1)?[0])
    }
    pub fn flag(&mut self) -> io::Result<bool> {
        match self.byte()? {
            0 => Ok(false),
            1 => Ok(true),
            _ => Err(bad("invalid boolean")),
        }
    }
    pub fn var(&mut self) -> io::Result<i32> {
        let mut value = 0u32;
        for index in 0..5 {
            let b = self.byte()?;
            if index == 4 && b > 0x0f {
                return Err(bad("VarInt exceeds 32 bits"));
            }
            value |= u32::from(b & 0x7f) << (7 * index);
            if b < 128 {
                return Ok(value as i32);
            }
        }
        Err(bad("VarInt too long"))
    }
    pub fn length(&mut self, limit: usize) -> io::Result<usize> {
        let n = self.var()?;
        if n < 0 || (n as usize) > limit {
            return Err(bad("invalid length"));
        }
        Ok(n as usize)
    }
    pub fn string(&mut self, max_units: usize) -> io::Result<&'a str> {
        let n = self.length(max_units.saturating_mul(3))?;
        let s = std::str::from_utf8(self.take(n)?).map_err(|_| bad("invalid UTF-8"))?;
        if n > max_units && s.encode_utf16().count() > max_units {
            return Err(bad("string exceeds UTF-16 field limit"));
        }
        Ok(s)
    }
    pub fn end(self) -> io::Result<()> {
        if self.0.is_empty() {
            Ok(())
        } else {
            Err(bad("unexpected trailing bytes"))
        }
    }
}

#[derive(Debug, Clone, Copy)]
pub struct Packet<'a> {
    pub id: i32,
    pub data: &'a [u8],
}

fn prefix(input: &mut impl Read) -> io::Result<usize> {
    let mut value = 0usize;
    let mut b = [0u8];
    for shift in [0, 7, 14] {
        input.read_exact(&mut b)?;
        value |= usize::from(b[0] & 0x7f) << shift;
        if b[0] < 128 {
            return (value != 0)
                .then_some(value)
                .ok_or_else(|| bad("empty frame"));
        }
    }
    Err(bad("frame length exceeds three bytes"))
}

/// Reuse allocations across a connection. Plain sessions never initialize zlib.
#[derive(Default)]
pub struct Decoder {
    wire: Vec<u8>,
    expanded: Vec<u8>,
    inflater: Option<Decompress>,
    pub frames: u64,
    pub body_bytes: u64,
}
impl Decoder {
    pub fn read(
        &mut self,
        input: &mut impl Read,
        compression: Option<usize>,
    ) -> io::Result<Packet<'_>> {
        let n = prefix(input)?;
        if self.wire.len() < n {
            self.wire.resize(n, 0);
        }
        let frame = &mut self.wire[..n];
        input.read_exact(frame)?;
        let bytes = if let Some(threshold) = compression {
            let mut src = Fields(frame);
            let expected = src.length(MAX_BODY)?;
            if expected == 0 {
                // Some peers leave small control messages uncompressed even at threshold zero.
                src.0
            } else {
                if expected < threshold {
                    return Err(bad("compressed packet below threshold"));
                }
                // One spare byte distinguishes an exact fit from an overflowing stream.
                if self.expanded.len() <= expected {
                    self.expanded.resize(expected + 1, 0);
                }
                let z = self.inflater.get_or_insert_with(|| Decompress::new(true));
                z.reset(true);
                let status = z
                    .decompress(
                        src.0,
                        &mut self.expanded[..=expected],
                        FlushDecompress::Finish,
                    )
                    .map_err(|_| bad("invalid zlib stream"))?;
                if status != Status::StreamEnd
                    || z.total_in() != src.0.len() as u64
                    || z.total_out() != expected as u64
                {
                    return Err(bad("zlib size or terminator mismatch"));
                }
                &self.expanded[..expected]
            }
        } else {
            frame as &[u8]
        };
        let mut fields = Fields(bytes);
        let id = fields.var()?;
        if id < 0 {
            return Err(bad("negative packet ID"));
        }
        self.frames += 1;
        self.body_bytes += bytes.len() as u64;
        Ok(Packet { id, data: fields.0 })
    }
}

#[derive(Default)]
pub struct Encoder {
    plain: Vec<u8>,
    deflater: Option<Compress>,
    out: Vec<u8>,
}
impl Encoder {
    pub fn encode(
        &mut self,
        id: i32,
        payload: &[u8],
        compression: Option<usize>,
    ) -> io::Result<&[u8]> {
        if id < 0 || payload.len() >= MAX_BODY {
            return Err(bad("invalid outbound frame"));
        }
        self.plain.clear();
        put_var(&mut self.plain, id);
        let n = self.plain.len() + payload.len();
        if n > MAX_BODY {
            return Err(bad("outbound body too large"));
        }
        // Leave room for the length so an encoded frame never needs to move.
        self.out.clear();
        self.out.extend_from_slice(&[0, 0, 0]);
        if compression.is_some_and(|threshold| n >= threshold) {
            self.plain.extend_from_slice(payload);
            put_var(&mut self.out, n as i32);
            self.out.reserve(n + (n / 8) + 128);
            let compressor = self
                .deflater
                .get_or_insert_with(|| Compress::new(Compression::fast(), true));
            compressor.reset();
            let status = compressor
                .compress_vec(&self.plain, &mut self.out, FlushCompress::Finish)
                .map_err(|_| bad("zlib encoding failed"))?;
            if status != Status::StreamEnd || compressor.total_in() != n as u64 {
                return Err(bad("incomplete zlib encoding"));
            }
        } else {
            if compression.is_some() {
                self.out.push(0);
            }
            self.out.extend_from_slice(&self.plain);
            self.out.extend_from_slice(payload);
        }
        let len = self.out.len() - 3;
        if len > MAX_FRAME {
            return Err(bad("outbound frame exceeds 21 bits"));
        }
        let start = if len < 128 {
            2
        } else if len < 16384 {
            1
        } else {
            0
        };
        let mut bits = len;
        for slot in &mut self.out[start..3] {
            *slot = (bits as u8 & 0x7f) | if bits >= 128 { 128 } else { 0 };
            bits >>= 7;
        }
        Ok(&self.out[start..])
    }
}
