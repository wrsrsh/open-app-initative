//! The lake basin and landmarks have fixed relationships between seeds. Coastlines,
//! ravines, islands, minerals and flora vary with the world seed.
use crate::material::*;
use crate::math::*;
use std::collections::{BTreeMap, VecDeque};

pub const WIDTH: i32 = 144;
pub const HEIGHT: i32 = 56;
pub const SEA: i32 = 12;
pub const CHUNK: i32 = 16;
pub const ROW: i32 = WIDTH / CHUNK;
pub const CHUNKS: usize = (ROW * ROW) as usize;
pub const VOLUME: usize = (WIDTH * WIDTH * HEIGHT) as usize;
pub const HOME: Vec3 = Vec3(72.5, 18., 112.5);
pub const SITES: [(i32, i32); 3] = [(39, 78), (108, 67), (70, 35)];

pub const NEIGHBORS: [Cell; 6] = [
    Cell(1, 0, 0),
    Cell(-1, 0, 0),
    Cell(0, 1, 0),
    Cell(0, -1, 0),
    Cell(0, 0, 1),
    Cell(0, 0, -1),
];
pub struct World {
    pub seed: u32,
    cells: Vec<Block>,
    pub edits: BTreeMap<usize, Block>,
    pub sites: [Cell; 3],
    pub dirty: [bool; CHUNKS],
    pub lights: Vec<Cell>,
}

pub fn inside(Cell(x, y, z): Cell) -> bool {
    (0..WIDTH).contains(&x) && (0..WIDTH).contains(&z) && (0..HEIGHT).contains(&y)
}
pub fn index(Cell(x, y, z): Cell) -> usize {
    ((z * WIDTH + x) * HEIGHT + y) as usize
}
pub fn coords(i: usize) -> Cell {
    let i = i as i32;
    Cell(i / HEIGHT % WIDTH, i % HEIGHT, i / HEIGHT / WIDTH)
}
pub fn chunk(Cell(x, _, z): Cell) -> usize {
    (z / CHUNK * ROW + x / CHUNK) as usize
}

impl World {
    pub fn new(seed: u32) -> Self {
        let mut world = Self {
            seed,
            cells: vec![AIR; VOLUME],
            edits: BTreeMap::new(),
            sites: [Cell::default(); 3],
            dirty: [true; CHUNKS],
            lights: Vec::new(),
        };
        world.land();
        world.hollows();
        world.trees();
        world.landmarks();
        world.flood();
        world.lights = world
            .cells
            .iter()
            .enumerate()
            .filter(|&(_, b)| *b == LANTERN)
            .map(|(i, _)| coords(i))
            .collect();
        world
    }
    pub fn get(&self, c: Cell) -> Block {
        if inside(c) { self.cells[index(c)] } else { AIR }
    }
    pub fn top(&self, x: i32, z: i32) -> i32 {
        (0..HEIGHT)
            .rev()
            .find(|&y| solid(self.get(Cell(x, y, z))))
            .unwrap_or(0)
    }
    fn set(&mut self, c: Cell, b: Block) {
        if inside(c) {
            self.cells[index(c)] = b;
        }
    }

    /// Changing one cell also changes occlusion on diagonally adjacent faces.
    fn mark(&mut self, cell: Cell) {
        for x in -1..=1 {
            for z in -1..=1 {
                let p = cell + Cell(x, 0, z);
                if inside(p) {
                    self.dirty[chunk(p)] = true;
                }
            }
        }
    }
    pub fn edit(&mut self, cell: Cell, block: Block) {
        let previous = self.get(cell);
        self.set(cell, block);
        self.edits.insert(index(cell), block);
        self.mark(cell);
        if previous == LANTERN && block != LANTERN {
            self.lights.retain(|&p| p != cell);
        }
        if block == LANTERN && previous != block {
            self.lights.push(cell);
        }
    }

