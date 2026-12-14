//! Find the next objective using the same cells and sight lines as mining.
//! Runs on a request from the player rather than during ordinary frame updates.

use crate::{game::Game, material::*, math::*, player::cast, terrain::*};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u8)]
pub enum Objective {
    FreeBuild,
    Amber,
    Sand,
    Workshop,
    Tower,
    Complete,
}

impl Game {
    pub fn objective(&self) -> Objective {
        if self.signals == 7 {
            Objective::Complete
        } else if self.creative {
            Objective::FreeBuild
        } else if self.inventory[LENS as usize] != 0 {
            Objective::Tower
        } else if self.inventory[AMBER as usize] < 2 {
            Objective::Amber
        } else if self.inventory[SAND as usize] < 2 {
            Objective::Sand
        } else {
            Objective::Workshop
        }
    }

    /// The nearest candidate marker, before checking for walkable routes.
    /// Guidance still uses the ordinary motion, gathering and crafting rules.
    pub fn waypoint(&self) -> Option<Vec3> {
        self.waypoint_except(&[])
    }

    pub(crate) fn waypoint_except(&self, skipped: &[Cell]) -> Option<Vec3> {
        match self.objective() {
            Objective::Amber => self.locate(AMBER, skipped),
            Objective::Sand => self.locate(SAND, skipped),
            Objective::Tower => self
                .world
                .sites
                .iter()
                .enumerate()
                .filter(|(i, c)| self.signals & (1 << i) == 0 && !skipped.contains(c))
                .map(|(_, cell)| cell.center())
                .min_by(|a, b| {
                    let distance = |p: Vec3| (p - self.player.eye()).length_sq();
                    distance(*a).total_cmp(&distance(*b))
                }),
            _ => None,
        }
    }

    fn locate(&self, resource: Block, skipped: &[Cell]) -> Option<Vec3> {
        let eye = self.player.eye();
        let Cell(cx, _, cz) = eye.cell();
        let mut best = f32::INFINITY;
        let mut destination = None;
        // Scan expanding squares. Once every remaining column is farther than
        // our best score, neither height nor visibility could improve it.
        for radius in 0..WIDTH {
            if radius as f32 > best + 1.0 {
                break;
            }
            let mut probe = |x: i32, z: i32| {
                if !(0..WIDTH).contains(&x) || !(0..WIDTH).contains(&z) {
                    return;
                }
                let y = self.world.top(x, z);
                let c = Cell(x, y, z);
                // Some amber deposits can sit on the crowns of old trees.
                // Keep the ground guide on deposits with a solid base.
                if self.world.get(c) != resource
                    || skipped.contains(&c)
                    || matches!(
                        self.world.get(c + Cell(0, -1, 0)),
                        AIR | NEEDLES | MAPLE | FIR
                    )
                {
                    return;
                }
                // Aiming just below the upper face lets players pick a patch
                // of sand on a level beach without hitting its neighbor.
                let point = c.center() + Vec3(0., if resource == SAND { 0.44 } else { 0. }, 0.);
                let delta = point - eye;
                let distance = delta.length_sq().sqrt();
                let mut score = distance;
                if y < SEA - 1 {
                    score += 8.;
                }
                if score >= best || distance < 0.01 {
                    return;
                }
                let visible = cast(&self.world, eye, delta * (1. / distance), distance + 0.1)
                    .is_some_and(|hit| hit.cell == c);
                if !visible {
                    score += 12.;
                }
                if score < best {
                    best = score;
                    destination = Some(point);
                }
            };
            for dx in -radius..=radius {
                probe(cx + dx, cz - radius);
                if radius > 0 {
                    probe(cx + dx, cz + radius);
                }
            }
            for dz in (1 - radius)..radius {
                probe(cx - radius, cz + dz);
                probe(cx + radius, cz + dz);
            }
        }
        destination
    }
}
