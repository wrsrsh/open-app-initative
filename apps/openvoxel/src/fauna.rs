//! Articulated timber-block models in the same coordinates as the terrain.
//! Every instance carries a center, three half-edge vectors, RGB and glow.

use crate::{
    game::Game,
    math::Vec3 as V,
    wildlife::{Habitats, Species, phase},
};

mod flowers;

const X: V = V(1., 0., 0.);
const Y: V = V(0., 1., 0.);
const Z: V = V(0., 0., 1.);
const INK: u32 = 0x261d2d;
const IVORY: u32 = 0xffefd0;
const WHITE: u32 = 0xfffcf0;
const GOLD: u32 = 0xffb32c;

#[derive(Clone, Copy)]
struct Pose {
    at: V,
    x: V,
    y: V,
    z: V,
}
impl Pose {
    fn new(at: V) -> Self {
        Self {
            at,
            x: X,
            y: Y,
            z: Z,
        }
    }
    fn point(&self, p: V) -> V {
        self.at + self.x * p.0 + self.y * p.1 + self.z * p.2
    }
    fn shift(mut self, p: V) -> Self {
        self.at = self.point(p);
        self
    }
    fn yaw(mut self, a: f32) -> Self {
        let (s, c) = a.sin_cos();
        (self.x, self.z) = (self.x * c - self.z * s, self.z * c + self.x * s);
        self
    }
    fn pitch(mut self, a: f32) -> Self {
        let (s, c) = a.sin_cos();
        (self.y, self.z) = (self.y * c + self.z * s, self.z * c - self.y * s);
        self
    }
    fn roll(mut self, a: f32) -> Self {
        let (s, c) = a.sin_cos();
        (self.x, self.y) = (self.x * c + self.y * s, self.y * c - self.x * s);
        self
    }
}
struct Model<'a>(&'a mut Vec<f32>);
impl Model<'_> {
    fn block(&mut self, pose: Pose, at: V, size: V, color: u32) {
        self.light(pose, at, size, color, 0.);
    }
    fn light(&mut self, pose: Pose, at: V, size: V, color: u32, glow: f32) {
        let channel = |n: u32| ((color >> n) & 255) as f32 / 255.;
        for (v, a) in [
            (pose.point(at), channel(16)),
            (pose.x * (size.0 * 0.5), channel(8)),
            (pose.y * (size.1 * 0.5), channel(0)),
            (pose.z * (size.2 * 0.5), glow),
        ] {
            self.0.extend([v.0, v.1, v.2, a]);
        }
    }
}

fn moth(m: &mut Model, pose: Pose, t: f32) {
    let p = pose.roll(0.12 * (4. * t).sin()).pitch(-0.13);
    m.block(p, V(0., 0., 0.), V(0.16, 0.52, 0.17), INK);
    m.light(p, V(0., -0.16, 0.084), V(0.128, 0.10, 0.03), GOLD, 0.7);
    m.block(p, V(0., 0.23, 0.02), V(0.26, 0.19, 0.23), 0x673546);
    // A phone shutter can catch the fastest part of a wing stroke.
    // Keep both wing markings visible at either end of the flap.
    let flap = 0.545 + 0.515 * (t * 41.).sin();
    for s in [-1., 1.] {
        let antenna = p.shift(V(0.06 * s, 0.27, 0.03)).roll(-0.48 * s);
        m.block(antenna, V(0., 0.12, 0.), V(0.028, 0.26, 0.03), INK);
        m.light(
            antenna,
            V(0., 0.25, 0.),
            V(0.068, 0.057, 0.062),
            0xffca47,
            0.46,
        );
        m.light(
            p,
            V(0.085 * s, 0.24, 0.147),
            V(0.062, 0.082, 0.03),
            0xffec7f,
            0.85,
        );
        let wing = p
            .shift(V(0.066 * s, 0.02, -0.02))
            .yaw(flap * s)
            .roll(0.12 * s);
        m.block(wing, V(0.31 * s, 0.11, 0.), V(0.63, 0.37, 0.052), 0x852e26);
        m.block(wing, V(0.41 * s, 0.29, 0.), V(0.45, 0.19, 0.048), 0xc4481b);
        m.light(
            wing,
            V(0.32 * s, 0.15, 0.),
            V(0.48, 0.235, 0.063),
            0xff9325,
            0.3,
        );
        m.light(
            wing,
            V(0.52 * s, 0.32, 0.),
            V(0.16, 0.14, 0.07),
            0xffce51,
            0.46,
        );
        m.light(
            wing,
            V(0.17 * s, 0.09, 0.),
            V(0.24, 0.15, 0.08),
            0xffed90,
            0.8,
        );
        m.block(wing, V(0.45 * s, 0.105, 0.), V(0.10, 0.10, 0.088), INK);
        m.block(wing, V(0.245 * s, -0.19, 0.), V(0.39, 0.25, 0.05), 0xae3733);
        m.light(
            wing,
            V(0.21 * s, -0.15, 0.),
            V(0.29, 0.16, 0.076),
            0xff782a,
            0.36,
        );
        m.light(
            wing,
            V(0.34 * s, -0.24, 0.),
            V(0.08, 0.082, 0.082),
            IVORY,
            0.5,
        );
    }
}

