//! Versioned, little-endian save stream. Terrain and water are regenerated
//! from the seed. Without observations the v2 and v3 layouts stay intact.
//! A v4 save adds a sightings mask and notes before any named places.
//! Active gardens and completed harvests extend that layout only in v5.
use crate::{game::Game, material::*, math::*, player::blocked, terrain::*};
use std::collections::BTreeSet;

const MAGIC: &[u8] = b"DUSK";
const VERSION: u8 = 5;
pub const LIMIT: usize = VOLUME * 5
    + 256
    + 5 * crate::garden::MAX_PLANTS
    + crate::pins::MAX_PINS * (4 + 4 * crate::pins::MAX_NAME);

pub(crate) fn checksum(bytes: &[u8]) -> u32 {
    bytes
        .iter()
        .fold(0x811c9dc5, |h, &b| (h ^ b as u32).wrapping_mul(0x01000193))
}

struct Reader<'a>(&'a [u8]);
impl Reader<'_> {
    fn read<const N: usize>(&mut self) -> Option<[u8; N]> {
        let (a, b) = self.0.split_at_checked(N)?;
        self.0 = b;
        a.try_into().ok()
    }
    fn byte(&mut self) -> Option<u8> {
        Some(self.read::<1>()?[0])
    }
    fn u32(&mut self) -> Option<u32> {
        Some(u32::from_le_bytes(self.read()?))
    }
    fn float(&mut self) -> Option<f32> {
        let f = f32::from_le_bytes(self.read()?);
        f.is_finite().then_some(f)
    }
}

impl Game {
    pub fn save(&self) -> Vec<u8> {
        let mut bytes = MAGIC.to_vec();
        let places = !self.pins.entries().is_empty();
        let seen = self.observed();
        let growing = self.garden.record();
        bytes.push(if growing {
            VERSION
        } else if seen != 0 {
            4
        } else if places {
            3
        } else {
            2
        });
        for n in [self.world.seed, self.day, self.mined, self.built] {
            bytes.extend(n.to_le_bytes());
        }
        bytes.extend([
            self.creative as u8,
            self.player.flying as u8,
            self.selected,
            self.signals,
        ]);
        bytes.extend(self.belt);
        let Vec3(x, y, z) = self.player.feet;
        for f in [x, y, z, self.player.yaw, self.player.pitch, self.hour] {
            bytes.extend(f.to_le_bytes());
        }
        for n in self.inventory {
            bytes.extend(n.to_le_bytes());
        }
        if seen != 0 || growing {
            bytes.push(seen | ((places as u8) << 4));
            for note in self.notes.iter().flatten() {
                bytes.extend(note.day.to_le_bytes());
                bytes.extend(note.minute.to_le_bytes());
                bytes.push(note.sky);
            }
        }
        if places {
            self.pins.encode(&mut bytes);
        }
        if growing {
            self.garden.encode(&mut bytes);
        }
        for (&index, &block) in &self.world.edits {
            if block == SIGNAL {
                continue;
            }
            bytes.extend((index as u32).to_le_bytes());
            bytes.push(block);
        }
        bytes.extend(checksum(&bytes).to_le_bytes());
        bytes
    }

    /// Return a complete replacement or leave the current game untouched.
    pub fn load(data: &[u8]) -> Option<Self> {
        if data.len() > LIMIT || !data.starts_with(MAGIC) {
            return None;
        }
        let (body, tail) = data.split_at(data.len() - 4);
        if checksum(body) != u32::from_le_bytes(tail.try_into().ok()?) {
            return None;
        }
        let mut r = Reader(body.strip_prefix(MAGIC)?);
        let version = r.byte()?;
        if !(1..=VERSION).contains(&version) {
            return None;
        }
        let seed = r.u32()?;
        let day = r.u32()?;
        let mined = r.u32()?;
        let built = r.u32()?;
        let creative = r.byte()?;
        let flight = r.byte()?;
        let selected = r.byte()?;
        let signals = r.byte()?;
        if creative > 1
            || flight > creative
            || !(1..ROOT).contains(&selected)
            || signals > 7
            || day == 0
        {
            return None;
        }
        let belt = if version >= 2 {
            let slots = r.read::<7>()?;
            if !slots.contains(&selected)
                || slots
                    .iter()
                    .enumerate()
                    .any(|(i, b)| !(1..ROOT).contains(b) || slots[..i].contains(b))
            {
                return None;
            }
            Some(slots)
        } else {
            None
        };
        let feet = Vec3(r.float()?, r.float()?, r.float()?);
        let yaw = r.float()?;
        let pitch = r.float()?;
        let hour = r.float()?;
        if !(0.0..24.0).contains(&hour) || pitch.abs() > 1.54 || yaw.abs() > 7. {
            return None;
        }
        let mut inventory = [0; ITEMS];
        for count in &mut inventory {
            *count = u16::from_le_bytes(r.read()?);
            if *count > MAX_COUNT {
                return None;
            }
        }
        let mut game = Game::new(seed, creative != 0);
        game.inventory = inventory;
        if let Some(belt) = belt {
            game.belt = belt;
        } else if !game.belt.contains(&selected) {
            game.belt[6] = selected;
        }
        game.selected = selected;
        game.signals = signals;
        game.day = day;
        game.hour = hour;
        game.mined = mined;
        game.built = built;
        let mut places = version == 3;
        if version >= 4 {
            let mask = r.byte()?;
            if (version == 4 && mask & 15 == 0) || mask & !31 != 0 {
                return None;
            }
            places = mask & 16 != 0;
            for (i, item) in game.notes.iter_mut().enumerate() {
                if mask & (1 << i) == 0 {
                    continue;
                }
                let observed = r.u32()?;
                let minute = u16::from_le_bytes(r.read()?);
                let sky = r.byte()?;
                if observed == 0 || observed > day || minute >= 1440 || sky > 2 {
                    return None;
                }
                *item = Some(crate::wildlife::Note {
                    day: observed,
                    minute,
                    sky,
                });
            }
        }
        if places {
            game.pins = crate::pins::Pins::decode(&mut r.0)?;
        }
        if version >= 5 {
            game.garden = crate::garden::Garden::decode(&mut r.0)?;
        }
        let mut seen = BTreeSet::new();
        while !r.0.is_empty() {
            let index = r.u32()? as usize;
            let b = r.byte()?;
            if index >= VOLUME || b >= ROOT || !seen.insert(index) {
                return None;
            }
            let p = coords(index);
            if (ROOT..=SIGNAL).contains(&game.world.get(p)) {
                return None;
            }
            game.world.edit(p, b);
        }
        for i in 0..3 {
            if signals & (1 << i) != 0 {
                game.world.edit(game.world.sites[i], SIGNAL);
            }
        }
        game.world.flood();
        if game
            .garden
            .entries()
            .iter()
            .any(|p| !game.world.bed(p.center))
        {
            return None;
        }
        if blocked(&game.world, feet) {
            return None;
        }
        game.player.move_to(feet);
        game.player.yaw = yaw;
        game.player.pitch = pitch;
        game.player.flying = flight != 0;
        Some(game)
    }
}
