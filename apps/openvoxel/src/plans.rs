//! A plan places ordinary blocks. The preview, material bill, undo and
//! finished structures all use the same cell list.

use crate::{
    bench::{Drawing, Problem},
    game::{Event, Game},
    material::*,
    math::*,
    terrain::*,
};
use std::f32::consts::FRAC_PI_2;

pub type Piece = (Cell, Block);
pub const MAX_PIECES: usize = 128;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u8)]
pub enum Project {
    Haven,
    Walkway,
    Stairs,
    Cabin,
    Observatory,
    Garden,
}

pub const PROJECTS: [Project; 6] = [
    Project::Haven,
    Project::Walkway,
    Project::Stairs,
    Project::Cabin,
    Project::Observatory,
    Project::Garden,
];

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u8)]
pub enum Status {
    Ready,
    Outside,
    Occupied,
    InTheWay,
    TooFar,
    NotEnough,
    Locked,
    NoFooting,
}

// The plank under the door is the origin. There must be two clear cells
// between that floor and the lantern, including after a visit or reload.
const ARCH: [Piece; 13] = [
    (Cell(0, 0, 0), PLANK),
    (Cell(-1, 0, 0), SHALE),
    (Cell(1, 0, 0), SHALE),
    (Cell(-1, 1, 0), FIR),
    (Cell(1, 1, 0), FIR),
    (Cell(-1, 2, 0), FIR),
    (Cell(1, 2, 0), FIR),
    (Cell(-1, 3, 0), GLASS),
    (Cell(1, 3, 0), GLASS),
    (Cell(0, 3, 0), LANTERN),
    (Cell(0, 4, 0), TILES),
    (Cell(-1, 4, 0), TILES),
    (Cell(1, 4, 0), TILES),
];

fn rotate(Cell(x, y, z): Cell, turn: u8) -> Cell {
    match turn % 4 {
        0 => Cell(x, y, z),
        1 => Cell(-z, y, x),
        2 => Cell(-x, y, -z),
        _ => Cell(z, y, -x),
    }
}

fn house(large: bool) -> Vec<Piece> {
    let mut cells = ARCH.to_vec();
    let depth = if large { 4 } else { 3 };
    for d in 0..=depth {
        for x in -2i32..=2 {
            let side = x.abs() == 2;
            let corner = side && (d == 0 || d == depth);
            if d == 0 && !side {
                continue; // The front door is already in the arch.
            }
            let mut put = |y, block| cells.push((Cell(x, y, -d), block));
            put(0, if corner { SHALE } else { PLANK });
            if side || d == depth {
                let post = if large { CHALK } else { FIR };
                put(1, if corner { post } else { PLANK });
                let pane = large || x == 0 || (side && d == 2);
                put(
                    2,
                    if corner {
                        post
                    } else if pane {
                        GLASS
                    } else {
                        PLANK
                    },
                );
            }
            if large {
                // Open gallery with a raised, transparent skylight.
                if corner {
                    put(3, CHALK);
                } else if (side && d == 2) || (d == depth && x == 0) {
                    put(3, LANTERN);
                }
                if side || d == depth {
                    put(4, TILES);
                } else {
                    put(5, GLASS);
                    if x.abs() == 1 || d == 1 || d == depth - 1 {
                        put(4, GLASS);
                    }
                }
            } else if side {
                put(3, TILES);
            } else {
                put(4, TILES);
                if x.abs() == 1 || d == depth {
                    put(3, PLANK);
                }
            }
        }
    }
    cells
}

fn cost(cells: &[Piece]) -> Inventory {
    let mut required = [0; ITEMS];
    for &(_, block) in cells {
        required[block as usize] += 1;
    }
    required
}

impl Project {
    pub fn towers(self) -> u32 {
        match self {
            Self::Cabin => 1,
            Self::Observatory => 3,
            _ => 0,
        }
    }

    pub fn parts(self) -> Vec<Piece> {
        let mut cells = Vec::new();
        match self {
            Self::Haven => return ARCH.to_vec(),
            Self::Garden => return crate::garden::pieces(),
            Self::Walkway => {
                for d in 0..4 {
                    for x in -1..=1 {
                        let pier = x != 0 && (d == 0 || d == 3);
                        cells.push((Cell(x, 0, -d), if pier { FIR } else { PLANK }));
                        if pier && d == 3 {
                            cells.push((Cell(x, 1, -d), LANTERN));
                        }
                    }
                }
            }
            Self::Stairs => {
                for d in 0..4 {
                    for x in 0..2 {
                        cells.push((Cell(x, d, -d), PLANK));
                        if d > 0 {
                            cells.push((Cell(x, d - 1, -d), PLANK));
                        }
                    }
                }
            }
            Self::Cabin | Self::Observatory => return house(self == Self::Observatory),
        }
        cells
    }

    pub fn cost(self) -> Inventory {
        cost(&self.parts())
    }
}