// A short mirrored wake follows the duck's figure-eight swim.
fn teal(m: &mut Model, pose: Pose, water: f32, t: f32) {
    let body = pose.pitch(0.045 * (4. * t).sin());
    m.block(body, V(0., -0.19, -0.04), V(0.68, 0.49, 1.02), 0xb0836a);
    m.block(body, V(0., -0.23, 0.28), V(0.63, 0.34, 0.57), 0xf8e2c4);
    m.block(body, V(0., -0.02, 0.25), V(0.49, 0.15, 0.53), 0x86372b);
    m.block(body, V(0., 0.05, 0.29), V(0.39, 0.16, 0.39), IVORY);
    m.block(
        body.pitch(0.29),
        V(0., -0.04, -0.55),
        V(0.41, 0.15, 0.34),
        INK,
    );
    let dip = ((t * 2.).cos().max(0.)).powi(10);
    let neck = body
        .shift(V(0., 0.12, 0.28))
        .yaw(0.36 * (t * 3.).sin())
        .pitch(0.85 * dip - 0.08);
    m.block(neck, V(0., 0.16, 0.01), V(0.50, 0.47, 0.48), 0x086e6d);
    m.block(neck, V(0., 0.375, 0.), V(0.40, 0.09, 0.41), 0x0c9985);
    m.block(neck, V(0., 0.135, 0.305), V(0.375, 0.09, 0.26), GOLD);
    m.block(neck, V(0., 0.087, 0.319), V(0.35, 0.064, 0.215), 0xe9731a);
    m.block(neck, V(0., 0.14, 0.439), V(0.105, 0.064, 0.029), 0x71413a);
    for s in [-1., 1.] {
        m.block(
            body,
            V(0.335 * s, -0.109, -0.075),
            V(0.14, 0.27, 0.67),
            0x684f58,
        );
        m.block(
            body,
            V(0.408 * s, -0.134, -0.17),
            V(0.02, 0.18, 0.31),
            0x3066b1,
        );
        m.block(
            body,
            V(0.408 * s, -0.152, 0.025),
            V(0.03, 0.126, 0.061),
            WHITE,
        );
        m.block(neck, V(0.2 * s, 0.196, 0.214), V(0.129, 0.117, 0.099), INK);
        m.light(
            neck,
            V(0.184 * s, 0.219, 0.266),
            V(0.034, 0.044, 0.014),
            WHITE,
            0.32,
        );
        m.block(
            neck,
            V(0.241 * s, 0.252, -0.003),
            V(0.033, 0.065, 0.34),
            0x32ccac,
        );
        let ripple = Pose::new(V(pose.at.0, water + 0.016, pose.at.2));
        let arc = 0.49 + 0.055 * (t * 7.).sin();
        m.light(
            ripple,
            V(arc * s, 0., -0.08),
            V(0.032, 0.014, 0.48),
            0xb2f7e5,
            0.27,
        );
    }
}

