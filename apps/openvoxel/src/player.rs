use crate::{material::*, math::*, terrain::*};

pub const EYE: f32 = 1.60;
const BODY: f32 = 1.82;
const RADIUS: f32 = 0.30;
const MARGIN: f32 = 0.0001;
const MIN_PITCH: f32 = -1.53;
const MAX_PITCH: f32 = 1.53;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Hit {
    pub cell: Cell,
    pub face: Cell,
    pub block: Block,
}

#[derive(Clone, Copy, Default)]
pub struct Input {
    pub forward: f32,
    pub right: f32,
    pub jump: bool,
    pub descend: bool,
    pub sprint: bool,
    pub mine: bool,
}

#[derive(Clone)]
pub struct Player {
    pub feet: Vec3,
    pub speed: Vec3,
    pub yaw: f32,
    pub pitch: f32,
    pub grounded: bool,
    pub swimming: bool,
    pub flying: bool,
    coyote: f32,
    buffered: f32,
    pressing_jump: bool,
}

impl Default for Player {
    fn default() -> Self {
        Self {
            feet: HOME,
            speed: Vec3::default(),
            yaw: -0.07,
            pitch: -0.108,
            grounded: false,
            swimming: false,
            flying: false,
            coyote: 0.,
            buffered: 0.,
            pressing_jump: false,
        }
    }
}

impl Player {
    pub fn eye(&self) -> Vec3 {
        self.feet + Vec3(0., EYE, 0.)
    }
    pub fn aim(&self) -> Vec3 {
        let (s, c) = self.yaw.sin_cos();
        let (v, u) = self.pitch.sin_cos();
        Vec3(s * u, v, -c * u)
    }
    pub fn look(&mut self, yaw: f32, pitch: f32) {
        self.yaw = (self.yaw + yaw).rem_euclid(std::f32::consts::TAU);
        self.pitch = (self.pitch + pitch).clamp(MIN_PITCH, MAX_PITCH);
    }
    pub fn intersects(&self, c: Cell) -> bool {
        let Cell(x, y, z) = c;
        let (a, b) = bounds(self.feet);
        x >= a.0 && x <= b.0 && y >= a.1 && y <= b.1 && z >= a.2 && z <= b.2
    }
    pub fn move_to(&mut self, p: Vec3) {
        self.feet = p;
        self.speed = Vec3::default();
        self.grounded = false;
        self.swimming = false;
        self.buffered = 0.;
        self.coyote = 0.;
    }
    pub fn tick(&mut self, world: &World, dt: f32, input: Input) {
        let was_wet = self.swimming;
        self.swimming = !self.flying && world.get((self.feet + Vec3(0., 0.62, 0.)).cell()) == WATER;
        let wet = self.swimming;
        let (s, c) = self.yaw.sin_cos();
        let magnitude = input.forward.hypot(input.right).max(1.);
        let walk = if self.flying {
            10.
        } else if wet {
            3.1
        } else {
            4.6
        };
        let scale = walk * if input.sprint { 1.5 } else { 1. } / magnitude;
        let gain = if self.grounded || wet || self.flying {
            21.
        } else {
            7.
        };
        let t = 1. - (-gain * dt).exp();
        self.speed.0 = mix(
            self.speed.0,
            (s * input.forward + c * input.right) * scale,
            t,
        );
        self.speed.2 = mix(
            self.speed.2,
            (s * input.right - c * input.forward) * scale,
            t,
        );
        if input.jump && !self.pressing_jump {
            self.buffered = 0.14;
        }
        self.pressing_jump = input.jump;
        if self.grounded {
            self.coyote = 0.11;
        }
        if self.flying {
            self.speed.1 = mix(
                self.speed.1,
                (input.jump as i32 - input.descend as i32) as f32 * 8.,
                t,
            );
        } else if wet {
            // Surface swimming, with a deliberate dive control and a kick out onto shore.
            let target = if input.jump {
                5.0
            } else if input.descend {
                -4.0
            } else {
                ((SEA as f32 - 1.10 - self.feet.1) * 3.5).clamp(-1.2, 2.2)
            };
            self.speed.1 = mix(self.speed.1, target, t);
        } else {
            if (self.buffered > 0. && self.coyote > 0.) || (was_wet && input.jump) {
                self.speed.1 = 8.;
                self.coyote = 0.;
                self.buffered = 0.;
            }
            self.speed.1 = (self.speed.1 - 22. * dt).max(-28.);
        }
        self.coyote -= dt;
        self.buffered -= dt;
        let can_step =
            (self.grounded || was_wet) && !input.descend && self.speed.1 <= 0. && !self.flying;
        if !self.advance(world, Vec3(self.speed.0 * dt, 0., 0.), can_step) {
            self.speed.0 = 0.;
        }
        if !self.advance(world, Vec3(0., 0., self.speed.2 * dt), can_step) {
            self.speed.2 = 0.;
        }
        self.grounded = false;
        if !self.advance(world, Vec3(0., self.speed.1 * dt, 0.), false) {
            self.grounded = self.speed.1 < 0.;
            self.speed.1 = 0.;
        }
    }
    fn advance(&mut self, world: &World, d: Vec3, step: bool) -> bool {
        let target = self.feet + d;
        if !blocked(world, target) {
            self.feet = target;
            return true;
        }
        if step
            && !blocked(world, self.feet + Vec3(0., 1., 0.))
            && !blocked(world, target + Vec3(0., 1., 0.))
        {
            self.feet = target + Vec3(0., 1., 0.);
            return true;
        }
        // Clip motion at voxel faces. Repeatedly rounding down introduces a visible hover.
        let mut a = 0.;
        let mut b = 1.;
        for _ in 0..8 {
            let m = (a + b) * 0.5;
            if blocked(world, self.feet + d * m) {
                b = m;
            } else {
                a = m;
            }
        }
        self.feet = self.feet + d * a;
        false
    }
}

