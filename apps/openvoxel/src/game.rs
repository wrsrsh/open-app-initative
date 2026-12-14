use crate::{material::*, math::*, player::*, terrain::*};

#[repr(u8)]
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Event {
    Quiet,
    Gather,
    Place,
    Craft,
    Signal,
    Complete,
    Travel,
    Rest,
    TooFar,
    Occupied,
    EmptySlot,
    Protected,
    Full,
    NeedLens,
    NeedParts,
    NeedSignal,
    Haven,
    Wake,
}

pub struct Game {
    pub world: World,
    pub player: Player,
    pub inventory: Inventory,
    pub selected: Block,
    pub belt: [Block; 7],
    pub creative: bool,
    pub signals: u8,
    pub pins: crate::pins::Pins,
    pub garden: crate::garden::Garden,
    pub notes: [Option<crate::wildlife::Note>; crate::wildlife::SPECIES],
    pub hour: f32,
    pub day: u32,
    pub mined: u32,
    pub built: u32,
    pub progress: f32,
    pub revision: u32,
    pub event: Event,
    pub changed: Cell,
    pub resource: Block,
    target: Option<Hit>,
}

impl Game {
    pub fn new(seed: u32, creative: bool) -> Self {
        Self {
            world: World::new(seed),
            player: Player::default(),
            inventory: initial_inventory(),
            selected: PLANK,
            belt: [PLANK, SHALE, FIR, TILES, GLASS, LANTERN, GRASS],
            creative,
            signals: 0,
            pins: crate::pins::Pins::default(),
            garden: crate::garden::Garden::default(),
            notes: [None; crate::wildlife::SPECIES],
            hour: 16.45,
            day: 1,
            mined: 0,
            built: 0,
            progress: 0.,
            revision: 0,
            event: Event::Quiet,
            changed: Cell::default(),
            resource: AIR,
            target: None,
        }
    }

    pub fn focus(&self) -> Option<Hit> {
        cast(
            &self.world,
            self.player.eye(),
            self.player.aim(),
            if self.creative { 12. } else { 6.5 },
        )
    }
    pub fn nearest_site(&self) -> Option<usize> {
        self.world
            .sites
            .iter()
            .position(|&p| (p.center() - self.player.eye()).length_sq() < 5.5 * 5.5)
    }
    pub fn advance_time(&mut self, hours: f32) {
        let hour = self.hour + hours;
        if hour >= 24. {
            self.set_clock(self.day.saturating_add(1), hour - 24.);
        } else {
            self.set_clock(self.day, hour);
        }
    }
    pub fn tick(&mut self, dt: f32, input: Input) {
        let dt = dt.clamp(0., 0.20);
        self.advance_time(dt / 32.);
        let steps = (dt * 90.).ceil() as i32;
        for _ in 0..steps {
            self.player.tick(&self.world, dt / steps as f32, input);
        }
        let focus = if input.mine { self.focus() } else { None };
        if self.target != focus {
            self.progress = 0.;
            self.target = focus;
            if let Some(hit) = focus
                && hit.block >= ROOT
            {
                self.event = Event::Protected;
            }
        }
        if let Some(hit) = focus
            && hit.block < ROOT
        {
            self.progress += dt
                / if self.creative {
                    0.105
                } else {
                    duration(hit.block)
                };
            if self.progress >= 1. {
                self.progress = 0.;
                self.mine(hit);
            }
        }
    }

    pub fn cancel(&mut self) {
        self.target = None;
        self.progress = 0.;
    }

    fn change(&mut self, p: Cell, block: Block) {
        self.world.edit(p, block);
        if p.1 <= SEA {
            self.world.flood();
        }
        if !self.garden.entries().is_empty() {
            self.garden.update(&self.world, self.weather());
        }
        self.changed = p;
        self.revision = self.revision.wrapping_add(1);
    }
    fn mine(&mut self, hit: Hit) {
        if !self.creative {
            let entry = &mut self.inventory[hit.block as usize];
            if *entry >= MAX_COUNT {
                self.event = Event::Full;
                return;
            }
            *entry += 1;
        }
        self.change(hit.cell, AIR);
        self.resource = hit.block;
        self.mined = self.mined.saturating_add(1);
        self.event = Event::Gather;
    }
    /// Changing to an already equipped material swaps the two slots.
    pub fn equip(&mut self, material: Block) {
        if !(1..ROOT).contains(&material) {
            return;
        }
        let index = self
            .belt
            .iter()
            .position(|&m| m == self.selected)
            .unwrap_or(0);
        if let Some(other) = self.belt.iter().position(|&m| m == material) {
            self.belt.swap(index, other);
        } else {
            self.belt[index] = material;
        }
        self.selected = material;
    }

    pub fn place(&mut self) {
        self.cancel();
        let Some(hit) = self.focus() else {
            self.event = Event::TooFar;
            return;
        };
        let cell = hit.cell + hit.face;
        if !inside(cell) || self.player.intersects(cell) || solid(self.world.get(cell)) {
            self.event = Event::Occupied;
            return;
        }
        let stock = &mut self.inventory[self.selected as usize];
        if !self.creative {
            if *stock == 0 {
                self.event = Event::EmptySlot;
                return;
            }
            *stock -= 1;
        }
        self.change(cell, self.selected);
        self.resource = self.selected;
        self.built = self.built.saturating_add(1);
        self.event = Event::Place;
    }
    pub fn craft(&mut self, index: usize) {
        if !self.creative && craft(&mut self.inventory, index) {
            self.event = Event::Craft;
            self.resource = RECIPES[index].output.0;
            self.revision = self.revision.wrapping_add(1);
        } else {
            self.event = Event::NeedParts;
        }
    }
    pub fn relight(&mut self) {
        let Some(i) = self.nearest_site() else {
            self.event = Event::TooFar;
            return;
        };
        if self.signals & (1 << i) != 0 {
            self.event = Event::Protected;
            return;
        }
        if !self.creative {
            if self.inventory[LENS as usize] == 0 {
                self.event = Event::NeedLens;
                return;
            }
            self.inventory[LENS as usize] -= 1;
        }
        self.signals |= 1 << i;
        self.world.edit(self.world.sites[i], SIGNAL);
        self.changed = self.world.sites[i];
        self.event = if self.signals == 7 {
            Event::Complete
        } else {
            Event::Signal
        };
        self.revision = self.revision.wrapping_add(1);
    }

    /// A visit always finds a clear surface above a landmark, even after
    /// the player has built over its last landing.
    pub fn visit(&mut self, site: usize) {
        let landing = if site == 0 {
            HOME
        } else if site <= 3 && self.signals & (1 << (site - 1)) != 0 {
            let p = self.world.sites[site - 1];
            p.base() + Vec3(0.5, -1., 2.5)
        } else {
            self.event = Event::NeedSignal;
            return;
        };
        let destination = if blocked(&self.world, landing) {
            let Cell(x, _, z) = landing.cell();
            Vec3(landing.0, (self.world.top(x, z) + 1) as f32, landing.2)
        } else {
            landing
        };
        self.player.move_to(destination);
        self.player
            .look(-self.player.yaw, -0.18 - self.player.pitch);
        self.cancel();
        self.event = Event::Travel;
    }
    pub fn rest(&mut self) {
        self.advance_time(6.);
        self.revision = self.revision.wrapping_add(1);
        self.event = Event::Rest;
    }
}
