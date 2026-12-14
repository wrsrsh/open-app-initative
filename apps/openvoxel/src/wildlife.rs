//! Wildlife lives in the generated landscape. A new roof can displace an
//! animal, and the camera must have an unobstructed view to log a sighting.

use crate::{
    game::{Event, Game},
    material::*,
    math::*,
    player::{EYE, cast},
    terrain::*,
    trail::Trail,
};

pub const SPECIES: usize = 4;
pub type Habitats = [Option<Habitat>; SPECIES];

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(usize)]
pub enum Species {
    Moth,
    Teal,
    Fox,
    Owl,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Habitat {
    pub species: Species,
    /// Center line of the lamp, water patch, clearing or perch.
    pub base: Vec3,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Note {
    pub day: u32,
    pub minute: u16,
    /// Clear, rain or snow at the animal's elevation.
    pub sky: u8,
}

#[derive(Clone, Copy, Debug)]
pub struct Frame {
    pub yaw: f32,
    pub pitch: f32,
    pub degrees: f32,
    pub aspect: f32,
}

fn open(world: &World, p: Cell) -> bool {
    (-1..=1).all(|x| {
        (-1..=1).all(|z| {
            (1..=2).all(|h| {
                let c = p + Cell(x, h, z);
                inside(c) && world.get(c) == AIR
            })
        })
    })
}

fn nearby(x: i32, z: i32, radius: i32, find: impl Fn(i32, i32) -> Option<Vec3>) -> Option<Vec3> {
    for r in 0..=radius {
        for i in -r..=r {
            for j in -r..=r {
                if i.abs().max(j.abs()) == r
                    && let Some(at) = find(x + i, z + j)
                {
                    return Some(at);
                }
            }
        }
    }
    None
}

pub fn habitats(world: &World) -> Habitats {
    // Sorting by distance and grid index also gives a stable result when
    // placing, removing and reloading lanterns in different orders.
    let lamp = world
        .lights
        .iter()
        .copied()
        .filter(|&c| open(world, c))
        .min_by_key(|&p| ((p.center() - HOME).length_sq() as i32, index(p)))
        .map(|p| p.base() + Vec3(0.5, 1., 0.5));
    let water = nearby(72, 88, 19, |x, z| {
        let p = Cell(x, SEA - 1, z);
        if world.get(p) != WATER || !open(world, p) {
            return None;
        }
        (-1..=1)
            .all(|u| (-1..=1).all(|v| world.get(p + Cell(u, 0, v)) == WATER))
            .then_some(p.base() + Vec3(0.5, 0.9, 0.5))
    });
    let glade = nearby(62, 101, 15, |x, z| {
        let p = Cell(x, world.top(x, z), z);
        let mat = world.get(p);
        // Leave the tall grass standing. Pick a bare spot between tufts.
        if p.1 > 21
            || !matches!(mat, GRASS | SAND | SNOW)
            || mat == GRASS && hash(world.seed, x + p.1 * 287, z) % 9 < 4
        {
            return None;
        }
        open(world, p).then_some(p.base() + Vec3(0.5, 1., 0.5))
    });
    let perch = nearby(52, 91, 12, |x, z| {
        let p = Cell(x, world.top(x, z), z);
        // Favor the southern lip so the arch does not hide the owl from below.
        (p.1 >= 18 && !solid(world.get(p + Cell(0, 0, 1))) && solid(world.get(p)) && open(world, p))
            .then_some(p.base() + Vec3(0.5, 1., 0.79))
    });
    use Species::*;
    [(Moth, lamp), (Teal, water), (Fox, glade), (Owl, perch)]
        .map(|(species, at)| at.map(|base| Habitat { species, base }))
}

// A day lasts 768 seconds. A twelve-second cycle meets itself at midnight.
pub fn phase(hour: f32) -> f32 {
    hour * std::f32::consts::TAU * (32. / 12.)
}

fn visible(world: &World, eye: Vec3, subject: Vec3) -> bool {
    let d = subject - eye;
    let distance = d.length_sq().sqrt();
    distance > 0.01 && cast(world, eye, d * (1. / distance), distance).is_none()
}

impl Habitat {
    pub fn center(self, hour: f32) -> Vec3 {
        let t = phase(hour);
        self.base
            + match self.species {
                Species::Moth => Vec3(
                    0.24 * (4. * t).sin(),
                    0.84 + 0.16 * (7. * t).sin(),
                    0.18 * (4. * t).cos(),
                ),
                Species::Teal => Vec3(
                    0.52 * t.sin(),
                    0.45 + 0.03 * (4. * t).sin(),
                    0.22 * (2. * t).sin(),
                ),
                Species::Fox => Vec3(0., 0.62, 0.),
                Species::Owl => Vec3(0., 0.74, 0.),
            }
    }

    /// Keep enough room for a moving animal and its wings at the edges of
    /// the photograph. Approaching from dry land or open water both work.
    pub fn lookout(self, world: &World, eye: Vec3) -> bool {
        let (height, width, reach) = match self.species {
            Species::Moth => (0.84, 0.36, 4.4),
            Species::Teal => (0.45, 0.62, 5.4),
            Species::Fox => (0.62, 0.34, 5.8),
            Species::Owl => (0.74, 0.11, 15.4),
        };
        let target = self.base + Vec3(0., height, 0.);
        let d = target - eye;
        let distance = d.length_sq();
        if !(2.7 * 2.7..=reach * reach).contains(&distance) || d.0.hypot(d.2) < 1.75 {
            return false;
        }
        [-width, width].into_iter().all(|x| {
            [-width, width]
                .into_iter()
                .all(|z| visible(world, eye, target + Vec3(x, -0.14, z)))
        })
    }

    fn in_frame(self, game: &Game, frame: Frame) -> Option<f32> {
        let eye = game.player.eye();
        let target = self.center(game.hour);
        let d = target - eye;
        if !(1.0..=256.).contains(&d.length_sq()) {
            return None;
        }
        let (s, c) = frame.yaw.sin_cos();
        let (v, u) = frame.pitch.sin_cos();
        let flat = d.0 * s - d.2 * c;
        let depth = flat * u + d.1 * v;
        let half = depth * (frame.degrees.to_radians() * 0.5).tan();
        if half <= 0. {
            return None;
        }
        let x = (d.0 * c + d.2 * s) / (half * frame.aspect);
        let y = (d.1 * u - flat * v) / half;
        let score = x * x + y * y;
        (score <= 0.58 * 0.58 && visible(&game.world, eye, target)).then_some(score)
    }
}

impl Game {
    pub fn observed(&self) -> u8 {
        self.notes
            .iter()
            .enumerate()
            .fold(0, |mask, (i, n)| mask | ((n.is_some() as u8) << i))
    }

    /// The closest subject to the center wins when two animals share a frame.
    /// A preview is read-only and logging the same animal keeps its first date.
    pub fn sighting(&mut self, animals: Habitats, frame: Frame, record: bool) -> Option<Species> {
        if !frame.yaw.is_finite()
            || !(-1.56..=1.56).contains(&frame.pitch)
            || !(20.0..=95.).contains(&frame.degrees)
            || !(0.5..=2.).contains(&frame.aspect)
        {
            return None;
        }
        let animal = animals
            .into_iter()
            .flatten()
            .filter_map(|animal| animal.in_frame(self, frame).map(|score| (animal, score)))
            .min_by(|a, b| a.1.total_cmp(&b.1))?
            .0;
        let id = animal.species as usize;
        if record && self.notes[id].is_none() {
            let weather = self.weather();
            let snow = animal.center(self.hour).1 >= weather.snowline;
            self.notes[id] = Some(Note {
                day: self.day,
                minute: (self.hour * 60.) as u16,
                sky: if weather.precipitation < 0.02 {
                    0
                } else if snow {
                    2
                } else {
                    1
                },
            });
            self.revision = self.revision.wrapping_add(1);
        }
        Some(animal.species)
    }

    /// A first sighting unlocks return visits. Find a fresh viewing spot in
    /// case someone has built over the previous one. Prefer a dry landing.
    pub fn revisit(&mut self, animal: Habitat) -> bool {
        if self.notes[animal.species as usize].is_none() {
            return false;
        }
        let Cell(x, _, z) = animal.base.cell();
        let mut best = None;
        for u in x - 16..=x + 16 {
            for v in z - 16..=z + 16 {
                let Some(cell) = Trail::surface(&self.world, u, v) else {
                    continue;
                };
                let feet = cell.base() + Vec3(0.5, 0., 0.5);
                let eye = feet + Vec3(0., EYE, 0.);
                if !animal.lookout(&self.world, eye) {
                    continue;
                }
                let d = animal.center(self.hour) - eye;
                let cost = (d.length_sq().sqrt() - 3.8).abs()
                    + d.1.abs() * 0.4
                    + if self.world.get(cell) == WATER {
                        5.
                    } else {
                        0.
                    };
                if best.is_none_or(|(old, _, _)| cost < old) {
                    best = Some((cost, feet, d));
                }
            }
        }
        let Some((_, feet, d)) = best else {
            return false;
        };
        self.player.move_to(feet);
        self.player.flying = false;
        self.player.look(
            d.0.atan2(-d.2) - self.player.yaw,
            d.1.atan2(d.0.hypot(d.2)) - self.player.pitch,
        );
        self.cancel();
        self.event = Event::Travel;
        true
    }
}
