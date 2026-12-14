//! Three flowers, each with a distinct silhouette through the weather cycle.
//! Static scenery and the insects share the articulated wildlife draw.
use super::{GOLD, INK, IVORY, Model, Pose, V};
use crate::{
    game::Game,
    garden::{Flower, Plant, Stage},
    material::AIR,
};
use std::f32::consts::{FRAC_PI_2, TAU};

const JADE: u32 = 0x207056;
const LEAF: u32 = 0x71bb51;

fn pot(m: &mut Model, base: Pose) {
    m.block(base, V(0., 0.085, 0.), V(0.80, 0.17, 0.80), 0x903f35);
    m.block(base, V(0., 0.176, 0.), V(0.90, 0.11, 0.90), 0xde7046);
    m.block(base, V(0., 0.243, 0.), V(0.91, 0.034, 0.91), 0xffbf54);
    m.block(base, V(0., 0.273, 0.), V(0.78, 0.04, 0.78), 0x5c3335);
    for i in 0..4 {
        let rim = base.yaw(i as f32 * FRAC_PI_2);
        m.block(rim, V(0., 0.28, 0.42), V(0.91, 0.045, 0.069), 0xb55534);
        m.block(rim, V(0.2, 0.297, 0.26), V(0.145, 0.03, 0.086), 0x855145);
    }
}

fn leaf(m: &mut Model, pose: Pose, long: f32, tint: u32, frost: bool) {
    m.block(
        pose,
        V(0., 0., long * 0.45),
        V(0.16, 0.052, long * 0.9),
        tint,
    );
    m.block(
        pose,
        V(0., 0.023, long * 0.52),
        V(0.034, 0.022, long * 0.92),
        if frost { 0xc3edff } else { 0xb4de67 },
    );
    m.block(
        pose,
        V(0., 0.005, long * 0.94),
        V(0.092, 0.04, long * 0.20),
        tint,
    );
}

fn poppy(m: &mut Model, head: Pose) {
    for i in 0..8 {
        let ring = head.yaw(i as f32 * TAU / 8.);
        let tip = ring.pitch(if i % 2 == 0 { -0.21 } else { -0.49 });
        m.block(tip, V(0., 0., 0.218), V(0.194, 0.095, 0.29), 0xd51e49);
        m.light(
            tip,
            V(0., 0.041, 0.27),
            V(0.18, 0.046, 0.178),
            if i % 2 == 0 { 0xff4942 } else { 0xff724a },
            0.21,
        );
        m.light(
            tip,
            V(0., 0.035, 0.365),
            V(0.115, 0.059, 0.044),
            0xff9661,
            0.3,
        );
    }
    m.block(head, V(0., 0.034, 0.), V(0.27, 0.14, 0.27), 0x601435);
    m.light(head, V(0., 0.123, 0.), V(0.19, 0.083, 0.19), GOLD, 0.52);
    for i in 0..4 {
        let p = head.yaw(i as f32 * FRAC_PI_2);
        m.light(
            p,
            V(0.065, 0.113, 0.14),
            V(0.054, 0.073, 0.055),
            0xffdf62,
            0.72,
        );
    }
}

fn bells(m: &mut Model, head: Pose, t: f32) {
    for i in 0..3 {
        let angle = i as f32 * TAU / 3.;
        let end = head.yaw(angle).shift(V(0., (i as f32 - 1.) * 0.16, 0.));
        m.block(end, V(0., 0.02, 0.122), V(0.05, 0.056, 0.275), JADE);
        let p = end
            .shift(V(0., 0.025, 0.254))
            .pitch(0.22 + 0.14 * (t * 5. + angle).sin());
        m.block(p, V(0., -0.06, 0.), V(0.042, 0.122, 0.041), LEAF);
        m.block(p, V(0., -0.134, 0.), V(0.145, 0.09, 0.145), 0x466fce);
        m.light(p, V(0., -0.212, 0.), V(0.19, 0.101, 0.19), 0x64cedd, 0.34);
        m.light(p, V(0., -0.279, 0.), V(0.235, 0.056, 0.235), 0xb8fcff, 0.4);
        m.light(p, V(0., -0.347, 0.), V(0.076, 0.11, 0.077), 0xffffbd, 0.81);
    }
    m.block(head, V(0., 0.099, 0.), V(0.062, 0.23, 0.063), JADE);
}

