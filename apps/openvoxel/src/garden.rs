//! Raised beds use ordinary blocks, including hand-built copies. Buds
//! remember how they were watered. There is no real-world clock to catch up.
use crate::{game::Game, material::*, math::*, terrain::*, weather::Weather};

pub const MAX_PLANTS: usize = 12;
const UP: Cell = Cell(0, 1, 0);
const RIM: [Cell; 4] = [Cell(0, 0, -1), Cell(1, 0, 0), Cell(0, 0, 1), Cell(-1, 0, 0)];
const CORNERS: [Cell; 4] = [
    Cell(-1, 0, -1),
    Cell(1, 0, -1),
    Cell(1, 0, 1),
    Cell(-1, 0, 1),
];

pub(crate) fn pieces() -> Vec<(Cell, Block)> {
    let mut cells = vec![(Cell::default(), SHALE), (RIM[1] + UP, LANTERN)];
    cells.extend(RIM.map(|c| (c, PLANK)));
    cells.extend(CORNERS.map(|c| (c, TILES)));
    cells
}

impl World {
    /// The suggested plan puts the lamp to the gardener's right. This
    /// bearing is also used by the blooms, even for a hand-built bed.
    pub fn bed_turn(&self, center: Cell) -> Option<u8> {
        if !inside(center) {
            return None;
        }
        RIM.iter()
            .position(|&d| self.get(center + d + UP) == LANTERN)
            .map(|i| (i as u8 + 3) % 4)
    }

    pub fn bed(&self, center: Cell) -> bool {
        inside(center)
            && center.1 + 2 < HEIGHT
            && self.get(center) == SHALE
            && self.bed_turn(center).is_some()
            && RIM.iter().all(|&d| self.get(center + d) == PLANK)
            && CORNERS.iter().all(|&d| self.get(center + d) == TILES)
    }

    pub fn beds(&self) -> Vec<Cell> {
        let mut cells: Vec<_> = self
            .lights
            .iter()
            .flat_map(|&light| RIM.map(|d| light + d + UP * (-1)))
            .filter(|&c| self.bed(c))
            .collect();
        cells.sort_unstable_by_key(|&c| index(c));
        cells.dedup();
        cells
    }

    pub fn clear_stem(&self, center: Cell) -> bool {
        self.get(center + UP) == AIR && self.get(center + UP * 2) == AIR
    }