fn fox(m: &mut Model, pose: Pose, t: f32) {
    let ginger = 0xcc451d;
    let rust = 0x9f2c23;
    let flame = 0xee681e;
    // Off-center paws put the fox's weight forward as it sniffs the air.
    for side in [-1., 1.] {
        for end in [-1., 1.] {
            let leg = pose.shift(V(0.176 * side, -0.32, end * 0.319 + side * 0.034));
            m.block(leg, V(0., 0.02, 0.), V(0.188, 0.307, 0.199), ginger);
            m.block(leg, V(0., -0.15, 0.), V(0.138, 0.238, 0.165), INK);
            m.block(leg, V(0., -0.253, 0.039), V(0.151, 0.094, 0.218), INK);
        }
    }
    let body = pose.shift(V(0., 0.013 * (t * 4.).sin(), 0.));
    m.block(body, V(0., -0.023, -0.025), V(0.555, 0.52, 1.045), ginger);
    m.block(body, V(0., -0.174, 0.258), V(0.57, 0.213, 0.505), IVORY);
    m.block(body, V(0., -0.01, 0.372), V(0.49, 0.47, 0.354), IVORY);
    m.block(body, V(0., -0.176, 0.558), V(0.264, 0.128, 0.043), WHITE);
    m.block(body, V(0., 0.205, -0.164), V(0.4, 0.135, 0.656), flame);
    // The brush swings from the hip. Segments turn up at the tip.
    let brush = body
        .shift(V(0., -0.015, -0.434))
        .yaw(-0.78 + 0.25 * (t * 3.).sin())
        .pitch(0.12 + 0.14 * (t * 5.).sin());
    m.block(brush, V(0., 0., -0.203), V(0.195, 0.195, 0.45), rust);
    m.block(brush, V(0., 0., -0.392), V(0.265, 0.273, 0.398), flame);
    let tip = brush.shift(V(0., 0., -0.544)).pitch(0.57);
    m.block(tip, V(0., 0., -0.075), V(0.265, 0.27, 0.201), IVORY);
    m.block(tip, V(0., 0., -0.195), V(0.17, 0.17, 0.117), WHITE);
    let sniff = (t * 10.).cos().max(0.).powi(4);
    let face = body
        .shift(V(0., 0.313, 0.37))
        .yaw(0.353 + 0.112 * (t * 2.).cos())
        .pitch(-0.14 * sniff)
        .roll(0.049 * (t * 2.).sin());
    m.block(face, V(0., 0.091, 0.), V(0.637, 0.446, 0.557), flame);
    m.block(face, V(0., -0.091, 0.024), V(0.702, 0.184, 0.542), IVORY);
    m.block(face, V(0., -0.073, 0.29), V(0.344, 0.171, 0.345), WHITE);
    m.block(face, V(0., 0.013, 0.315), V(0.216, 0.141, 0.204), ginger);
    m.block(face, V(0., -0.015, 0.465), V(0.129, 0.104, 0.096), INK);
    let blink = (t * 3.).cos() > 0.982;
    for s in [-1., 1.] {
        let ear = face
            .shift(V(0.217 * s, 0.299, 0.))
            .roll(-s * (0.273 + 0.105 * (t * 6. + s).sin()));
        m.block(ear, V(0., 0.069, 0.), V(0.186, 0.23, 0.179), rust);
        m.block(ear, V(0.026 * s, 0.216, 0.), V(0.117, 0.112, 0.115), INK);
        m.block(ear, V(0., 0.084, 0.102), V(0.091, 0.133, 0.031), 0xffb395);
        m.block(
            face,
            V(0.282 * s, 0.002, 0.224),
            V(0.134, 0.148, 0.169),
            IVORY,
        );
        m.block(
            face,
            V(0.192 * s, 0.083, 0.283),
            V(0.087, if blink { 0.028 } else { 0.105 }, 0.027),
            INK,
        );
        if !blink {
            m.light(
                face,
                V(0.177 * s, 0.111, 0.3),
                V(0.027, 0.031, 0.012),
                WHITE,
                0.45,
            );
        }
    }
}