fn lily(m: &mut Model, head: Pose) {
    for i in 0..6 {
        let p = head.yaw(i as f32 * TAU / 6.);
        let inner = p.pitch(-0.91);
        m.block(inner, V(0., 0., 0.132), V(0.138, 0.087, 0.277), 0xe87126);
        m.light(
            inner,
            V(0., 0.048, 0.148),
            V(0.11, 0.032, 0.248),
            0xffce28,
            0.25,
        );
        let bent = inner.shift(V(0., 0.009, 0.246)).pitch(0.83);
        m.light(bent, V(0., 0., 0.09), V(0.144, 0.076, 0.19), 0xffce48, 0.2);
        m.block(bent, V(0., -0.009, 0.19), V(0.093, 0.075, 0.08), 0xff8239);
    }
    for i in 0..3 {
        let p = head.yaw(i as f32 * TAU / 3.).pitch(0.13);
        m.block(p, V(0., 0.16, 0.032), V(0.025, 0.336, 0.025), 0xffeca1);
        m.light(p, V(0., 0.339, 0.032), V(0.061, 0.07, 0.055), 0xf99523, 0.4);
    }
}

fn blossom(m: &mut Model, base: Pose, plant: Plant, t: f32, detail: bool) {
    let kind = plant.kind;
    let frost = plant.stage.snow();
    let ready = plant.stage.ready();
    let small = plant.stage == Stage::Sprout;
    let color = match kind {
        Flower::Poppy => 0xff4760,
        Flower::Bell => 0x68e8ff,
        Flower::Lily => 0xffbe27,
    };
    let height = if small {
        0.30
    } else if !ready {
        0.655
    } else if kind == Flower::Bell {
        1.08
    } else {
        0.92
    };
    let stem = base.shift(V(0., 0.29, 0.)).roll(0.031 * (t * 3.).sin());
    m.block(stem, V(0., height * 0.5, 0.), V(0.083, height, 0.082), JADE);
    let head = stem.shift(V(0., height, 0.));
    if !detail {
        m.light(head, V::default(), V(0.44, 0.30, 0.44), color, 0.32);
        return;
    }
    for i in 0..if small { 2 } else { 5 } {
        let leaf_pose = stem
            .shift(V(0., 0.055 + i as f32 * 0.081, 0.))
            .yaw(0.62 + i as f32 * 2.37)
            .pitch(-0.39 - i as f32 * 0.095);
        leaf(
            m,
            leaf_pose,
            if small { 0.25 } else { 0.365 },
            match kind {
                Flower::Bell => {
                    if i % 2 == 0 {
                        0x237473
                    } else {
                        0x38b19a
                    }
                }
                Flower::Poppy => {
                    if i % 2 == 0 {
                        JADE
                    } else {
                        LEAF
                    }
                }
                Flower::Lily => {
                    if i % 2 == 0 {
                        0x43752f
                    } else {
                        0xa7b735
                    }
                }
            },
            frost,
        );
    }
    if ready {
        match kind {
            Flower::Poppy => poppy(m, head.pitch(0.75)),
            Flower::Bell => bells(m, head.yaw(0.39), t),
            Flower::Lily => lily(m, head.pitch(0.48)),
        }
    } else if small {
        m.light(head, V::default(), V(0.111, 0.115, 0.111), color, 0.30);
    } else {
        m.block(head, V(0., -0.028, 0.), V(0.20, 0.12, 0.20), JADE);
        m.light(head, V(0., 0.094, 0.), V(0.232, 0.156, 0.232), color, 0.23);
        m.light(
            head,
            V(0., 0.204, 0.),
            V(0.154, 0.09, 0.154),
            if frost { 0xcaf0ff } else { IVORY },
            0.35,
        );
    }
}

