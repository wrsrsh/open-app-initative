//! A portable seven-layer sketch. The studio holds a single undo history.
//! Only the blocks built in the valley belong to a world save.
use crate::{
    material::*,
    math::Cell,
    plans::{MAX_PIECES, Piece, Project},
    save::checksum,
    terrain::{NEIGHBORS, World, index, inside},
};

pub const SIDE: usize = 7;
pub const SLICE: usize = SIDE * SIDE;
pub const SIZE: usize = SIDE * SLICE;
pub const MAX_NAME: usize = 24;
pub const MAX_BYTES: usize = 6 + 4 * MAX_NAME + SIZE + 4;
const HISTORY: usize = 64;
const MAGIC: &[u8; 5] = b"VALE\x01";
type Grid = [Block; SIZE];

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u8)]
pub enum Problem {
    Damaged = 1,
    Outside,
    Material,
    TooBig,
    Empty,
    NoFooting,
    UnknownName,
    Locked,
    NoHistory,
    MissingBuild,
    TooWide,
}

/// A stroke records once, even if it covers a whole layer.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Stroke {
    Brush(u64),
    Bucket(usize),
    Repeat,
    Turn,
    Mirror,
    Clear,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Drawing {
    name: String,
    cells: Grid,
}

fn valid_title(title: &str) -> bool {
    !title.is_empty()
        && title.trim() == title
        && title.chars().count() <= MAX_NAME
        && !title.chars().any(char::is_control)
}

impl Default for Drawing {
    fn default() -> Self {
        Self {
            name: "New plan".into(),
            cells: [AIR; SIZE],
        }
    }
}

impl Drawing {
    pub fn title(&self) -> &str {
        &self.name
    }
    pub fn grid(&self) -> &[Block; SIZE] {
        &self.cells
    }

    pub fn rename(&mut self, title: &str) -> Result<(), Problem> {
        if !valid_title(title) {
            return Err(Problem::UnknownName);
        }
        self.name = title.to_owned();
        Ok(())
    }

    pub fn count(&self) -> usize {
        self.cells.iter().filter(|&&b| b != AIR).count()
    }

    fn check(&self) -> Result<(), Problem> {
        if self.cells.iter().any(|&b| b >= ROOT) {
            return Err(Problem::Material);
        }
        if self.count() > MAX_PIECES {
            return Err(Problem::TooBig);
        }
        Ok(())
    }

    pub fn bill(&self) -> Inventory {
        let mut cost = [0; ITEMS];
        for &b in &self.cells {
            if b != AIR {
                cost[b as usize] += 1;
            }
        }
        cost
    }

    pub fn template(project: Project) -> Self {
        Self::from_parts(&project.parts()).expect("All starter plans fit the bench")
    }

    /// Trace only adjacent, player-set blocks. Natural soil, empty digs and
    /// tower parts never become part of a drawing.
    pub fn trace(world: &World, start: Cell) -> Result<Self, Problem> {
        let mut parts = Vec::new();
        let mut stack = vec![start];
        let mut visited = std::collections::BTreeSet::new();
        while let Some(p) = stack.pop() {
            if !inside(p) || !visited.insert(index(p)) {
                continue;
            }
            let Some(&block) = world.edits.get(&index(p)) else {
                continue;
            };
            if !(1..ROOT).contains(&block) {
                continue;
            }
            parts.push((p, block));
            if parts.len() > MAX_PIECES {
                return Err(Problem::TooBig);
            }
            for step in NEIGHBORS {
                stack.push(p + step);
            }
        }
        Self::from_parts(&parts)
    }

    fn from_parts(pieces: &[Piece]) -> Result<Self, Problem> {
        if pieces.is_empty() {
            return Err(Problem::MissingBuild);
        }
        let extent = |axis: fn(&Piece) -> i32| {
            let lo = pieces.iter().map(axis).min().unwrap();
            let hi = pieces.iter().map(axis).max().unwrap();
            if hi - lo >= SIDE as i32 {
                return Err(Problem::TooWide);
            }
            Ok((lo, hi))
        };
        let center = |(lo, hi)| (SIDE as i32 - 1 - (hi - lo)) / 2 - lo;
        let x0 = center(extent(|(p, _)| p.0)?);
        let z0 = center(extent(|(p, _)| p.2)?);
        let y0 = extent(|(p, _)| p.1)?.0;
        let mut model = Self::default();
        for &(Cell(x, y, z), b) in pieces {
            let key = (y - y0) as usize * SLICE + (z + z0) as usize * SIDE + (x + x0) as usize;
            model.cells[key] = b;
        }
        model.check()?;
        Ok(model)
    }

    /// Use the middle of the bottom layer as a pivot, or its nearest block.
    /// A hollow courtyard therefore attaches to solid footing as well.
    pub fn pivot(&self) -> Option<usize> {
        let middle = SIDE / 2;
        (0..SLICE)
            .filter(|&i| self.cells[i] != AIR)
            .min_by_key(|&i| {
                (i % SIDE).abs_diff(middle).pow(2) + (i / SIDE).abs_diff(middle).pow(2)
            })
    }