    pub fn open_sky(&self, center: Cell) -> bool {
        self.clear_stem(center) && self.top(center.0, center.2) == center.1
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u8)]
pub enum Flower {
    Poppy,
    Bell,
    Lily,
}
pub const FLOWERS: [Flower; 3] = [Flower::Poppy, Flower::Bell, Flower::Lily];
const ALL: u8 = (1 << FLOWERS.len()) - 1;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u8)]
pub enum Stage {
    Sprout,
    RainBud,
    SnowBud,
    RainBloom,
    SnowBloom,
}
impl Stage {
    pub fn ready(self) -> bool {
        matches!(self, Self::RainBloom | Self::SnowBloom)
    }
    pub fn snow(self) -> bool {
        matches!(self, Self::SnowBud | Self::SnowBloom)
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Plant {
    pub center: Cell,
    pub kind: Flower,
    pub stage: Stage,
}

impl Plant {
    fn water(&mut self, world: &World, sky: Weather) {
        if self.stage == Stage::Sprout && sky.precipitation >= 0.5 && world.open_sky(self.center) {
            self.stage = if (self.center.1 + 1) as f32 >= sky.snowline {
                Stage::SnowBud
            } else {
                Stage::RainBud
            };
        }
    }
    fn dawn(&mut self) {
        self.stage = match self.stage {
            Stage::RainBud => Stage::RainBloom,
            Stage::SnowBud => Stage::SnowBloom,
            stage => stage,
        };
    }
    pub fn yield_of(self, bees: bool) -> (Block, u16) {
        let (material, amount) = match self.kind {
            Flower::Poppy => (AMBER, if self.stage.snow() { 1 } else { 2 }),
            Flower::Bell => (GLASS, if self.stage.snow() { 4 } else { 2 }),
            Flower::Lily => (FIR, 3),
        };
        (material, amount + u16::from(bees))
    }
}

#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Garden {
    planted: Vec<Plant>,
    picked: u8,
}
impl Garden {
    pub fn entries(&self) -> &[Plant] {
        &self.planted
    }
    pub fn collected(&self) -> u8 {
        self.picked
    }
    pub fn bees(&self) -> bool {
        self.picked == ALL
    }
    pub fn record(&self) -> bool {
        !self.planted.is_empty() || self.picked != 0
    }
    pub fn at(&self, cell: Cell) -> Option<Plant> {
        self.planted.iter().copied().find(|p| p.center == cell)
    }
    pub(crate) fn update(&mut self, world: &World, sky: Weather) {
        // Breaking the frame uproots its plant. A temporary roof merely
        // keeps out the next shower, even if the roof is glass.
        self.planted.retain(|p| world.bed(p.center));
        for plant in &mut self.planted {
            plant.water(world, sky);
        }
    }
    pub(crate) fn encode(&self, bytes: &mut Vec<u8>) {
        bytes.extend([self.picked, self.planted.len() as u8]);
        for plant in &self.planted {
            let Cell(x, y, z) = plant.center;
            bytes.extend([
                x as u8,
                y as u8,
                z as u8,
                plant.kind as u8,
                plant.stage as u8,
            ]);
        }
    }
    pub(crate) fn decode(bytes: &mut &[u8]) -> Option<Self> {
        let (head, mut rest) = bytes.split_at_checked(2)?;
        let [picked, n] = [head[0], head[1]];
        if picked > ALL || n as usize > MAX_PLANTS || (picked == 0 && n == 0) {
            return None;
        }
        let mut planted: Vec<Plant> = Vec::with_capacity(n as usize);
        for _ in 0..n {
            let (data, after) = rest.split_at_checked(5)?;
            let center = Cell(data[0] as i32, data[1] as i32, data[2] as i32);
            let kind = *FLOWERS.get(data[3] as usize)?;
            let stage = *[
                Stage::Sprout,
                Stage::RainBud,
                Stage::SnowBud,
                Stage::RainBloom,
                Stage::SnowBloom,
            ]
            .get(data[4] as usize)?;
            if !inside(center)
                || planted
                    .last()
                    .is_some_and(|p| index(p.center) >= index(center))
            {
                return None;
            }
            planted.push(Plant {
                center,
                kind,
                stage,
            });
            rest = after;
        }
        *bytes = rest;
        Some(Self { planted, picked })
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u32)]
pub enum Care {
    Done,
    Missing,
    TooFar,
    Blocked,
    Full,
    Taken,
    Immature,
    NoRoom,
}

impl Game {
    /// Every path through game time crosses the same forecast events exactly
    /// once. Both a six-hour rest and a long sleep can pass an entire shower.
    pub(crate) fn set_clock(&mut self, day: u32, hour: f32) {
        let old = (self.day, self.hour);
        let end = (day, hour);
        self.day = day;
        self.hour = hour;
        if self.garden.planted.is_empty() {
            return;
        }
        for d in old.0..=day {
            let crosses = |t| old < (d, t) && (d, t) <= end;
            if crosses(6.5) {
                for plant in &mut self.garden.planted {
                    plant.dawn();
                }
            }
            let peak = crate::weather::front(self.world.seed, d).0;
            if crosses(peak) {
                let sky = Weather::at(self.world.seed, d, peak);
                for plant in &mut self.garden.planted {
                    plant.water(&self.world, sky);
                }
            }
        }
    }
    pub fn close_to_bed(&self, center: Cell) -> bool {
        self.creative || (self.player.eye() - (center + UP).center()).length_sq() <= 10. * 10.
    }
    pub fn tend(&mut self, center: Cell, seed: Option<Flower>) -> Care {
        if !self.world.bed(center) {
            return Care::Missing;
        }
        if !self.close_to_bed(center) {
            return Care::TooFar;
        }
        if !self.world.clear_stem(center) {
            return Care::Blocked;
        }
        let entry = self
            .garden
            .planted
            .binary_search_by_key(&index(center), |p| index(p.center));
        if let Some(kind) = seed {
            let Err(i) = entry else {
                return Care::Taken;
            };
            if self.garden.planted.len() >= MAX_PLANTS {
                return Care::Full;
            }
            let mut plant = Plant {
                center,
                kind,
                stage: Stage::Sprout,
            };
            plant.water(&self.world, self.weather());
            self.garden.planted.insert(i, plant);
        } else {
            let Ok(i) = entry else {
                return Care::Missing;
            };
            let plant = self.garden.planted[i];
            if !plant.stage.ready() {
                return Care::Immature;
            }
            let (material, count) = plant.yield_of(self.garden.bees());
            if !self.creative {
                let stock = &mut self.inventory[material as usize];
                if *stock > MAX_COUNT - count {
                    return Care::NoRoom;
                }
                *stock += count;
            }
            self.garden.planted.remove(i);
            self.garden.picked |= 1 << (plant.kind as u8);
        }
        self.revision = self.revision.wrapping_add(1);
        self.cancel();
        Care::Done
    }
}
