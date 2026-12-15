//! A reusable, bounded packet codec. Read exactly one frame without seeking.
//! The returned body borrows the connection's buffers until the next read.
use flate2::{Compress, Compression, FlushCompress, Status};
use miniz_oxide::inflate::{
    TINFLStatus,
    core::{
        DecompressorOxide, decompress,
        inflate_flags::{
            TINFL_FLAG_COMPUTE_ADLER32, TINFL_FLAG_PARSE_ZLIB_HEADER,
            TINFL_FLAG_USING_NON_WRAPPING_OUTPUT_BUF,
        },
    },
};
use std::io::{self, BufRead, BufReader, Read};

pub const MAX_FRAME: usize = (1 << 21) - 1;
pub const MAX_BODY: usize = 8 << 20;

#[cold]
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

fn copy_frame<'a>(input: &mut impl Read, n: usize, wire: &'a mut Vec<u8>) -> io::Result<&'a [u8]> {
    if wire.len() < n {
        wire.resize(n, 0);
    }
    input.read_exact(&mut wire[..n])?;
    Ok(&wire[..n])
}

// Keep the decoder's tables off the stack of uncompressed sessions.
#[cold]
#[inline(never)]
fn new_inflater() -> Box<DecompressorOxide> {
    Box::new(DecompressorOxide::new())
}

// Each frame is an independent zlib stream. Start at offset zero with
// non-wrapping output, so a match can only use bytes from this frame.
// No extra streaming dictionary needs to be allocated or cleared.
#[inline(never)]
fn inflate_frame(
    inflater: &mut Option<Box<DecompressorOxide>>,
    expanded: &mut Vec<u8>,
    src: &[u8],
    expected: usize,
) -> io::Result<()> {
    // One spare byte distinguishes an exact fit from an overflowing stream.
    if expanded.len() <= expected {
        expanded.resize(expected + 1, 0);
    }
    let z = inflater.get_or_insert_with(new_inflater);
    z.init();
    let flags = TINFL_FLAG_PARSE_ZLIB_HEADER
        | TINFL_FLAG_COMPUTE_ADLER32
        | TINFL_FLAG_USING_NON_WRAPPING_OUTPUT_BUF;
    let (status, consumed, produced) = decompress(z, src, &mut expanded[..=expected], 0, flags);
    // Preserve the distinction between damaged data and an incomplete stream.
    if (status as i32) < 0 && status != TINFLStatus::FailedCannotMakeProgress {
        return Err(bad("invalid zlib stream"));
    }
    if status != TINFLStatus::Done || consumed != src.len() || produced != expected {
        return Err(bad("zlib size or terminator mismatch"));
    }
    Ok(())
}