    /// Flood open spaces connected to the waterline, draining sealed rooms.
    /// One u16 represents all potential water levels in a vertical column.
    /// We can recompute reachability without copying or clearing the world.
    pub fn flood(&mut self) {
        const EDGE: usize = WIDTH as usize;
        const DEPTH: usize = HEIGHT as usize;
        const TOP: u16 = 1 << (SEA - 1);
        const _: () = assert!(SEA > 1 && SEA <= 16 && SEA < HEIGHT);

        #[derive(Clone, Copy, Default)]
        struct Column {
            open: u16,
            before: u16,
            wet: u16,
        }
        impl Column {
            // Spread a new connection both up and down to the next solid.
            // A single column may hold multiple disconnected passageways.
            fn fill(&mut self, from: u16) -> bool {
                let mut fresh = from & self.open & !self.wet;
                if fresh == 0 {
                    return false;
                }
                while fresh != 0 {
                    self.wet |= fresh;
                    fresh = ((fresh << 1) | (fresh >> 1)) & self.open & !self.wet;
                }
                true
            }
        }

        let mut columns = vec![Column::default(); EDGE * EDGE];
        let mut queue = VecDeque::new();
        for (i, blocks) in self.cells.as_chunks::<DEPTH>().0.iter().enumerate() {
            let c = &mut columns[i];
            // Level zero is the permanent foundation.
            for (y, &b) in blocks[..SEA as usize].iter().enumerate().skip(1) {
                c.open |= u16::from(matches!(b, AIR | WATER)) << y;
                c.before |= u16::from(b == WATER) << y;
            }
            if blocks[SEA as usize] == AIR && c.fill(TOP) {
                queue.push_back(i);
            }
        }

        while let Some(i) = queue.pop_front() {
            let from = columns[i].wet;
            let mut spread = |j: usize| {
                if columns[j].fill(from) {
                    queue.push_back(j);
                }
            };
            if !i.is_multiple_of(EDGE) {
                spread(i - 1);
            }
            if i % EDGE < EDGE - 1 {
                spread(i + 1);
            }
            if i >= EDGE {
                spread(i - EDGE);
            }
            if i < EDGE * (EDGE - 1) {
                spread(i + EDGE);
            }
        }

        for (i, c) in columns.into_iter().enumerate() {
            let mut changed = c.wet ^ c.before;
            if changed == 0 {
                continue;
            }
            let base = i * DEPTH;
            // Chunks cover the full height, so one mark per column suffices.
            self.mark(coords(base));
            while changed != 0 {
                let y = changed.trailing_zeros() as usize;
                self.cells[base + y] = if c.wet & (1 << y) != 0 { WATER } else { AIR };
                changed &= changed - 1;
            }
        }
    }

    fn elevation(&self, x: f32, z: f32) -> f32 {
        let n = |p| noise(self.seed, x, z, p);
        let dist = |u: f32, v: f32| (x - u).hypot(z - v);
        let rough = n(7.0) * 1.8 + n(3.0) * 0.65;
        let edge = (x - 72.).abs().max((z - 72.).abs());
        let mountain = smooth((edge - 39.) / 32.) * (15. + n(18.) * 12.);
        let upland = 17. + n(27.) * 6. + rough + mountain;
        let basin = dist(74., 74.) - 29. + noise(self.seed ^ 772, x, z, 13.) * 5.;
        let channel = (z - 74. - 13. * (x * 0.066).sin() - 4. * n(17.)).abs() - 3.;
        let river = channel + 10. * smooth((edge - 50.) / 22.);
        let water = SEA as f32 + (basin.min(river) * 0.64 + rough * 0.65).max(-7.);
        let cut = mix(water, upland, smooth((basin.min(river) - 3.) / 17.));
        let mut h = upland.min(cut);
        // Small island in the lake and the three elevated headlands.
        h = h.max(16.0 - dist(76., 71.) * 0.86 + rough * 0.7);
        for (a, b) in SITES {
            h = h.max(17.0 - (dist(a as f32, b as f32) - 4.).max(0.) * 0.63 + rough * 0.35);
        }
        let plateau = 17. + ((z - 110.) * 0.51).clamp(-10., 0.);
        let w = smooth((19. - dist(72., 110.)) / 11.);
        mix(h, plateau, w)
    }
    fn land(&mut self) {
        for z in 0..WIDTH {
            for x in 0..WIDTH {
                let top = (self.elevation(x as f32, z as f32).round() as i32).clamp(3, HEIGHT - 9);
                let seed = hash(self.seed, x, z);
                let frost = 29 + (seed % 4) as i32;
                for y in 0..=top {
                    let ore = hash(seed, y, 43);
                    let b = if y == 0 {
                        ROOT
                    } else if top <= SEA + 1 && y >= top - 2 {
                        SAND
                    } else if y == top && top >= frost {
                        SNOW
                    } else if y == top && top < 26 {
                        GRASS
                    } else if top < 26 && y > top - 3 {
                        LOAM
                    } else if ore.is_multiple_of(41) {
                        AMBER
                    } else if y < 6 + (seed % 3) as i32 {
                        BASALT
                    } else if (y + x / 15 + z / 8).rem_euclid(11) < 2 {
                        CHALK
                    } else {
                        SHALE
                    };
                    self.set(Cell(x, y, z), b);
                }
            }
        }
    }

    fn hollows(&mut self) {
        for (cx, cz, radius) in [(34, 105, 12), (108, 110, 14), (39, 36, 12), (99, 34, 13)] {
            for i in -radius..=radius {
                let x = cx + i;
                let z = cz + (5. * (i as f32 * 0.32).sin()) as i32;
                let center = 14 + (i * i / (radius * 4));
                for dz in -3..=3 {
                    for dy in -2..=3 {
                        if dz * dz + dy * dy < 9 {
                            self.set(Cell(x, center + dy, z + dz), AIR);
                        }
                    }
                }
                if i % 5 == 0 {
                    self.set(Cell(x, center - 2, z + 2), AMBER);
                }
            }
        }
    }

