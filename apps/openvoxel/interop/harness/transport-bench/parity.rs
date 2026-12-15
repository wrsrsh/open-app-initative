//! Offline parity driver. parity.py pairs this with each pinned wire.rs in
//! its own temporary crate. stdout carries length-delimited binary results.
#![forbid(unsafe_code)]

#[allow(dead_code)]
mod wire;
use std::io::{self, BufRead, BufReader, Read, Write};
use wire::{Decoder, Encoder, Packet, put_var};

fn blob(out: &mut impl Write, bytes: &[u8]) {
    let size = u32::try_from(bytes.len()).unwrap();
    out.write_all(&size.to_le_bytes()).unwrap();
    out.write_all(bytes).unwrap();
}

fn error(out: &mut impl Write, err: io::Error) {
    out.write_all(&[0]).unwrap();
    blob(out, format!("{:?} {err}", err.kind()).as_bytes());
}

fn packet(record: &mut Vec<u8>, value: io::Result<Packet<'_>>) -> bool {
    match value {
        Ok(p) => {
            record.push(1);
            record.extend(p.id.to_le_bytes());
            blob(record, p.data);
            true
        }
        Err(e) => {
            error(record, e);
            false
        }
    }
}

#[derive(Default)]
struct Checks {
    decoder: Decoder,
    direct: Vec<u8>,
    buffered: Vec<u8>,
    rejected: u64,
}

impl Checks {
    fn read(
        &mut self,
        out: &mut impl Write,
        bytes: &[u8],
        threshold: Option<usize>,
        buffers: &[(usize, bool)],
    ) -> bool {
        let mut rest = bytes;
        let before = (self.decoder.frames, self.decoder.body_bytes);
        self.direct.clear();
        let ok = packet(&mut self.direct, self.decoder.read(&mut rest, threshold));
        let size = self.decoder.body_bytes - before.1;
        assert_eq!(self.decoder.frames - before.0, u64::from(ok));
        assert_eq!(size != 0, ok);
        blob(out, &self.direct);
        blob(out, rest);
        out.write_all(&size.to_le_bytes()).unwrap();

        // The logical unread suffix may straddle the borrowed and unread slices.
        for &(width, prefetch) in buffers {
            let mut input = BufReader::with_capacity(width, bytes);
            if prefetch {
                input.fill_buf().unwrap();
            }
            let mut pending = 0;
            self.buffered.clear();
            let p = self
                .decoder
                .read_buffered(&mut input, threshold, &mut pending);
            assert_eq!(packet(&mut self.buffered, p), ok);
            assert!(self.buffered == self.direct, "buffered result diverged");
            let tail = &input.buffer()[pending..];
            assert!(rest.starts_with(tail) && *input.get_ref() == &rest[tail.len()..]);
        }
        let attempts = 1 + buffers.len() as u64;
        assert_eq!(self.decoder.frames, before.0 + attempts * u64::from(ok));
        assert_eq!(self.decoder.body_bytes, before.1 + attempts * size);
        if !ok {
            self.rejected += attempts;
        }
        ok
    }
}

fn field(data: &[u8]) -> Vec<u8> {
    let mut frame = Vec::new();
    put_var(&mut frame, i32::try_from(data.len()).unwrap());
    frame.extend(data);
    frame
}

fn compressed(size: usize, data: &[u8]) -> Vec<u8> {
    let mut frame = Vec::new();
    put_var(&mut frame, i32::try_from(size).unwrap());
    frame.extend(data);
    field(&frame)
}

fn incoming(out: &mut impl Write, mut src: &[u8]) {
    let mut checks = Checks::default();
    for index in 0..2496 {
        let n = u32::from_le_bytes(src[..4].try_into().unwrap()) as usize;
        let len = u32::from_le_bytes(src[4..8].try_into().unwrap()) as usize;
        let data = &src[8..8 + len];
        src = &src[8 + len..];
        let wire = compressed(n, data);
        let mut read = |bytes: &[u8], min| {
            let full = bytes.len().max(1);
            checks.read(
                out,
                bytes,
                Some(min),
                &[(3, false), (full, false), (3, true), (full, true)],
            )
        };
        assert!(read(&wire, 1));
        assert!(read(&wire, n));
        assert!(!read(&wire, n + 1));
        assert!(!read(&wire[..wire.len() - 1], 0));
        assert!(!read(&wire[..1], 0));
        for wrong in [1, n - 1, n + 1, wire::MAX_BODY + 1] {
            assert!(!read(&compressed(wrong, data), 1));
        }
        // Not every bit flip is invalid. Compare both outcomes in full.
        for pos in [0, 1, len / 2, len - 1] {
            let mut changed = data.to_vec();
            changed[pos] ^= 1 << (index % 8);
            read(&compressed(n, &changed), 1);
        }
        for end in [0, len / 2, len - 1] {
            assert!(!read(&compressed(n, &data[..end]), 1));
        }
        assert!(!read(&compressed(n, &[data, &[0]].concat()), 1));
        assert!(!read(&compressed(n, &data.repeat(2)), 1));
        assert!(!read(&compressed(n, &data[2..len - 4]), 1));
        assert!(read(&wire, 0));
    }
    assert!(src.is_empty());
    assert_eq!(checks.decoder.frames, 38_990);
    assert_eq!(checks.decoder.body_bytes, 105_656_320);
    assert_eq!(checks.rejected, 210_610);
}