fn bounds(p: Vec3) -> (Cell, Cell) {
    (
        (p + Vec3(-RADIUS, MARGIN, -RADIUS)).cell(),
        (p + Vec3(RADIUS, BODY - MARGIN, RADIUS)).cell(),
    )
}

pub fn blocked(world: &World, p: Vec3) -> bool {
    let (a, b) = bounds(p);
    if a.0 < 0 || a.2 < 0 || b.0 >= WIDTH || b.2 >= WIDTH || a.1 < 0 || b.1 >= HEIGHT + 12 {
        return true;
    }
    for x in a.0..=b.0 {
        for y in a.1..=b.1 {
            for z in a.2..=b.2 {
                if solid(world.get(Cell(x, y, z))) {
                    return true;
                }
            }
        }
    }
    false
}

/// March exactly between successive grid planes. Axis-aligned and negative
/// directions, including a start on a boundary, use the same traversal.
pub fn cast(world: &World, p: Vec3, dir: Vec3, reach: f32) -> Option<Hit> {
    let mut c = p.cell();
    let mut step = [Cell::default(); 3];
    let mut next = [f32::INFINITY; 3];
    let mut delta = next;
    for (i, &v) in dir.array().iter().enumerate() {
        if v.abs() < 0.000001 {
            continue;
        }
        let sign = if v < 0. { -1 } else { 1 };
        step[i] = [Cell(1, 0, 0), Cell(0, 1, 0), Cell(0, 0, 1)][i] * sign;
        let edge = c.base().array()[i] + if sign > 0 { 1. } else { 0. };
        next[i] = (edge - p.array()[i]) / v;
        delta[i] = 1. / v.abs();
    }
    loop {
        let mut axis = if next[0] <= next[1] { 0 } else { 1 };
        if next[2] < next[axis] {
            axis = 2;
        }
        if next[axis] > reach {
            return None;
        }
        c = c + step[axis];
        let block = world.get(c);
        if solid(block) {
            return Some(Hit {
                cell: c,
                face: step[axis] * -1,
                block,
            });
        }
        next[axis] += delta[axis];
    }
}