    fn trees(&mut self) {
        for z in 3..WIDTH - 3 {
            for x in 3..WIDTH - 3 {
                let roll = hash(self.seed ^ 0x9d00, x, z);
                if !roll.is_multiple_of(24)
                    || (x - 72).abs() < 11 && (95..121).contains(&z)
                    || SITES
                        .iter()
                        .any(|(a, b)| (x - a).abs() <= 5 && (z - b).abs() <= 5)
                {
                    continue;
                }
                let y = self.top(x, z);
                if self.get(Cell(x, y, z)) != GRASS || y < SEA + 2 {
                    continue;
                }
                self.tree(Cell(x, y, z), roll / 24);
            }
        }
    }
    fn tree(&mut self, Cell(x, y, z): Cell, roll: u32) {
        let maple = roll % 7 < 2;
        let h = if maple {
            5 + (roll % 2) as i32
        } else {
            6 + (roll % 5) as i32
        };
        for k in 1..h {
            self.set(Cell(x, y + k, z), FIR);
        }
        for k in 3..=h {
            let r = if maple {
                if k == h { 1 } else { 2 }
            } else {
                (h - k + 1) / 3 + (h - k) % 2
            };
            for dx in -r..=r {
                for dz in -r..=r {
                    let c = Cell(x + dx, y + k, z + dz);
                    if dx.abs() + dz.abs() <= r + 1 && self.get(c) == AIR {
                        self.set(c, if maple { MAPLE } else { NEEDLES });
                    }
                }
            }
        }
    }
    fn landmarks(&mut self) {
        for (i, (x, z)) in SITES.into_iter().enumerate() {
            let y = self.top(x, z).max(17);
            // A level landing and a hollow stone bell-tower.
            for a in -3i32..=3 {
                for b in -3i32..=3 {
                    for h in 1..HEIGHT {
                        let p = Cell(x + a, h, z + b);
                        if h > y {
                            self.set(p, AIR);
                        } else if h == y {
                            self.set(
                                p,
                                if a.abs().max(b.abs()) == 3 {
                                    CHALK
                                } else {
                                    RUIN
                                },
                            );
                        } else if h > y - 6 {
                            self.set(p, SHALE);
                        }
                    }
                }
            }
            for (a, b) in [(-2, -2), (2, -2), (-2, 2), (2, 2)] {
                for h in 1..=7 {
                    self.set(Cell(x + a, y + h, z + b), RUIN);
                }
            }
            for h in 7..=10 {
                let r = 10 - h;
                for a in -r..=r {
                    for b in -r..=r {
                        self.set(Cell(x + a, y + h, z + b), if h == 7 { RUIN } else { TILES });
                    }
                }
            }
            let nest = Cell(x, y + 2, z);
            self.set(nest + Cell(0, -1, 0), RUIN);
            self.set(nest, NEST);
            self.set(Cell(x, y + 11, z), RUIN);
            self.sites[i] = nest;
            for (a, b) in [(-5, 2), (4, 5), (5, 4)] {
                let top = self.top(x + a, z + b);
                self.set(Cell(x + a, top, z + b), AMBER);
            }
        }
        // A weathered arch frames the path down to the western signal.
        for x in 46i32..=58 {
            for z in 89..=91 {
                let r = (x - 52).abs();
                for y in 9..=23 - r / 3 {
                    if r > 4 || y > 20 - r / 2 {
                        self.set(Cell(x, y, z), if y == 23 - r / 3 { GRASS } else { SHALE });
                    } else if y > 14 {
                        self.set(Cell(x, y, z), AIR);
                    }
                }
            }
        }
        // Jetty. A gentle set of wooden steps connects the high camp to the lake.
        for z in 92..=108 {
            let y = 13 + (z - 101).max(0) / 2;
            for x in 70..=74 {
                for k in y + 1..HEIGHT {
                    self.set(Cell(x, k, z), AIR);
                }
                self.set(Cell(x, y, z), PLANK);
            }
            if (z - 92) % 5 == 0 {
                for x in [70, 74] {
                    for k in 5..=y + 1 {
                        self.set(Cell(x, k, z), FIR);
                    }
                    if (x + z) % 2 == 0 {
                        self.set(Cell(x, y + 2, z), LANTERN);
                    }
                }
            }
        }
        // Keep the first approach and a few resource outcrops readable on every seed.
        for (x, z) in [(67, 108), (78, 106), (61, 101), (83, 99)] {
            for (dx, dz, rise) in [(0, 0, 2), (1, 0, 1), (0, 1, 1), (-1, 0, 1)] {
                let h = self.top(x + dx, z + dz);
                for k in 1..=rise {
                    self.set(Cell(x + dx, h + k, z + dz), SHALE);
                }
                self.set(
                    Cell(x + dx, h + rise, z + dz),
                    if dx == 0 { AMBER } else { SHALE },
                );
            }
        }
        for (x, z, roll) in [
            (64, 112, 18),
            (81, 113, 8),
            (62, 102, 7),
            (82, 105, 25),
            (76, 71, 16),
        ] {
            let h = self.top(x, z);
            if self.get(Cell(x, h, z)) == GRASS {
                self.tree(Cell(x, h, z), roll);
            }
        }
        self.set(Cell(75, 18, 110), FIR);
        self.set(Cell(75, 19, 110), LANTERN);
        self.set(Cell(72, 17, 112), ROOT);
        for y in 18..21 {
            self.set(Cell(72, y, 112), AIR);
        }
    }
}
