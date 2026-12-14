//! Optional walking directions. Search only when a player asks to track a goal.
//! Each node represents a clear, two-block-high place to stand or surface swim.

use crate::{
    game::Game,
    guide::Objective,
    material::*,
    math::*,
    player::{EYE, Input, cast},
    terrain::*,
};
use std::{
    cmp::Reverse,
    collections::{BTreeMap, BinaryHeap},
};

const UP: Cell = Cell(0, 1, 0);
const DOWN: Cell = Cell(0, -1, 0);
const CARDINAL: [Cell; 4] = [Cell(1, 0, 0), Cell(-1, 0, 0), Cell(0, 0, 1), Cell(0, 0, -1)];
const DIAGONAL: [Cell; 4] = [
    Cell(1, 0, 1),
    Cell(-1, 0, -1),
    Cell(1, 0, -1),
    Cell(-1, 0, 1),
];

fn clear(world: &World, p: Cell) -> bool {
    inside(p) && !solid(world.get(p)) && !solid(world.get(p + UP))
}

fn supported(world: &World, p: Cell) -> bool {
    solid(world.get(p + DOWN)) || (p.1 == SEA - 1 && world.get(p) == WATER)
}

fn start(world: &World, feet: Vec3) -> Option<Cell> {
    let Cell(x, y, z) = (feet + Vec3(0., 0.45, 0.)).cell();
    (1..=(y + 1).min(HEIGHT - 1))
        .rev()
        .map(|h| Cell(x, h, z))
        .find(|&p| clear(world, p) && supported(world, p))
}

fn next(world: &World, p: Cell, offset: Cell) -> Option<Cell> {
    let q = p + offset;
    if !inside(q) {
        return None;
    }
    let mut landing = q;
    if solid(world.get(q)) {
        if !clear(world, p + UP) {
            return None;
        }
        landing = q + UP;
    } else {
        // Crossing the edge still needs headroom at the starting height.
        if !clear(world, q) {
            return None;
        }
        // Keep every step reversible. A two-block drop can trap the
        // player at the bottom of a hollow after collecting a deposit.
        if !supported(world, landing) {
            landing = landing + DOWN;
            if !supported(world, landing) {
                return None;
            }
        }
    }
    if !clear(world, landing) {
        return None;
    }
    if offset.0 != 0 && offset.2 != 0 {
        if p.1 != landing.1 {
            return None;
        }
        for side in [Cell(p.0, p.1, q.2), Cell(q.0, p.1, p.2)] {
            if !clear(world, side) || !supported(world, side) {
                return None;
            }
        }
    }
    Some(landing)
}

// A rock can serve as the one step between an upper bank and the lake.
// If taking it could break that link, look for a short way around it before
// recommending the deposit. The player can still mine any block manually.
fn is_step(world: &World, block: Cell) -> bool {
    let p = block + UP;
    if !clear(world, p) || world.get(block) == SAND && block.1 < SEA {
        return false;
    }
    let exits: Vec<Cell> = CARDINAL
        .into_iter()
        .filter_map(|d| next(world, p, d))
        .collect();
    if exits.len() < 2 || !exits.iter().any(|c| c.1 > p.1) {
        return false;
    }
    let mut region = vec![exits[0]];
    let mut i = 0;
    while i < region.len() {
        for step in CARDINAL {
            let Some(cell) = next(world, region[i], step) else {
                continue;
            };
            if (cell.0 == p.0 && cell.2 == p.2)
                || (cell.0 - p.0).abs().max((cell.2 - p.2).abs()) > 4
                || region.contains(&cell)
            {
                continue;
            }
            region.push(cell);
        }
        if exits.iter().all(|c| region.contains(c)) {
            return false;
        }
        i += 1;
    }
    true
}

fn feet(c: Cell) -> Vec3 {
    c.base() + Vec3(0.5, 0., 0.5)
}

fn at_target(world: &World, eye: Vec3, target: Vec3, tower: bool) -> bool {
    let span = target - eye;
    let sq = span.length_sq();
    // Stop inside the tower with the cradle visible, away from corner pillars.
    let reach = if tower { 3.35 } else { 5.6 };
    // Avoid standing on and removing our own foothold.
    if span.0.hypot(span.2) < 0.85 || !(0.01..reach * reach).contains(&sq) {
        return false;
    }
    // A ray through an exact grid corner can graze a nearer column after
    // the player coasts a few centimeters. Require clearance around the eye.
    DIAGONAL.into_iter().all(|offset| {
        let from = eye + offset.base() * 0.14 + Vec3(0., -0.11, 0.);
        let d = target - from;
        cast(world, from, d * (1. / d.length_sq().sqrt()), 6.5)
            .is_some_and(|h| h.cell == target.cell())
    })
}

fn route(game: &Game, target: Vec3, tower: bool) -> Option<Vec<Cell>> {
    let world = &game.world;
    if !tower && is_step(world, target.cell()) {
        return None;
    }
    let eye = game.player.eye();
    if (game.player.grounded || game.player.swimming)
        && game.player.speed.length_sq() < 0.01
        && at_target(world, eye, target, tower)
    {
        return Some(Vec::new());
    }
    let first = start(world, game.player.feet)?;
    search(world, first, target.cell(), 56, !tower, |p| {
        at_target(world, feet(p) + Vec3(0., EYE, 0.), target, tower)
    })
}