/// Reuse allocations across a connection. Plain sessions never initialize zlib.
#[derive(Default)]
pub struct Decoder {
    wire: Vec<u8>,
    expanded: Vec<u8>,
    inflater: Option<Box<DecompressorOxide>>,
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
        self.decode(compression, |wire| copy_frame(input, n, wire))
    }

    /// Consume the previous view after it expires. For a complete short frame,
    /// defer its one-byte length along with the body and advance just once.
    pub(crate) fn read_buffered<'a>(
        &'a mut self,
        input: &'a mut BufReader<impl Read>,
        compression: Option<usize>,
        pending: &mut usize,
    ) -> io::Result<Packet<'a>> {
        input.consume(std::mem::take(pending));
        if let Some(&n @ 1..=127) = input.buffer().first()
            && input.buffer().len() > usize::from(n)
        {
            *pending = 1 + usize::from(n);
            return self.decode(compression, |_| Ok(&input.buffer()[1..*pending]));
        }
        let n = prefix(input)?;
        self.decode(compression, |wire| {
            if input.buffer().len() >= n {
                *pending = n;
                Ok(&input.buffer()[..n])
            } else {
                copy_frame(input, n, wire)
            }
        })
    }

    // Borrowed and copied frames must pass exactly the same wire checks.
    fn decode<'a>(
        &'a mut self,
        compression: Option<usize>,
        source: impl FnOnce(&'a mut Vec<u8>) -> io::Result<&'a [u8]>,
    ) -> io::Result<Packet<'a>> {
        let frame = source(&mut self.wire)?;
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
                inflate_frame(&mut self.inflater, &mut self.expanded, src.0, expected)?;
                &self.expanded[..expected]
            }
        } else {
            frame
        };
        let mut fields = Fields(bytes);
        let id = if let Some((&id @ 0..=127, rest)) = fields.0.split_first() {
            fields.0 = rest;
            i32::from(id)
        } else {
            fields.var()?
        };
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
// The Rust zlib backend constructs a large temporary. Isolate that stack
// space (including page probes) to the first compressed packet on a stream.
#[cold]
#[inline(never)]
fn init_deflater(slot: &mut Option<Compress>) -> &mut Compress {
    slot.insert(Compress::new(Compression::fast(), true))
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
        let id_bytes = if id < 128 {
            1
        } else {
            (32 - id.leading_zeros()).div_ceil(7) as usize
        };
        let n = id_bytes + payload.len();
        if n > MAX_BODY {
            return Err(bad("outbound body too large"));
        }
        self.out.clear();
        // Plain lengths are known before encoding. Write directly to the final
        // buffer, including the zero marker below the compression threshold.
        if compression.is_none_or(|threshold| n < threshold) {
            let len = n + usize::from(compression.is_some());
            if len > MAX_FRAME {
                return Err(bad("outbound frame exceeds 21 bits"));
            }
            self.out.reserve(len + 3);
            put_var(&mut self.out, len as i32);
            if compression.is_some() {
                self.out.push(0);
            }
            put_var(&mut self.out, id);
            self.out.extend_from_slice(payload);
            return Ok(&self.out);
        }

        // A compressed frame's length is unknown until the deflater finishes.
        self.out.extend_from_slice(&[0, 0, 0]);
        self.plain.clear();
        self.plain.reserve(n);
        put_var(&mut self.plain, id);
        self.plain.extend_from_slice(payload);
        put_var(&mut self.out, n as i32);
        self.out.reserve(n + (n / 8) + 128);
        let compressor = match &mut self.deflater {
            Some(z) => {
                z.reset();
                z
            }
            empty => init_deflater(empty),
        };
        let status = compressor
            .compress_vec(&self.plain, &mut self.out, FlushCompress::Finish)
            .map_err(|_| bad("zlib encoding failed"))?;
        if status != Status::StreamEnd || compressor.total_in() != n as u64 {
            return Err(bad("incomplete zlib encoding"));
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

#[cfg(test)]
mod buffered_tests {
    use super::*;

    #[test]
    fn contiguous_control_frames_borrow_the_reader_without_scratch() {
        let mut tx = Encoder::default();
        let mut burst = Vec::new();
        let threshold = |i| (i >= 2048).then_some(256);
        for i in 0_i32..4096 {
            burst.extend_from_slice(tx.encode(0, &i.to_be_bytes(), threshold(i)).unwrap());
        }
        assert_eq!(tx.plain.capacity(), 0);
        assert!(tx.deflater.is_none());
        let mut reader = BufReader::with_capacity(32768, burst.as_slice());
        let mut decoder = Decoder::default();
        let mut pending = 0;
        for i in 0_i32..4096 {
            let packet = decoder
                .read_buffered(&mut reader, threshold(i), &mut pending)
                .unwrap();
            assert_eq!(packet.id, 0);
            assert_eq!(packet.data, i.to_be_bytes());
            let ptr = packet.data.as_ptr();
            assert!(reader.buffer().as_ptr_range().contains(&ptr));
        }
        assert_eq!(decoder.wire.capacity(), 0);
        assert_eq!(decoder.expanded.capacity(), 0);
        assert!(decoder.inflater.is_none());
        let end = decoder
            .read_buffered(&mut reader, Some(256), &mut pending)
            .unwrap_err();
        assert_eq!(end.kind(), io::ErrorKind::UnexpectedEof);
        assert_eq!((decoder.frames, decoder.body_bytes), (4096, 4096 * 5));
    }

    #[test]
    fn fragmented_frames_and_failed_inflation_preserve_the_next_boundary() {
        let mut tx = Encoder::default();
        let small = tx.encode(1, &[9, 4], None).unwrap().to_vec();
        let large = tx.encode(128, &[7; 35000], None).unwrap().to_vec();
        let compressed = tx.encode(2, &[24; 1024], Some(256)).unwrap().to_vec();
        let mut damaged = compressed.clone();
        *damaged.last_mut().unwrap() ^= 1;
        let mut stream = [small, large, damaged, compressed.clone(), compressed].concat();
        stream.pop();
        for capacity in [1, 7, 32768, stream.len()] {
            let mut reader = BufReader::with_capacity(capacity, stream.as_slice());
            let mut decoder = Decoder::default();
            let mut pending = 0;
            for expected in [1, 128] {
                let p = decoder
                    .read_buffered(&mut reader, None, &mut pending)
                    .unwrap();
                assert_eq!(p.id, expected);
                if p.id == 128 {
                    assert_eq!(p.data, [7; 35000]);
                }
            }
            let error = decoder
                .read_buffered(&mut reader, Some(256), &mut pending)
                .unwrap_err();
            assert_eq!(error.kind(), io::ErrorKind::InvalidData);
            let packet = decoder
                .read_buffered(&mut reader, Some(256), &mut pending)
                .unwrap();
            assert_eq!(packet.id, 2);
            assert_eq!(packet.data, [24; 1024]);
            let end = decoder
                .read_buffered(&mut reader, Some(256), &mut pending)
                .unwrap_err();
            assert_eq!(end.kind(), io::ErrorKind::UnexpectedEof);
            assert_eq!((decoder.frames, decoder.body_bytes), (3, 3 + 35002 + 1025));
        }
    }

    // Leave a prior packet outstanding so the next length can already be in
    // the reader. Compare the logical cursor even when one view is borrowed.
    fn check_prefetched(frame: &[u8], compression: Option<usize>, capacity: usize) {
        let stream = [&[1, 42][..], frame].concat();
        let mut direct = BufReader::with_capacity(capacity, stream.as_slice());
        let mut buffered = BufReader::with_capacity(capacity, stream.as_slice());
        let (mut a, mut b) = (Decoder::default(), Decoder::default());
        let mut pending = 0;
        let error = |e: io::Error| (e.kind(), e.to_string());
        for threshold in [None, compression] {
            let expected = a
                .read(&mut direct, threshold)
                .map(|p| (p.id, p.data))
                .map_err(error);
            let actual = b
                .read_buffered(&mut buffered, threshold, &mut pending)
                .map(|p| (p.id, p.data))
                .map_err(error);
            assert_eq!(actual, expected, "capacity {capacity}, frame {frame:?}");
            assert_eq!((b.frames, b.body_bytes), (a.frames, a.body_bytes));
            assert!(pending <= buffered.buffer().len());
            assert_eq!(&buffered.buffer()[pending..], direct.buffer());
            assert_eq!(buffered.get_ref(), direct.get_ref());
        }
    }

    #[test]
    fn prefetched_short_frames_match_exact_reads_at_every_length_and_id() {
        for length in 1..=127_u8 {
            let mut frame = vec![0x55; usize::from(length) + 1];
            frame[0] = length;
            for id in 0..=127 {
                frame[1] = id;
                check_prefetched(&frame, None, 256);
            }
            // Prefix only, one byte short of the payload, or all bytes present.
            for capacity in [3, frame.len() + 1, frame.len() + 2] {
                check_prefetched(&frame, None, capacity);
                frame[1] = 0;
                check_prefetched(&frame, Some(256), capacity);
                frame[1] = 127;
            }
        }
    }

    #[test]
    fn prefetched_prefixes_and_bad_ids_match_exact_reads() {
        for frame in [
            &[0, 1, 7][..], // zero length with a valid tail
            &[0x80, 0],     // zero in two bytes
            &[0x81, 0, 7],  // non-minimal length
            &[0x81, 0x80, 0, 7],
            &[0x80, 0x80, 0x80, 1, 7], // fourth prefix byte is out of bounds
            &[1, 0x80, 1, 7],          // incomplete ID, then another packet
            &[2, 0x80, 1],
            &[3, 0, 0x80, 1],             // zero compression marker
            &[5, 255, 255, 255, 255, 15], // negative ID
            &[5, 128, 128, 128, 128, 16], // 32-bit overflow
        ] {
            for n in 0..=frame.len() {
                for capacity in 1..=frame.len() + 2 {
                    for threshold in [None, Some(256)] {
                        check_prefetched(&frame[..n], threshold, capacity);
                    }
                }
            }
        }
    }
}
