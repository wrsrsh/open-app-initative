//! Compact editable .kite files are data only. All lengths, coordinates, platform
//! roles and overlaps are checked before replacing a live document.
use crate::yard::*;

const HEADER: &[u8] = b"KITE\x01";
pub const MAX_BYTES: usize = 4096;
const PAD_BYTES: usize = 12;

pub fn checksum(bytes: &[u8]) -> u32 {
    let mut h = 0x811c9dc5u32;
    for &b in bytes {
        h = (h ^ b as u32).wrapping_mul(0x01000193);
    }
    h
}

impl Course {
    pub fn encode(&self) -> Vec<u8> {
        let mut bytes = HEADER.to_vec();
        bytes.extend([self.theme, self.pads.len() as u8, self.name.len() as u8]);
        bytes.extend(self.name.as_bytes());
        for p in &self.pads {
            for value in [p.x, p.z, p.h] {
                bytes.extend(value.to_le_bytes());
            }
            bytes.extend([p.kind as u8, p.w, p.d, p.ink, p.turn, p.ribbon as u8]);
        }
        bytes.extend(checksum(&bytes).to_le_bytes());
        bytes
    }
    pub fn decode(bytes: &[u8]) -> Result<Self, Error> {
        if bytes.len() < 12 || bytes.len() > MAX_BYTES || !bytes.starts_with(HEADER) {
            return Err(Error::Damaged);
        }
        let (body, end) = bytes.split_at(bytes.len() - 4);
        if end != checksum(body).to_le_bytes() {
            return Err(Error::Damaged);
        }
        let theme = body[5];
        let n = body[6] as usize;
        let length = body[7] as usize;
        if body.len() != 8 + length + n * PAD_BYTES || n > LIMIT {
            return Err(Error::Damaged);
        }
        let name = std::str::from_utf8(&body[8..8 + length]).map_err(|_| Error::Damaged)?;
        let mut pads = Vec::with_capacity(n);
        for slot in body[8 + length..].as_chunks::<PAD_BYTES>().0 {
            let pair = |i: usize| i16::from_le_bytes([slot[i], slot[i + 1]]);
            let kind = *Kind::ALL.get(slot[6] as usize).ok_or(Error::Invalid)?;
            if slot[11] > 1 {
                return Err(Error::Invalid);
            }
            pads.push(Pad {
                kind,
                x: pair(0),
                z: pair(2),
                h: pair(4),
                w: slot[7],
                d: slot[8],
                ink: slot[9],
                turn: slot[10],
                ribbon: slot[11] != 0,
            });
        }
        let course = Course::new(name, theme, pads);
        course.validate()?;
        Ok(course)
    }
}