fn search(
    world: &World,
    first: Cell,
    goal: Cell,
    allowance: i32,
    mining: bool,
    reached: impl Fn(Cell) -> bool,
) -> Option<Vec<Cell>> {
    let heuristic = |p: Cell| {
        let x = (p.0 - goal.0).abs();
        let z = (p.2 - goal.2).abs();
        (x.max(z) * 10 + x.min(z) * 4 - allowance).max(0)
    };
    let mut frontier = BinaryHeap::new();
    let mut visited = BTreeMap::new();
    let initial = index(first);
    visited.insert(initial, (0, initial));
    frontier.push(Reverse((heuristic(first), 0, initial)));
    while let Some(Reverse((_, price, id))) = frontier.pop() {
        if price > visited[&id].0 {
            continue;
        }
        let p = coords(id);
        if reached(p) {
            let mut path = vec![p];
            let mut cursor = id;
            while cursor != initial {
                cursor = visited[&cursor].1;
                path.push(coords(cursor));
            }
            path.reverse();
            return Some(path);
        }
        for offset in CARDINAL.into_iter().chain(DIAGONAL) {
            let Some(q) = next(world, p, offset) else {
                continue;
            };
            // Removing a deposit that bridged two banks must not cut off
            // the walk back. Approach it from an independent foothold.
            if mining && q + DOWN == goal {
                continue;
            }
            let index = index(q);
            let length = if offset.0 != 0 && offset.2 != 0 {
                14
            } else {
                10
            };
            let bank = if world.get(q) == WATER { 5 } else { 0 };
            let step = (q.1 - p.1).abs();
            let total = price + length + bank + step;
            if visited.get(&index).is_none_or(|&(cost, _)| total < cost) {
                visited.insert(index, (total, id));
                frontier.push(Reverse((total + heuristic(q), total, index)));
            }
        }
    }
    None
}

/// A walk lasts for one requested route and is never part of a saved world.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u8)]
pub enum Walk {
    Manual,
    Following,
    Blocked,
}

pub struct Trail {
    pub target: Vec3,
    pub goal: Objective,
    path: Vec<Cell>,
    cursor: usize,
    pin: bool,
    walk: Walk,
    since_step: f32,
}

impl Trail {
    fn new(target: Vec3, goal: Objective, path: Vec<Cell>, pin: bool) -> Self {
        Self {
            target,
            goal,
            path,
            cursor: 0,
            pin,
            walk: Walk::Manual,
            since_step: 0.,
        }
    }

    /// Use the surface for a point picked on the map. Marking a spot by
    /// hand preserves its floor so places in caves and houses work too.
    pub fn surface(world: &World, x: i32, z: i32) -> Option<Cell> {
        if !(0..WIDTH).contains(&x) || !(0..WIDTH).contains(&z) {
            return None;
        }
        let mut p = Cell(x, world.top(x, z) + 1, z);
        if world.get(p) == WATER {
            p.1 = SEA - 1;
        }
        (clear(world, p) && supported(world, p)).then_some(p)
    }

    pub fn here(game: &Game) -> Option<Cell> {
        start(&game.world, game.player.feet)
    }

    /// A named place needs an actual landing, unlike the approach to a
    /// tower or a mineral deposit that can be reached from a few steps away.
    pub fn to_pin(game: &Game, destination: Cell) -> Option<Self> {
        let world = &game.world;
        if game.player.flying || !clear(world, destination) || !supported(world, destination) {
            return None;
        }
        let origin = Self::here(game)?;
        let path = search(world, origin, destination, 0, false, |cell| {
            cell == destination
        })?;
        Some(Self::new(
            feet(destination) + Vec3(0., EYE, 0.),
            game.objective(),
            path,
            true,
        ))
    }

    /// Approach from outside a bed so the whole flower stays visible.
    pub fn to_bed(game: &Game, center: Cell) -> Option<Self> {
        let w = &game.world;
        if game.player.flying || !w.bed(center) || !w.clear_stem(center) {
            return None;
        }
        let first = Self::here(game)?;
        let target = center.center() + Vec3(0., 1.2, 0.);
        let turn = w.bed_turn(center)?;
        let front =
            [Cell(0, 0, 1), Cell(-1, 0, 0), Cell(0, 0, -1), Cell(1, 0, 0)][turn as usize].base();
        // The blooms face the gardener who placed the plan. Prefer this
        // view, with a fallback for beds built along a wall or a cliff.
        let seek = |face: bool| {
            search(w, first, center, 45, false, |p| {
                let eye = feet(p) + Vec3(0., EYE, 0.);
                let delta = target - eye;
                let horizontal = delta.0.hypot(delta.2);
                if !(2.35..=4.25).contains(&horizontal)
                    || !(-2.55..=0.55).contains(&delta.1)
                    || (face
                        && (delta.1 > -0.15
                            || delta.0 * front.0 + delta.2 * front.2 > -0.84 * horizontal))
                {
                    return false;
                }
                DIAGONAL.into_iter().all(|d| {
                    let edge = target + d.base() * 0.35 - Vec3(0., 0.45, 0.);
                    cast(w, eye, edge - eye, 1.).is_none()
                })
            })
        };
        let path = seek(true).or_else(|| seek(false))?;
        Some(Self::new(target, game.objective(), path, false))
    }

