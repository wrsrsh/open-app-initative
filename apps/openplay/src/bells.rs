//! A channel is the paint slot shared by bells and bridges. The link
//! belongs to the course, but only an individual flight rings the bells.
pub(crate) mod art;

use crate::yard::*;

impl Pad {
    pub fn channel(self) -> u8 {
        1u8.checked_shl(self.ink as u32).unwrap_or(0)
    }

    /// A closed bridge has no surface, shadow or collectible.
    pub fn available(self, active: u8) -> bool {
        self.kind != Kind::Bridge || active & self.channel() != 0
    }
}

impl Course {
    pub fn channels(&self, kind: Kind) -> u8 {
        self.pads
            .iter()
            .filter(|p| p.kind == kind)
            .fold(0, |mask, p| mask | p.channel())
    }
}

pub struct Bells {
    pub switches: u8,
    pub bridges: u8,
    active: u8,
    last: Option<u8>,
    when: [f32; COLORS as usize],
}

impl Bells {
    pub fn new(course: &Course) -> Self {
        Self {
            switches: course.channels(Kind::Bell),
            bridges: course.channels(Kind::Bridge),
            active: 0,
            last: None,
            when: [f32::NEG_INFINITY; COLORS as usize],
        }
    }
    pub fn active(&self) -> u8 {
        self.active
    }
    pub fn last(&self) -> Option<u8> {
        self.last
    }
    pub fn age(&self, p: Pad, time: f32) -> f32 {
        time - self.when[p.ink as usize]
    }

    // The lab can rehearse a later leg with the course's bells already rung.
    // It cannot materialize an orphan bridge or emit a fresh chime.
    pub(crate) fn practice(&mut self, channels: u8) {
        self.active = channels & self.switches;
    }

    pub(crate) fn ring(&mut self, p: Pad, seconds: f32) -> bool {
        if p.kind != Kind::Bell || self.switches & !self.active & p.channel() == 0 {
            return false;
        }
        self.active |= p.channel();
        self.last = Some(p.ink);
        self.when[p.ink as usize] = seconds;
        true
    }
}
