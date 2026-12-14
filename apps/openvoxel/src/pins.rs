//! Player-named places point to a standing cell, including its elevation.
//! Edits can close a path without erasing the pin or moving it to a rooftop.

use crate::{math::*, terrain::*};

pub const MAX_PINS: usize = 8;
pub const MAX_NAME: usize = 24;

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Pin {
    pub cell: Cell,
    pub name: String,
}

#[derive(Debug, Default, PartialEq, Eq)]
pub struct Pins {
    entries: Vec<Pin>,
    tracked: Option<usize>,
}

fn valid(name: &str) -> bool {
    !name.is_empty()
        && name.trim() == name
        && name.len() <= MAX_NAME * 4
        && name.chars().count() <= MAX_NAME
        && !name.chars().any(|ch| {
            ch.is_control() || matches!(ch,'\u{202a}'..='\u{202e}'|'\u{2066}'..='\u{2069}')
        })
}

impl Pins {
    pub fn entries(&self) -> &[Pin] {
        &self.entries
    }
    pub fn tracked(&self) -> Option<usize> {
        self.tracked
    }

    pub fn add(&mut self, cell: Cell, name: &str) -> bool {
        if self.entries.len() >= MAX_PINS
            || !inside(cell)
            || cell.1 == 0
            || !valid(name)
            || self.entries.iter().any(|p| p.cell == cell)
        {
            return false;
        }
        self.tracked = Some(self.entries.len());
        self.entries.push(Pin {
            cell,
            name: name.to_string(),
        });
        true
    }

    pub fn rename(&mut self, index: usize, name: &str) -> bool {
        if !valid(name) {
            return false;
        }
        let Some(pin) = self.entries.get_mut(index) else {
            return false;
        };
        pin.name = name.to_string();
        true
    }

    pub fn track(&mut self, index: Option<usize>) -> bool {
        if index.is_some_and(|n| n >= self.entries.len()) {
            return false;
        }
        self.tracked = index;
        true
    }

    pub fn remove(&mut self, index: usize) -> bool {
        if index >= self.entries.len() {
            return false;
        }
        self.entries.remove(index);
        self.tracked = match self.tracked {
            Some(current) if current == index => None,
            Some(current) if current > index => Some(current - 1),
            other => other,
        };
        true
    }

    pub(crate) fn encode(&self, bytes: &mut Vec<u8>) {
        bytes.extend([
            self.entries.len() as u8,
            self.tracked.map_or(0, |n| n as u8 + 1),
        ]);
        for pin in &self.entries {
            let Cell(x, y, z) = pin.cell;
            bytes.extend([x as u8, y as u8, z as u8, pin.name.len() as u8]);
            bytes.extend(pin.name.as_bytes());
        }
    }

    pub(crate) fn decode(bytes: &mut &[u8]) -> Option<Self> {
        let (header, remaining) = bytes.split_at_checked(2)?;
        let n = header[0] as usize;
        if !(1..=MAX_PINS).contains(&n) {
            return None;
        }
        let mut incoming = remaining;
        let mut pins = Self::default();
        for _ in 0..n {
            let (fields, next) = incoming.split_at_checked(4)?;
            let cell = Cell(fields[0] as i32, fields[1] as i32, fields[2] as i32);
            let (data, next) = next.split_at_checked(fields[3] as usize)?;
            if !pins.add(cell, std::str::from_utf8(data).ok()?) {
                return None;
            }
            incoming = next;
        }
        if !pins.track((header[1] as usize).checked_sub(1)) {
            return None;
        }
        *bytes = incoming;
        Some(pins)
    }
}