    /// A lookout is a clear vantage point, never the animal's cell.
    pub fn photograph(game: &Game, animal: crate::wildlife::Habitat) -> Option<Self> {
        if game.player.flying {
            return None;
        }
        let first = Self::here(game)?;
        let target = animal.center(game.hour);
        let path = search(&game.world, first, target.cell(), 154, false, |p| {
            animal.lookout(&game.world, feet(p) + Vec3(0., EYE, 0.))
        })?;
        Some(Self::new(target, game.objective(), path, false))
    }

    pub fn steps(&self) -> &[Cell] {
        &self.path
    }

    pub fn plan(game: &Game) -> Option<Self> {
        let goal = game.objective();
        let mut skipped = Vec::new();
        // Consult a few alternatives if a deposit is cut off by a cliff or
        // the player has enclosed a marker. Bound the work per request.
        for _ in 0..12 {
            let target = game.waypoint_except(&skipped)?;
            if let Some(path) = route(game, target, goal == Objective::Tower) {
                return Some(Self::new(target, goal, path, false));
            }
            skipped.push(target.cell());
        }
        None
    }

    pub fn current(&self) -> Option<Cell> {
        self.path.get(self.cursor).copied()
    }

    pub fn completed(&self) -> usize {
        self.cursor
    }

    pub fn walk(&self) -> Walk {
        self.walk
    }

    pub fn toggle_walk(&mut self) {
        self.since_step = 0.;
        self.walk = if self.at_end() || self.walk == Walk::Following {
            Walk::Manual
        } else {
            Walk::Following
        };
    }

    pub fn at_end(&self) -> bool {
        self.cursor == self.path.len()
    }

    // Player movement is always voluntary. Express the desired walking
    // direction in camera space and use the normal, collision-tested input.
    pub fn steer(&mut self, game: &mut Game, dt: f32, input: &mut Input, reduced: bool) {
        let player = &mut game.player;
        let origin = player.feet;
        let previous = self.cursor;
        while let Some(&node) = self.path.get(self.cursor) {
            let d = feet(node) - origin;
            let margin = if self.cursor + 1 == self.path.len() {
                0.065
            } else {
                0.23
            };
            if d.0.hypot(d.2) > margin || d.1.abs() > 0.65 {
                break;
            }
            self.cursor += 1;
        }
        // A fresh movement, jump or tool input takes priority. Give up if a
        // changed landscape prevents reaching even one new cell for 2 seconds.
        if self.at_end()
            || input.forward != 0.
            || input.right != 0.
            || input.jump
            || input.descend
            || input.mine
        {
            self.walk = Walk::Manual;
        } else if self.walk == Walk::Following {
            self.since_step = if self.cursor != previous {
                0.
            } else {
                self.since_step + dt
            };
            if self.since_step >= 2. {
                self.walk = Walk::Blocked;
            } else {
                input.forward = 1.;
                input.sprint = false;
            }
        }
        if self.pin && self.at_end() {
            input.forward = 0.;
            input.right = 0.;
            return;
        }
        let waypoint = self.path.get(self.cursor).copied();
        let aim = if let Some(&node) = self.path.get(self.cursor + 3) {
            feet(node) + Vec3(0., EYE - 0.56, 0.)
        } else {
            self.target
        };
        let d = aim - player.eye();
        let turn = d.0.atan2(-d.2) - player.yaw;
        let pitch = d.1.atan2(d.0.hypot(d.2)).clamp(-1.43, 1.36);
        let pitch = if self.pin {
            pitch.clamp(-0.42, 0.3)
        } else {
            pitch
        };
        let blend = if reduced { 1. } else { 1. - (-15. * dt).exp() };
        player.look(
            turn.sin().atan2(turn.cos()) * blend,
            (pitch - player.pitch) * blend,
        );

        let intent = input.forward.clamp(0., 1.);
        input.forward = 0.;
        input.right = 0.;
        if let Some(node) = waypoint
            && intent > 0.
        {
            let to = feet(node) - origin;
            let dist = to.0.hypot(to.2).max(0.0001);
            let speed = if player.swimming { 3.1 } else { 4.6 };
            let limit = speed * if input.sprint { 1.5 } else { 1. };
            let gain = intent.min(dist / (limit * (dt + 0.035))) / dist;
            let (s, c) = player.yaw.sin_cos();
            input.forward = (to.0 * s - to.2 * c) * gain;
            input.right = (to.0 * c + to.2 * s) * gain;
            if player.swimming && node.1 >= SEA {
                input.jump = true;
            }
        }
    }
}