fn outgoing(out: &mut impl Write) {
    let mut tx = Encoder::default();
    let mut rx = Decoder::default();
    let (mut frames, mut rejected, mut bytes) = (0, 0, 0);
    let mut send = |id, body: &[u8], threshold| match tx.encode(id, body, threshold) {
        Ok(frame) => {
            out.write_all(&[1]).unwrap();
            blob(out, frame);
            let mut input = frame;
            let p = rx.read(&mut input, threshold).unwrap();
            assert!(input.is_empty() && (p.id, p.data) == (id, body));
            frames += 1;
            bytes += frame.len();
        }
        Err(err) => {
            error(out, err);
            rejected += 1;
        }
    };
    let mut seed = 0x28db_7543_u32;
    for id in [
        -1,
        0,
        1,
        127,
        128,
        255,
        16383,
        16384,
        0x1fffff,
        0x200000,
        0xfffffff,
        0x10000000,
        i32::MAX,
    ] {
        for n in [
            0, 1, 7, 8, 9, 121, 122, 123, 124, 125, 126, 127, 128, 254, 255, 256, 16378, 16379,
            16380, 16381, 16382, 16383, 16384, 32766, 32767, 32768, 32769, 66000,
        ] {
            let body: Vec<_> = (0..n)
                .map(|_| {
                    seed ^= seed << 13;
                    seed ^= seed >> 17;
                    seed ^= seed << 5;
                    seed as u8
                })
                .collect();
            for t in [
                None,
                Some(0),
                Some(8),
                Some(256),
                Some(n + 1),
                Some(n + 2),
                Some(wire::MAX_BODY),
            ] {
                send(id, &body, t);
            }
        }
    }
    let (frame, body) = (wire::MAX_FRAME, wire::MAX_BODY);
    for n in [frame - 2, frame - 1, frame, body - 1, body] {
        let data = vec![127; n];
        for id in [0, 128] {
            for t in [None, Some(0), Some(body)] {
                send(id, &data, t);
            }
        }
    }
    assert_eq!((frames, bytes, rejected), (2364, 34_899_212, 214));
}

fn damaged(out: &mut impl Write) {
    let mut tx = Encoder::default();
    let mut checks = Checks::default();
    let mut seed = 0x5eed_u32;
    let (mut truncated, mut accepted, mut refused) = (0, 0, 0);
    for threshold in [None, Some(0), Some(256)] {
        for n in [0, 6, 126, 127, 256, 300] {
            let body: Vec<_> = (0..n).map(|i| i as u8).collect();
            let frame = tx.encode(128, &body, threshold).unwrap();
            for width in [1, 2, 9, 32768] {
                let mut read = |src: &[u8]| checks.read(out, src, threshold, &[(width, false)]);
                for end in 0..frame.len() {
                    assert!(!read(&frame[..end]));
                    truncated += 1;
                }
                for _ in 0..96 {
                    let mut changed = frame.to_vec();
                    seed = seed.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
                    changed[seed as usize % frame.len()] ^= 1 << ((seed >> 16) % 8);
                    if read(&changed) {
                        accepted += 1;
                    } else {
                        refused += 1;
                    }
                }
            }
        }
    }
    assert_eq!((truncated, accepted, refused), (10_324, 3397, 3515));
}

// Check advancing over a previous borrowed frame across buffer refills.
fn consecutive(out: &mut impl Write) {
    let mut total = 0;
    for threshold in [None, Some(256), Some(0)] {
        for (size, count) in [(8, 8192), (33, 8192), (4096, 512)] {
            let body = vec![41; size];
            let mut tx = Encoder::default();
            let frame = tx.encode(18, &body, threshold).unwrap();
            blob(out, frame);
            let bytes = frame.repeat(count);
            let mut reader = BufReader::with_capacity(32768, bytes.as_slice());
            let mut decoder = Decoder::default();
            let mut pending = 0;
            for _ in 0..count {
                let packet = decoder
                    .read_buffered(&mut reader, threshold, &mut pending)
                    .unwrap();
                assert!(packet.id == 18 && packet.data == body);
            }
            reader.consume(pending);
            assert!(reader.buffer().is_empty() && reader.get_ref().is_empty());
            assert_eq!(decoder.frames, count as u64);
            assert_eq!(decoder.body_bytes, (count * (size + 1)) as u64);
            total += count;
        }
    }
    assert_eq!(total, 50_688);
}

fn main() {
    let mut src = Vec::new();
    io::stdin().read_to_end(&mut src).unwrap();
    let mut out = io::BufWriter::new(io::stdout().lock());
    incoming(&mut out, &src);
    outgoing(&mut out);
    damaged(&mut out);
    consecutive(&mut out);
    out.flush().unwrap();
}