#[derive(Clone, Copy, Debug)]
pub struct Plan {
    pub project: Project,
    pub x: i32,
    pub z: i32,
    pub turn: u8,
}

pub struct Preview {
    pub anchor: Cell,
    pub cells: Vec<Piece>,
    pub status: Status,
}

pub struct Receipt {
    seed: u32,
    revision: u32,
    before: Inventory,
    after: Inventory,
    previous_count: u32,
    cells: Vec<(Cell, Block, bool)>,
}

impl Game {
    pub fn ahead(&self, project: Project) -> Plan {
        let (x, z, turn) = self.footing(Some(project), &project.parts());
        Plan {
            project,
            x,
            z,
            turn,
        }
    }

    fn footing(&self, project: Option<Project>, parts: &[Piece]) -> (i32, i32, u8) {
        let turn = ((self.player.yaw / FRAC_PI_2).round() as i32).rem_euclid(4) as u8;
        let Cell(x, _, z) = self.player.feet.cell() + rotate(Cell(0, 0, -4), turn);
        let start = (x.clamp(0, WIDTH - 1), z.clamp(0, WIDTH - 1), turn);
        let beds = if matches!(project, Some(Project::Garden | Project::Haven)) {
            self.world.beds()
        } else {
            vec![]
        };
        let doorways: Vec<Cell> = if project == Some(Project::Garden) {
            self.world.havens().into_iter().map(coords).collect()
        } else {
            vec![]
        };
        // Try the nearest clear footing first, especially for wide roofs.
        for radius in 0i32..=6 {
            for dx in -radius..=radius {
                let dz = radius - dx.abs();
                for offset in [dz, -dz] {
                    let x = start.0 + dx;
                    let z = start.1 + offset;
                    let preview = self.preview_parts(project, parts, x, z, turn);
                    if matches!(
                        preview.status,
                        Status::Ready | Status::NotEnough | Status::Locked
                    ) {
                        // A lantern arch and a garden fit together at camp.
                        // Suggest adjacent plots instead of stacking a new
                        // bed on the roof or dropping a roof on a planted bed.
                        // Leave a little room to tend a flower from the front.
                        // Explicitly moved plans may still share an edge.
                        let crowded = |b: &Cell| (b.0 - x).abs() < 4 && (b.2 - z).abs() < 4;
                        if (project == Some(Project::Garden) && doorways.iter().any(crowded))
                            || (project == Some(Project::Haven) && beds.iter().any(crowded))
                        {
                            continue;
                        }
                        if project == Some(Project::Garden)
                            && ((preview.anchor.1 as f32 - self.player.feet.1).abs() > 2.5
                                || beds
                                    .iter()
                                    .any(|b| (b.0 - x).abs() < 3 && (b.2 - z).abs() < 3))
                        {
                            continue;
                        }
                        if matches!(project, Some(Project::Haven | Project::Garden))
                            && preview.cells.iter().any(|&(c, _)| {
                                c.1 == preview.anchor.1
                                    && (1..=2).any(|h| self.world.bed(c + Cell(0, -h, 0)))
                            })
                        {
                            continue;
                        }
                        return (x, z, turn);
                    }
                }
            }
        }
        start
    }

    pub fn preview(&self, plan: Plan) -> Preview {
        self.preview_parts(
            Some(plan.project),
            &plan.project.parts(),
            plan.x,
            plan.z,
            plan.turn,
        )
    }

    /// A drawing and a published plan share collision, reach and cost rules.
    /// Callers request a suggestion by omitting a position.
    pub fn drawing_site(
        &self,
        drawing: &Drawing,
        at: Option<(i32, i32, u8)>,
    ) -> Result<(u8, Preview), Problem> {
        let parts = drawing.pieces()?;
        let (x, z, turn) = at.unwrap_or_else(|| self.footing(None, &parts));
        Ok((turn, self.preview_parts(None, &parts, x, z, turn)))
    }

    fn preview_parts(
        &self,
        project: Option<Project>,
        parts: &[Piece],
        x: i32,
        z: i32,
        turn: u8,
    ) -> Preview {
        if !inside(Cell(x, 0, z)) {
            return Preview {
                anchor: Cell(x, 0, z),
                cells: vec![],
                status: Status::Outside,
            };
        }
        // Anchor the entrance to the ground or waterline. The far end of
        // a boardwalk can span a gap without forcing the path to follow it.
        let y = (self.world.top(x, z) + 1).max(SEA);
        let anchor = Cell(x, y, z);
        let mut cells = parts.to_vec();
        for (p, _) in &mut cells {
            *p = anchor + rotate(*p, turn);
        }
        let status = if !self.creative
            && self.signals.count_ones() < project.map_or(0, Project::towers)
        {
            Status::Locked
        } else if cells.iter().any(|&(p, _)| !inside(p))
            || (project == Some(Project::Garden) && anchor.1 + 2 >= HEIGHT)
        {
            Status::Outside
        } else if !self.creative && (anchor.center() - self.player.feet).length_sq() > 10. * 10. {
            Status::TooFar
        } else if cells.iter().any(|&(p, _)| solid(self.world.get(p))) {
            Status::Occupied
        } else if cells.iter().any(|&(p, _)| self.player.intersects(p)) {
            Status::InTheWay
        } else if !self.creative
            && cost(&cells)
                .iter()
                .zip(self.inventory)
                .any(|(need, have)| *need > have)
        {
            Status::NotEnough
        } else {
            Status::Ready
        };
        Preview {
            anchor,
            cells,
            status,
        }
    }