    pub fn pieces(&self) -> Result<Vec<Piece>, Problem> {
        if self.count() == 0 {
            return Err(Problem::Empty);
        }
        let pivot = self.pivot().ok_or(Problem::NoFooting)?;
        let mut parts = Vec::with_capacity(self.count());
        for (i, &b) in self.cells.iter().enumerate() {
            if b == AIR {
                continue;
            }
            let x = (i % SIDE) as i32 - (pivot % SIDE) as i32;
            let z = (i % SLICE / SIDE) as i32 - (pivot / SIDE) as i32;
            parts.push((Cell(x, (i / SLICE) as i32, z), b));
        }
        Ok(parts)
    }

    /// A fixed-size grid disallows duplicate cells and unbounded positions.
    /// Empty and unfinished drawings can be saved without being placeable.
    pub fn encode(&self) -> Vec<u8> {
        let mut data = Vec::with_capacity(MAX_BYTES);
        data.extend_from_slice(MAGIC);
        data.push(self.name.len() as u8);
        data.extend_from_slice(self.name.as_bytes());
        data.extend_from_slice(&self.cells);
        data.extend_from_slice(&checksum(&data).to_le_bytes());
        data
    }

    pub fn decode(data: &[u8]) -> Result<Self, Problem> {
        if !(6 + SIZE + 4..=MAX_BYTES).contains(&data.len()) || !data.starts_with(MAGIC) {
            return Err(Problem::Damaged);
        }
        let end = 6 + data[5] as usize;
        if data.len() != end + SIZE + 4
            || checksum(&data[..end + SIZE]).to_le_bytes() != data[end + SIZE..]
        {
            return Err(Problem::Damaged);
        }
        let mut model = Self::default();
        model.rename(std::str::from_utf8(&data[6..end]).map_err(|_| Problem::UnknownName)?)?;
        model.cells.copy_from_slice(&data[end..end + SIZE]);
        model.check()?;
        Ok(model)
    }
}

#[derive(Default)]
pub struct Desk {
    drawing: Drawing,
    undo: Vec<Grid>,
    redo: Vec<Grid>,
}

impl Desk {
    pub fn drawing(&self) -> &Drawing {
        &self.drawing
    }
    pub fn undo_count(&self) -> usize {
        self.undo.len()
    }
    pub fn redo_count(&self) -> usize {
        self.redo.len()
    }

    pub fn replace(&mut self, drawing: Drawing) {
        self.drawing = drawing;
        self.undo.clear();
        self.redo.clear();
    }

    pub fn rename(&mut self, title: &str) -> Result<(), Problem> {
        self.drawing.rename(title)
    }

    pub fn step(&mut self, redo: bool) -> Result<(), Problem> {
        let (from, to) = if redo {
            (&mut self.redo, &mut self.undo)
        } else {
            (&mut self.undo, &mut self.redo)
        };
        let cells = from.pop().ok_or(Problem::NoHistory)?;
        to.push(std::mem::replace(&mut self.drawing.cells, cells));
        Ok(())
    }

    pub fn paint(&mut self, layer: usize, ink: Block, stroke: Stroke) -> Result<(), Problem> {
        if layer >= SIDE {
            return Err(Problem::Outside);
        }
        if ink >= ROOT {
            return Err(Problem::Material);
        }
        let mut next = self.drawing.cells;
        let start = layer * SLICE;
        let old = &self.drawing.cells[start..start + SLICE];
        let row = &mut next[start..start + SLICE];
        match stroke {
            Stroke::Brush(mask) => {
                if mask >> SLICE != 0 {
                    return Err(Problem::Outside);
                }
                for (i, b) in row.iter_mut().enumerate() {
                    if mask & (1 << i) != 0 {
                        *b = ink;
                    }
                }
            }
            Stroke::Bucket(root) => {
                if root >= SLICE {
                    return Err(Problem::Outside);
                }
                let target = old[root];
                if target == ink {
                    return Ok(());
                }
                let mut stack = vec![root];
                while let Some(i) = stack.pop() {
                    if row[i] != target {
                        continue;
                    }
                    row[i] = ink;
                    if i % SIDE > 0 {
                        stack.push(i - 1);
                    }
                    if i % SIDE < SIDE - 1 {
                        stack.push(i + 1);
                    }
                    if i >= SIDE {
                        stack.push(i - SIDE);
                    }
                    if i < SLICE - SIDE {
                        stack.push(i + SIDE);
                    }
                }
            }
            Stroke::Repeat if layer == 0 => return Err(Problem::Outside),
            Stroke::Repeat => row.copy_from_slice(&self.drawing.cells[start - SLICE..start]),
            Stroke::Turn | Stroke::Mirror => {
                for (i, &b) in old.iter().enumerate() {
                    let (x, z) = (i % SIDE, i / SIDE);
                    let j = if stroke == Stroke::Turn {
                        x * SIDE + SIDE - 1 - z
                    } else {
                        z * SIDE + SIDE - 1 - x
                    };
                    row[j] = b;
                }
            }
            Stroke::Clear => row.fill(AIR),
        }
        if next == self.drawing.cells {
            return Ok(());
        }
        if next.iter().filter(|&&b| b != AIR).count() > MAX_PIECES {
            return Err(Problem::TooBig);
        }
        if self.undo.len() == HISTORY {
            self.undo.remove(0);
        }
        self.undo
            .push(std::mem::replace(&mut self.drawing.cells, next));
        self.redo.clear();
        Ok(())
    }
}