fn owl(m: &mut Model, pose: Pose, t: f32, tilt: f32) {
    let denim = 0x374071;
    let iris = 0x726ab1;
    let light = 0xa4a7cc;
    m.block(pose, V(0., -0.272, -0.02), V(0.713, 0.763, 0.621), denim);
    m.block(pose, V(0., -0.239, 0.153), V(0.672, 0.608, 0.494), light);
    m.block(pose, V(0., -0.256, 0.305), V(0.525, 0.451, 0.231), IVORY);
    m.block(
        pose.pitch(0.43),
        V(0., -0.491, -0.243),
        V(0.48, 0.257, 0.334),
        denim,
    );
    for s in [-1., 1.] {
        for j in 0..3 {
            m.block(
                pose,
                V((0.124 + j as f32 * 0.045) * s, -0.688, 0.237),
                V(0.044, 0.104, 0.241),
                GOLD,
            );
        }
        for j in 0..2 {
            m.block(
                pose,
                V(
                    (0.115 + j as f32 * 0.032) * s,
                    -0.14 - 0.161 * j as f32,
                    0.419,
                ),
                V(0.108, 0.061, 0.028),
                0xb7948c,
            );
        }
        let wing = pose
            .shift(V(0.352 * s, -0.019, -0.091))
            .roll((0.221 + 0.109 * (t * 5.).sin()) * s)
            .pitch(0.31);
        m.block(wing, V(0., -0.16, 0.), V(0.228, 0.476, 0.538), denim);
        m.block(wing, V(0., -0.395, 0.), V(0.155, 0.249, 0.427), iris);
        m.block(wing, V(0., -0.5, 0.), V(0.125, 0.166, 0.312), light);
    }
    // Rotate the entire facial disk downwards when a walker looks up.
    let head = pose
        .shift(V(0., 0.35, 0.116 + 0.36 * tilt.max(0.)))
        .pitch(tilt + 0.041 * (t * 4.).sin())
        .yaw(0.181 * (t * 2.).sin())
        .roll(0.119 * (t * 3.).sin());
    m.block(head, V(0., 0.041, 0.), V(0.983, 0.601, 0.69), denim);
    m.block(head, V(0., 0.291, -0.019), V(0.757, 0.158, 0.596), iris);
    m.block(head, V(0., -0.021, 0.211), V(0.961, 0.46, 0.331), light);
    let blink = (t * 4.).sin() > 0.997;
    for s in [-1., 1.] {
        let tuft = head.shift(V(0.384 * s, 0.28, 0.)).roll(-0.501 * s);
        m.block(tuft, V(0., 0.093, 0.), V(0.148, 0.342, 0.227), denim);
        m.block(tuft, V(0.015 * s, 0.211, 0.), V(0.106, 0.174, 0.153), iris);
        m.block(
            head,
            V(0.236 * s, 0.011, 0.354),
            V(0.429, 0.446, 0.08),
            IVORY,
        );
        m.block(
            head,
            V(0.236 * s, 0.011, 0.371),
            V(0.357, 0.529, 0.05),
            IVORY,
        );
        m.block(
            head,
            V(0.211 * s, 0.022, 0.395),
            V(0.262, if blink { 0.042 } else { 0.308 }, 0.058),
            INK,
        );
        m.block(
            head,
            V(0.211 * s, 0.022, 0.4),
            V(0.319, if blink { 0.042 } else { 0.218 }, 0.056),
            INK,
        );
        if !blink {
            m.light(
                head,
                V(0.211 * s, 0.022, 0.429),
                V(0.224, 0.226, 0.04),
                GOLD,
                0.41,
            );
            m.light(
                head,
                V(0.211 * s, 0.022, 0.439),
                V(0.25, 0.153, 0.032),
                GOLD,
                0.41,
            );
            m.block(
                head,
                V(0.196 * s, 0.026, 0.464),
                V(0.139, 0.167, 0.026),
                INK,
            );
            m.light(
                head,
                V(0.174 * s, 0.072, 0.485),
                V(0.053, 0.053, 0.017),
                WHITE,
                0.61,
            );
        }
    }
    m.block(head, V(0., -0.099, 0.445), V(0.123, 0.138, 0.205), GOLD);
    m.block(head, V(0., -0.185, 0.469), V(0.088, 0.098, 0.123), 0xe47627);
}

// Negative glow marks a single translucent contact patch. Its soft edge
// stays inside the block under the animal, including narrow owl perches.
fn contact(m: &mut Model, pose: Pose, length: f32) {
    m.light(
        pose,
        V(0., 0.005, 0.),
        V(0.78, 0.002, length),
        0x131430,
        -0.47,
    );
}