    /// Recheck against current terrain and inventory even if a client has
    /// already drawn a valid preview. Nothing changes on a failed placement.
    pub fn construct(&mut self, plan: Plan) -> Result<Receipt, Status> {
        self.apply_plan(self.preview(plan))
    }

    pub fn build_drawing(
        &mut self,
        drawing: &Drawing,
        x: i32,
        z: i32,
        turn: u8,
    ) -> Result<Receipt, Status> {
        let (_, preview) = self
            .drawing_site(drawing, Some((x, z, turn)))
            .map_err(|_| Status::NoFooting)?;
        self.apply_plan(preview)
    }

    fn apply_plan(&mut self, preview: Preview) -> Result<Receipt, Status> {
        if preview.status != Status::Ready {
            return Err(preview.status);
        }
        let before = self.inventory;
        let previous_count = self.built;
        let mut cells = Vec::with_capacity(preview.cells.len());
        for (p, block) in preview.cells {
            cells.push((p, block, self.world.edits.contains_key(&index(p))));
            if !self.creative {
                self.inventory[block as usize] -= 1;
            }
            self.world.edit(p, block);
        }
        if preview.anchor.1 <= SEA {
            self.world.flood();
        }
        self.built = self.built.saturating_add(cells.len() as u32);
        self.cancel();
        self.changed = preview.anchor;
        self.resource = PLANK;
        self.event = Event::Place;
        self.revision = self.revision.wrapping_add(1);
        Ok(Receipt {
            seed: self.world.seed,
            revision: self.revision,
            before,
            after: self.inventory,
            previous_count,
            cells,
        })
    }

    /// Only while reviewing the just-built plan. A later edit invalidates
    /// the receipt, so it cannot restore inventory after another purchase.
    pub fn undo_plan(&mut self, receipt: &Receipt) -> bool {
        if self.revision != receipt.revision
            || self.inventory != receipt.after
            || self.world.seed != receipt.seed
            || receipt
                .cells
                .iter()
                .any(|&(p, b, _)| self.world.get(p) != b)
        {
            return false;
        }
        let mut wet = false;
        for &(p, _, edited) in &receipt.cells {
            // A previous edit here can only have been an excavation.
            // Water is derived from connectivity, never stored as an edit.
            self.world.edit(p, AIR);
            if !edited {
                self.world.edits.remove(&index(p));
            }
            wet |= p.1 <= SEA;
        }
        if wet {
            self.world.flood();
        }
        self.inventory = receipt.before;
        self.built = receipt.previous_count;
        self.revision = self.revision.wrapping_add(1);
        self.event = Event::Quiet;
        true
    }

    pub fn visit_haven(&mut self, lamp: usize) -> bool {
        if lamp >= VOLUME {
            return false;
        }
        let lamp = coords(lamp);
        let Some(turn) = self.world.haven(lamp) else {
            return false;
        };
        let landing = lamp.base() + Vec3(0.5, -2., 0.5);
        self.player.move_to(landing);
        self.player.look(
            turn as f32 * FRAC_PI_2 - self.player.yaw,
            -0.15 - self.player.pitch,
        );
        self.cancel();
        self.event = Event::Haven;
        true
    }
}

impl World {
    /// Recognize the blocks themselves so hand-built arches work too.
    /// A sealed entrance or a flooded landing is not a travel destination.
    fn haven(&self, lamp: Cell) -> Option<u8> {
        let floor = lamp + Cell(0, -3, 0);
        if self.get(lamp) != LANTERN
            || self.get(floor + Cell(0, 1, 0)) != AIR
            || self.get(floor + Cell(0, 2, 0)) != AIR
        {
            return None;
        }
        for turn in 0..2 {
            if ARCH
                .iter()
                .all(|&(p, b)| self.get(floor + rotate(p, turn)) == b)
            {
                let ahead = rotate(Cell(0, 0, -1), turn);
                let back = floor + ahead * (-1);
                let prefer_back = self.get(back) == PLANK && self.get(floor + ahead) != PLANK;
                return Some(if prefer_back { turn + 2 } else { turn });
            }
        }
        None
    }

    pub fn havens(&self) -> Vec<usize> {
        let mut sites: Vec<_> = self
            .lights
            .iter()
            .copied()
            .filter(|&p| self.haven(p).is_some())
            .map(index)
            .collect();
        sites.sort_unstable();
        sites
    }
}
