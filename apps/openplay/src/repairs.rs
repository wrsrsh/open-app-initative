//! Repair Club. The starter islands, route and scenery stay fixed. A
//! suggested part is one possible solution. Only a flight can certify a fix.
use crate::{flight::Run, yard::*};

pub const JOBS: usize = 4;

#[derive(Clone, Copy)]
pub struct Part {
    pub suggested: Pad,
    pub allowed: u16,
}

impl Part {
    fn new(suggested: Pad, alternatives: &[Kind]) -> Self {
        let mut allowed = 1 << suggested.kind as u16;
        for &kind in alternatives {
            allowed |= 1 << kind as u16;
        }
        Self { suggested, allowed }
    }
    fn fits(self, kind: Kind) -> bool {
        self.allowed & (1 << kind as u16) != 0
    }
}

pub struct Job {
    pub index: usize,
    pub original: Course,
    pub kit: Vec<Part>,
}

impl Job {
    pub fn open(index: usize) -> Option<Self> {
        use Kind::*;
        let p = Pad::new;
        let bridge = |z| Part::new(p(Deck, 0, z, 0, 6, 6, 0).ribbon(), &[Paper]);
        let lift = |z| Part::new(p(Spring, 0, z, 0, 6, 6, 4).ribbon(), &[Draft]);
        let current = |z| Part::new(p(Hoop, 0, z, 6, 6, 2, 2).ribbon(), &[]);
        let (name, pads, kit) = match index {
            0 => (
                "Pier Post",
                vec![
                    p(Start, 0, 14, 0, 7, 7, 0),
                    p(Flag, 0, -4, 0, 7, 7, 2),
                    p(Gate, 0, -12, 0, 8, 6, 5),
                    p(Koi, 9, 0, 3, 6, 3, 1).turn(3),
                    p(Balloon, -9, -7, 7, 5, 5, 2),
                ],
                vec![bridge(5)],
            ),
            1 => (
                "Orchard Lift",
                vec![
                    p(Start, 0, 14, 0, 7, 7, 2),
                    p(Flag, 0, -5, 8, 7, 7, 1),
                    p(Gate, 0, -13, 8, 8, 6, 4),
                    p(Mill, 11, -6, 0, 8, 7, 1),
                    p(Koi, -10, 0, 7, 7, 4, 4).turn(1),
                ],
                vec![lift(5)],
            ),
            2 => (
                "Citrus Strait",
                vec![
                    p(Start, 0, 22, 0, 8, 8, 5),
                    p(Flag, 0, 0, 2, 8, 8, 1),
                    p(Gate, 0, -9, 2, 8, 6, 2),
                    p(Balloon, -10, 11, 0, 5, 5, 4),
                    p(Balloon, 10, 8, 8, 6, 6, 0),
                ],
                vec![current(14)],
            ),
            3 => (
                "Night Shift",
                vec![
                    p(Start, 0, 26, 0, 7, 7, 1),
                    p(Flag, 0, 8, 0, 8, 8, 3),
                    p(Gate, 0, -14, 2, 9, 8, 2),
                    p(Mill, -11, 11, -2, 8, 7, 3),
                    p(Koi, 10, 1, 5, 7, 4, 4).turn(1),
                    p(Balloon, -9, -8, 5, 6, 5, 0),
                ],
                vec![bridge(17), current(0)],
            ),
            _ => return None,
        };
        Some(Self {
            index,
            original: Course::new(name, index as u8, pads),
            kit,
        })
    }

    /// Return a mask of unused kit slots. The pieces in a two-part job can
    /// be installed in either order. Each slot accepts its own kind family.
    pub fn remaining(&self, course: &Course) -> Result<u16, Error> {
        let fixed = &self.original.pads;
        if !course.pads.starts_with(fixed) {
            return Err(Error::Fixed);
        }
        let parts = &course.pads[fixed.len()..];
        if parts.len() > self.kit.len() {
            return Err(Error::Budget);
        }
        let mut mask = (1 << self.kit.len()) - 1;
        for p in parts {
            let Some(slot) = self.kit.iter().position(|slot| slot.fits(p.kind)) else {
                return Err(Error::WrongPart);
            };
            if mask & (1 << slot) == 0 {
                return Err(Error::Budget);
            }
            mask &= !(1 << slot);
        }
        Ok(mask)
    }

    /// Keep the player's chosen brush when a fitting part is available.
    pub fn suggestion(&self, course: &Course, brush: Option<Kind>) -> Option<Pad> {
        let mask = self.remaining(course).ok()?;
        let mut first = None;
        for (i, part) in self.kit.iter().enumerate() {
            if mask & (1 << i) == 0 {
                continue;
            }
            if let Some(kind) = brush.filter(|kind| part.fits(*kind)) {
                return Some(Pad {
                    kind,
                    ..part.suggested
                });
            }
            first.get_or_insert(part.suggested);
        }
        first
    }

    pub fn used(&self, course: &Course, run: &Run) -> usize {
        (self.original.pads.len()..course.pads.len())
            .filter(|&i| run.used(i))
            .count()
    }

    pub fn certified(&self, course: &Course, run: &Run) -> bool {
        run.complete && self.remaining(course) == Ok(0) && self.used(course, run) == self.kit.len()
    }
}
