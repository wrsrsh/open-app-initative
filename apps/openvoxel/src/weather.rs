//! The same valley and day always have the same weather. The schedule does
//! not need timers, random generator state or extra data in a save file.

use crate::{
    game::{Event, Game},
    material::*,
    math::*,
    player::{blocked, cast},
    terrain::*,
};

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Weather {
    pub precipitation: f32,
    pub clouds: f32,
    pub snowline: f32,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Watch {
    pub day: u32,
    pub hour: f32,
    pub sky: Weather,
}

fn front(seed: u32, day: u32) -> (f32, f32) {
    // The first afternoon stays clear for the initial walk to the lake.
    let bits = hash(seed ^ 0x005c_711d, day as i32, 91);
    let t = (bits & 1023) as f32 / 1024.;
    let center = if day == 1 {
        19.1 + t * 0.45
    } else {
        7.3 + t * 12.2
    };
    let width = 0.95 + ((bits >> 10) & 255) as f32 / 384.;
    (center, width)
}

impl Weather {
    pub fn at(seed: u32, day: u32, hour: f32) -> Self {
        let (center, width) = front(seed, day);
        let elapsed = (hour - center).abs();
        // An incoming front casts shadows before the first drops arrive.
        // Every third day the snowline descends all the way to the lake.
        let snowline = match day % 3 {
            1 => 24.,
            2 => 9.,
            _ => 30.,
        };
        Self {
            precipitation: smooth((width - elapsed) / 0.34),
            clouds: smooth((width + 0.78 - elapsed) / 1.10),
            snowline,
        }
    }
}

#[derive(Debug, PartialEq, Eq, Clone, Copy)]
#[repr(u8)]
pub enum Shelter {
    Outdoors,
    Covered,
    Lantern,
}

impl Game {
    pub fn weather(&self) -> Weather {
        Weather::at(self.world.seed, self.day, self.hour)
    }

    /// A roof of any kind keeps out rain. To sleep until a chosen hour,
    /// find dry footing under a sturdy span and a lantern in sight.
    pub fn shelter(&self) -> Shelter {
        let w = &self.world;
        let eye = self.player.eye();
        let Cell(x, y, z) = eye.cell();
        if w.top(x, z) <= y {
            return Shelter::Outdoors;
        }
        if w.get(self.player.feet.cell()) == WATER
            || !blocked(w, self.player.feet - Vec3(0., 0.025, 0.))
        {
            return Shelter::Covered;
        }
        let roof = |dx, dz| {
            (y + 1..=(y + 6).min(HEIGHT - 1)).any(|h| {
                let b = w.get(Cell(x + dx, h, z + dz));
                solid(b) && !matches!(b, NEEDLES | MAPLE)
            })
        };
        if !roof(0, 0) || !((roof(1, 0) && roof(-1, 0)) || (roof(0, 1) && roof(0, -1))) {
            return Shelter::Covered;
        }
        let lit = w.lights.iter().any(|&lamp| {
            let direction = lamp.center() - eye;
            direction.length_sq() <= 36.
                && cast(w, eye, direction, 1.).is_some_and(|hit| hit.cell == lamp)
        });
        if lit {
            Shelter::Lantern
        } else {
            Shelter::Covered
        }
    }

    /// The four fixed watches repeat daily. The final choice is the next
    /// peak of precipitation, which moves to a different hour each day.
    pub fn forecast(&self) -> [Watch; 5] {
        let seed = self.world.seed;
        let watches = [6.5, 12., 17.5, 22., front(seed, self.day).0];
        std::array::from_fn(|i| {
            let mut hour = watches[i];
            let mut day = self.day;
            if hour <= self.hour {
                day = day.saturating_add(1);
                if i == 4 {
                    hour = front(seed, day).0;
                }
            }
            Watch {
                day,
                hour,
                sky: Weather::at(seed, day, hour),
            }
        })
    }

    pub fn wait_until(&mut self, index: usize) -> bool {
        let Some(target) = self.forecast().get(index).copied() else {
            return false;
        };
        if !self.creative && self.shelter() != Shelter::Lantern {
            return false;
        }
        self.hour = target.hour;
        self.day = target.day;
        self.cancel();
        self.revision = self.revision.wrapping_add(1);
        self.event = Event::Wake;
        true
    }
}