// A full journal brings fireflies out at dusk. They follow the moth's
// chosen lantern if the player changes the lights near camp.
fn fireflies(m: &mut Model, game: &Game, anchor: V, t: f32) {
    use crate::material::AIR;
    let dark = ((game.hour - 12.).abs() - 5.6).clamp(0., 1.);
    if dark == 0. || game.observed() != 15 {
        return;
    }
    for i in 0..36 {
        let seed = i as f32 * 2.3999631;
        let a = t * (1. + (i % 3) as f32) + seed;
        let r = 2.8 + 2.1 * (seed * 2.).cos();
        let spark = (t * 7. + seed).sin();
        let at = anchor
            + V(
                r * a.cos(),
                -0.21 + 0.82 * (a * 3. + seed).sin() + 0.22 * spark,
                r * a.sin(),
            );
        if game.world.get(at.cell()) == AIR {
            // Limit angular size when a spark passes close to the lens.
            let distance = (at - game.player.eye()).length_sq().sqrt();
            let size = dark * (0.054 + 0.029 * spark).min(distance * 0.015);
            let p = Pose::new(at).roll(seed + t);
            m.light(
                p,
                V::default(),
                V(size, size, size),
                if i % 3 == 0 { 0xbdff89 } else { 0xffe054 },
                1.,
            );
        }
    }
}

pub fn draw(game: &Game, animals: Habitats, stream: &mut Vec<f32>) {
    let eye = game.player.eye();
    let t = phase(game.hour);
    stream.clear();
    stream.push(0.);
    let mut m = Model(stream);
    for animal in animals.into_iter().flatten() {
        let center = animal.center(game.hour);
        let at = Pose::new(center);
        let d = eye - center;
        if d.length_sq() > 90. * 90. {
            continue;
        }
        let facing = at.yaw(d.0.atan2(d.2));
        match animal.species {
            Species::Moth => {
                moth(&mut m, facing, t);
                fireflies(&mut m, game, animal.base, t);
            }
            Species::Teal => {
                let yaw = (0.52 * t.cos()).atan2(0.44 * (2. * t).cos());
                teal(&mut m, at.yaw(yaw), animal.base.1, t);
            }
            Species::Fox => {
                let body = facing.yaw(-0.72);
                contact(&mut m, body.shift(V(0., -0.62, 0.)), 1.12);
                fox(&mut m, body, t);
            }
            Species::Owl => {
                contact(
                    &mut m,
                    Pose::new(animal.base).shift(V(0., 0., -0.065)),
                    0.575,
                );
                let tilt = (-d.1).atan2(d.0.hypot(d.2)).clamp(-0.25, 0.74);
                owl(&mut m, facing, t, tilt);
            }
        }
    }
    flowers::draw(game, &mut m, t);
    stream[0] = (stream.len() / 16) as f32;
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::wildlife::{Note, habitats};

    #[test]
    fn models_stay_inside_clearings_and_light_up_only_at_night() {
        let mut game = Game::new(7031, false);
        let sites = habitats(&game.world);
        let mut stream = vec![];
        for i in 0..64 {
            game.hour = i as f32 * (12. / 32.) / 64.;
            for (id, spot) in sites.into_iter().enumerate() {
                let mut single = [None; 4];
                single[id] = spot;
                draw(&game, single, &mut stream);
                let n = stream[0] as usize;
                assert!((24..=64).contains(&n));
                assert_eq!(stream.len(), 1 + 16 * n);
                let base = spot.unwrap().base;
                for instance in stream[1..].as_chunks::<16>().0 {
                    for k in [3, 7, 11, 15] {
                        assert!((0.0..=1.).contains(&instance[k].abs()));
                    }
                    let xyz = |offset: usize| {
                        V(instance[offset], instance[offset + 1], instance[offset + 2])
                    };
                    let origin = xyz(0) - base;
                    for i in 0..8 {
                        let sign = |bit| if i & bit == 0 { 1. } else { -1. };
                        let p = origin + xyz(4) * sign(1) + xyz(8) * sign(2) + xyz(12) * sign(4);
                        // Duck hull is allowed to sit just under the water.
                        let floor = if id == 1 { -0.19 } else { -0.001 };
                        assert!(
                            p.0.abs() <= 1.5 && p.2.abs() <= 1.5 && (floor..=2.).contains(&p.1),
                            "species {id} corner {p:?}"
                        );
                    }
                }
            }
        }
        for (hour, expect) in [(12., false), (20., true), (4., true), (8., false)] {
            game.hour = hour;
            game.notes = [None; 4];
            draw(&game, sites, &mut stream);
            let count = stream.len();
            game.notes = [Some(Note {
                day: 1,
                minute: 0,
                sky: 0,
            }); 4];
            draw(&game, sites, &mut stream);
            assert_eq!(stream.len() > count, expect);
        }
    }
}
