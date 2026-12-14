//! Repair Club. The starter islands, route and scenery stay fixed. A
//! suggested part is one possible solution. Only a flight can certify a fix.
use crate::{flight::Run, yard::*};

pub const JOBS: usize = 8;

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
        let tide = |x, z, h, turn| Part::new(p(Tide, x, z, h, 6, 6, 6).turn(turn).ribbon(), &[]);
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
            4 => (
                "Bell Pier",
                vec![
                    p(Start, 0, 15, 0, 7, 7, 0),
                    p(Flag, 0, -1, 6, 7, 7, 2),
                    p(Gate, 0, -9, 6, 8, 6, 5),
                    p(Mill, 10, -2, 0, 8, 8, 1),
                    p(Koi, -9, 7, 3, 6, 3, 4).turn(1),
                ],
                vec![tide(0, 7, 0, 2)],
            ),
            5 => (
                "Seaglass Bend",
                vec![
                    p(Start, -4, 24, 0, 7, 7, 2),
                    p(Flag, 0, 8, 0, 7, 7, 4),
                    p(Gate, 4, -8, 6, 8, 7, 0),
                    p(Balloon, 12, 5, 6, 5, 5, 1),
                    p(Koi, -10, 2, 1, 6, 4, 6).turn(1),
                    p(Mill, 10, 18, -3, 7, 7, 4),
                ],
                vec![
                    Part::new(p(Shuttle, -2, 16, 0, 7, 6, 3).ribbon(), &[]),
                    tide(2, 0, 0, 0),
                ],
            ),
            6 => (
                "Twin Locks",
                vec![
                    p(Start, 0, 24, 0, 7, 7, 4),
                    p(Flag, -2, 8, 6, 8, 7, 2),
                    p(Gate, 0, -8, 12, 8, 7, 5),
                    p(Mill, -13, 4, 2, 8, 7, 2),
                    p(Mill, 10, 4, 6, 8, 7, 0),
                    p(Balloon, 9, 17, 7, 5, 5, 1),
                ],
                vec![tide(0, 16, 0, 1), tide(-2, 0, 6, 3)],
            ),
            7 => (
                "Moonlight Freight",
                vec![
                    p(Start, -5, 35, 0, 7, 7, 3),
                    p(Flag, -3, 19, 0, 7, 7, 1),
                    p(Flag, 0, 3, 6, 8, 8, 3),
                    p(Gate, 5, -19, 8, 9, 8, 2),
                    p(Balloon, -14, 14, 8, 6, 6, 1),
                    p(Balloon, 13, -1, 5, 6, 6, 5),
                    p(Koi, 7, 22, 3, 7, 4, 1).turn(3),
                    p(Koi, -8, -8, 13, 8, 4, 2).turn(1),
                    p(Mill, 16, -18, 2, 8, 8, 3),
                ],
                vec![
                    Part::new(p(Deck, -4, 27, 0, 6, 6, 5).ribbon(), &[Paper]),
                    tide(-1, 11, 0, 2),
                    Part::new(p(Hoop, 2, -5, 12, 6, 2, 2).ribbon(), &[]),
                ],
            ),
            _ => return None,
        };
        Some(Self {
            index,
            original: Course::new(name, index as u8 % THEMES, pads),
            kit,
        })
    }

    /// Return a mask of unused kit slots. When a job supplies two lifts,
    /// associate the first install with its nearer berth. That keeps a
    /// useful hint for the other gap even if the second lift goes in first.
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
            let slot = self
                .kit
                .iter()
                .enumerate()
                .filter(|(i, part)| mask & (1 << i) != 0 && part.fits(p.kind))
                .min_by_key(|(_, part)| {
                    let q = part.suggested;
                    let dx = i64::from(p.x) - i64::from(q.x);
                    let dz = i64::from(p.z) - i64::from(q.z);
                    let dy = i64::from(p.h) - i64::from(q.h);
                    4 * (dx * dx + dz * dz) + dy * dy
                })
                .map(|(i, _)| i);
            let Some(slot) = slot else {
                return Err(if self.kit.iter().any(|part| part.fits(p.kind)) {
                    Error::Budget
                } else {
                    Error::WrongPart
                });
            };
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