fn bee(m: &mut Model, body: Pose, t: f32) {
    m.block(body, V::default(), V(0.158, 0.163, 0.254), INK);
    for z in [-0.086, 0.038] {
        m.light(body, V(0., 0., z), V(0.172, 0.171, 0.061), GOLD, 0.32);
    }
    m.block(body, V(0., 0.023, 0.144), V(0.142, 0.127, 0.08), 0x4c2936);
    for s in [-1., 1.] {
        m.light(
            body,
            V(0.04 * s, 0.045, 0.188),
            V(0.022, 0.029, 0.012),
            IVORY,
            0.5,
        );
        let wing = body
            .shift(V(0.022 * s, 0.081, 0.01))
            .roll(s * (0.75 + 0.57 * (t * 76.).sin()));
        m.light(
            wing,
            V(0.079 * s, 0., 0.),
            V(0.156, 0.021, 0.09),
            0xcffbff,
            0.53,
        );
    }
}

pub(super) fn draw(game: &Game, m: &mut Model, t: f32) {
    let eye = game.player.eye();
    for &plant in game.garden.entries() {
        let cell = plant.center;
        let at = cell.base() + V(0.5, 1., 0.5);
        let sq = (at - eye).length_sq();
        if sq > 44. * 44. || !game.world.clear_stem(cell) {
            continue;
        }
        let spin = (cell.0 + 5 * cell.2) as f32 * 2.37;
        let t = t + spin;
        let base = Pose::new(at);
        let detail = sq < 21. * 21.;
        if detail {
            pot(m, base);
        } else {
            m.block(base, V(0., 0.14, 0.), V(0.885, 0.28, 0.885), 0xbb5238);
        }
        let bearing = game.world.bed_turn(cell).unwrap_or_default() as f32 * FRAC_PI_2;
        blossom(m, base.yaw(bearing + 0.20 * spin.sin()), plant, t, detail);
        if game.garden.bees() && detail {
            let a = t * 3.;
            let r = 0.81 + 0.12 * (t * 8.).sin();
            let spot = at + V(r * a.cos(), 1.32 + 0.24 * (a * 2.).sin(), r * a.sin());
            if game.world.get(spot.cell()) == AIR {
                bee(m, Pose::new(spot).yaw(-a).roll(0.2), t);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{garden::FLOWERS, math::Cell};
    #[test]
    fn a_flower_fits_two_clear_blocks_and_distant_models_use_three_parts() {
        for kind in FLOWERS {
            for stage in [
                Stage::Sprout,
                Stage::RainBud,
                Stage::SnowBud,
                Stage::RainBloom,
                Stage::SnowBloom,
            ] {
                for n in 0..128 {
                    let plant = Plant {
                        center: Cell::default(),
                        kind,
                        stage,
                    };
                    let mut vertices = vec![];
                    let mut m = Model(&mut vertices);
                    let angle = n as f32 * TAU / 128.;
                    let base = Pose::new(V::default()).yaw(angle);
                    blossom(&mut m, base, plant, angle, false);
                    assert_eq!(m.0.len(), 32);
                    m.0.clear();
                    blossom(&mut m, base, plant, angle, true);
                    for block in vertices.as_chunks::<16>().0 {
                        let xyz = |i: usize| V(block[i], block[i + 1], block[i + 2]);
                        for i in 0..8 {
                            let sign = |bit: i32| if i & bit == 0 { 1. } else { -1. };
                            let corner =
                                xyz(0) + xyz(4) * sign(1) + xyz(8) * sign(2) + xyz(12) * sign(4);
                            assert!(
                                corner.0.abs() <= 0.5
                                    && corner.2.abs() <= 0.5
                                    && (0.0..2.).contains(&corner.1),
                                "{kind:?} {stage:?} {corner:?}"
                            );
                        }
                    }
                }
            }
        }
    }
}
