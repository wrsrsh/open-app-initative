//! The courier's cap, visor, articulated boots and folding kite wings.
use crate::{math::*, mesh::*, pose::Pose};
use std::f32::consts::PI;

pub const LIVERIES: [(Color, Color); 11] = [
    (0xff5c49, 0xffc42e),
    (0x10bdae, 0x99f266),
    (0x8053e6, 0xff81ac),
    (0xffb320, 0x2a85db),
    (0x357ce5, 0xffdd5a),
    (0x117567, 0xeffa79),
    (0x30266b, 0x7ff4f0),
    (0x13a6b9, 0xffb42c),
    (0x622789, 0xff9591),
    (0x9f3924, 0xffd34b),
    (0x12517a, 0xff705b),
];

// Each arm unfolds a four-panel kite. Match the frame and cloth to the
// same local transform so the wing and its streamers stay attached in turns.
fn sail(m: &mut Mesh, side: f32, reach: f32, clock: f32, coat: Color, trim: Color) {
    let tip = V(side * 0.055, -0.49 - reach * 1.09, 0.06);
    let tail = V(0., -0.54, 0.18 + reach * 0.86);
    let root = V(0., -0.08, 0.22);
    let edge = V(0., -0.48, -0.30);
    let fold = V(side * 0.13, -0.41 - reach * 0.37, 0.12);
    for (a, b, paint) in [
        (root, edge, WHITE),
        (edge, tip, trim),
        (tip, tail, coat),
        (tail, root, trim),
    ] {
        m.tri_n(a, b, fold, X * side, paint);
        m.pole(a, b, 0.022, INK);
    }
    m.pole(root, fold, 0.018, WHITE);
    m.pole(fold, tip, 0.016, WHITE);
    if reach < 0.35 {
        return;
    }
    let mut a = tip;
    for i in 1..=6 {
        let u = i as f32 / 6.;
        let phase = clock * 10. + side - u * 6.;
        let b = tip
            + V(
                side * (phase.sin() * 0.11 - 0.16),
                0.27 + phase.cos() * 0.065,
                1.14,
            ) * (u * reach);
        let ribbon = Y * (0.046 - u * 0.012);
        m.quad(
            a - ribbon,
            b - ribbon,
            b + ribbon,
            a + ribbon,
            if i == 5 { WHITE } else { trim },
        );
        a = b;
    }
}

// Flight rewards also change the little marker on the cap.
fn cap_marker(m: &mut Mesh, outfit: usize, color: Color, clock: f32) {
    let center = V(0., 0.69, 0.42);
    let stem = V(0., 0.38, 0.262);
    if outfit == 5 {
        for side in [-1., 1.] {
            let lamp = center + X * (side * 0.12) + Y * (0.025 * (clock * 4. + side).sin());
            m.pole(stem, lamp, 0.018, INK);
            m.ball(lamp, V(0.078, 0.078, 0.078), color, 10);
            m.ball(
                lamp + V(0.016, 0.033, 0.056),
                V(0.021, 0.018, 0.017),
                WHITE,
                8,
            );
        }
        return;
    }
    m.pole(stem, center, 0.025, INK);
    if outfit == 7 {
        // Four folded pinwheel blades, mounted on a brass pivot.
        for i in 0..4 {
            let angle = i as f32 * PI * 0.5 + clock * 2.75;
            m.group(Transform::shift(center).roll(angle), |m| {
                let tip = V(0.135, 0.155, 0.);
                let corner = V(-0.022, 0.155, -0.022);
                let fold = V(0.026, 0.083, 0.052);
                let paint = if i % 2 == 0 { RED } else { color };
                m.tri_n(ZERO, tip, fold, Z, paint);
                m.tri_n(tip, corner, fold, Z, WHITE);
                m.tri_n(corner, ZERO, fold, Z, tint(paint, 0.8));
            });
        }
        m.pole(center - Z * 0.043, center + Z * 0.054, 0.043, BUTTER);
    } else if outfit == 8 {
        // A curved paper moon with two orbiting sparks.
        let mut outer = V(0.105, 0.136, 0.);
        let mut inner = outer;
        for i in 1..=18 {
            let t = i as f32 / 18.;
            let a = 0.91 + t * (2. * PI - 1.82);
            let b = PI * 0.5 + t * PI;
            let edge = V(0.172 * a.cos(), 0.172 * a.sin(), 0.);
            let rim = V(0.105 + 0.145 * b.cos(), 0.136 * b.sin(), 0.);
            m.quad(
                center + outer,
                center + edge,
                center + rim,
                center + inner,
                BUTTER,
            );
            outer = edge;
            inner = rim;
        }
        for side in [-1., 1.] {
            let a = clock * 1.2 + side * 0.9;
            let spark = center
                + V(
                    0.085 + 0.048 * a.cos(),
                    0.066 * side + 0.03 * a.sin(),
                    -0.037,
                );
            crate::pads::diamond(m, spark, if side < 0. { 0.052 } else { 0.038 }, WHITE);
        }
    } else if outfit == 9 {
        // Brass clockwork with eight teeth and a fixed blue spindle.
        m.group(Transform::shift(center).roll(clock * 0.95), |m| {
            for i in 0..8 {
                let angle = i as f32 * PI * 0.25;
                m.group(Transform::ORIGIN.roll(angle), |m| {
                    m.cuboid(V(0., 0.143, 0.), V(0.068, 0.086, 0.058), color);
                });
            }
            m.taper(-Z * 0.035, Z * 0.035, 0.14, 0.14, color, 16);
            m.taper(-Z * 0.041, Z * 0.041, 0.084, 0.084, INK, 16);
        });
        m.pole(center - Z * 0.049, center + Z * 0.049, 0.041, WHITE);
    } else if outfit == 10 {
        // A striped harbor light with a rotating pair of gold reflectors.
        m.group(Transform::shift(center), |m| {
            m.taper(-Y * 0.18, -Y * 0.12, 0.155, 0.14, INK, 12);
            m.taper(-Y * 0.12, Y * 0.091, 0.126, 0.086, WHITE, 12);
            m.taper(-Y * 0.052, Y * 0.019, 0.12, 0.106, color, 12);
            m.taper(Y * 0.089, Y * 0.12, 0.139, 0.139, INK, 12);
            m.taper(Y * 0.12, Y * 0.21, 0.081, 0.081, BUTTER, 10);
            m.taper(Y * 0.21, Y * 0.302, 0.13, 0.012, color, 12);
            m.at(Y * 0.164, clock * 2.85, |m| {
                m.style = 1;
                for side in [-1., 1.] {
                    let axis = X * side;
                    m.taper(axis * 0.077, axis * 0.19, 0.025, 0.043, 0xffe782, 8);
                    crate::pads::diamond(m, axis * 0.234, 0.047, WHITE);
                }
            });
        });
    } else if outfit == 6 {
        // A five-pointed star with a ridge on each side.
        m.group(
            Transform::shift(center).roll(0.2 * (clock * 2.).sin()),
            |m| {
                let point = |i: u32| {
                    let a = i as f32 * PI / 5.;
                    let r = if i.is_multiple_of(2) { 0.177 } else { 0.084 };
                    V(a.sin() * r, a.cos() * r, 0.)
                };
                for i in 0u32..10 {
                    let shade = if i.is_multiple_of(2) {
                        BUTTER
                    } else {
                        0xffeb88
                    };
                    for side in [-1., 1.] {
                        m.tri_n(Z * (side * 0.048), point(i), point(i + 1), Z * side, shade);
                    }
                }
            },
        );
    } else {
        m.ball(center, V(0.084, 0.084, 0.084), color, 10);
        if outfit == 4 {
            for side in [-1., 1.] {
                let wing = V(side * 0.15, 0.09, 0.);
                m.taper(center, center + wing, 0.055, 0.018, WHITE, 8);
            }
        }
    }
}

pub fn draw(m: &mut Mesh, flyer: Pose, clock: f32, outfit: usize, front: bool, celebrate: bool) {
    let (coat, trim) = LIVERIES[outfit % LIVERIES.len()];
    let Pose {
        ground,
        speed,
        stride,
        ..
    } = flyer;
    let float = (clock * 3.4).sin();
    let bounce = if celebrate {
        (clock * 4.5).sin().abs() * 0.5
    } else {
        stride.abs() * 0.115 + float * 0.014
    };
    let lift = if ground { 0. } else { 1. };
    let angle = if front {
        PI + 0.4 + (clock * 0.68).sin() * 0.16
    } else {
        flyer.facing
    };
    let reach = if celebrate { 1. } else { flyer.wings };
    let bank = if front {
        0.
    } else {
        -flyer.bank * reach * 0.34
    };
    let greeting = (clock + 0.65) % 7.;
    let wave = if front && !celebrate && greeting < 2. {
        (greeting * PI * 0.5).sin().powi(2) * (1.92 + 0.26 * (clock * 12.).sin())
    } else {
        0.
    };
    let squash = flyer.squash;
    let stretch = Transform::shift(flyer.feet + Y * bounce)
        .yaw(angle)
        .scale(V(
            1. + squash * 0.09,
            1. - squash * 0.14,
            1. + squash * 0.09,
        ));
    m.group(stretch, |m| {
        for s in [-1., 1.] {
            let angle = stride * s * 0.78 + lift * (0.48 + s * 0.22);
            m.group(Transform::shift(V(s * 0.176, 0.43, 0.)).pitch(angle), |m| {
                m.pole(ZERO, -Y * 0.24, 0.105, INK);
                m.soft_box(V(0., -0.286, -0.067), V(0.295, 0.23, 0.43), 0.12, trim);
                m.soft_box(V(0., -0.375, -0.067), V(0.305, 0.088, 0.442), 0.11, INK);
                m.cuboid(V(0., -0.27, -0.279), V(0.14, 0.06, 0.015), WHITE);
            });
        }
        let lean = Transform::shift(V(0., 0.62, 0.))
            .pitch(-speed * 0.12 - reach * 0.21)
            .roll(stride * 0.066 + bank);
        m.group(lean, |m| {
            // Layered canvas jacket and an envelope-shaped satchel on the back.
            m.ball(ZERO, V(0.36, 0.42, 0.32), coat, 18);
            m.ball(V(0., -0.035, -0.218), V(0.26, 0.30, 0.167), WHITE, 18);
            m.soft_box(V(0., 0.035, 0.295), V(0.48, 0.46, 0.21), 0.07, INK);
            m.soft_box(
                V(0., 0.04, 0.383),
                V(0.40, 0.355, 0.065),
                0.028,
                tint(trim, 0.95),
            );
            m.tri_n(
                V(-0.20, 0.213, 0.42),
                V(0.20, 0.213, 0.42),
                V(0., 0.022, 0.435),
                Z,
                WHITE,
            );
            m.ball(V(0., 0.022, 0.427), V(0.053, 0.053, 0.018), coat, 8);
            m.pole(V(0., 0.229, 0.), V(0., 0.356, 0.), 0.37, trim);
            for s in [-1., 1.] {
                let tuck = 0.28 + stride * s * 0.11 + lift * 0.19;
                let wing = lerp(tuck, 1.54, reach)
                    + 0.05 * (clock * 5.).sin()
                    + if s < 0. { wave } else { 0. };
                m.group(
                    Transform::shift(V(s * 0.275, 0.11, 0.))
                        .pitch(0.41 * reach)
                        .roll(wing * s)
                        .pitch(0.24 + stride * s * 0.57),
                    |m| {
                        m.ball(V(0.035 * s, -0.17, 0.), V(0.145, 0.28, 0.155), coat, 10);
                        m.ball(V(0.04 * s, -0.371, 0.), V(0.13, 0.155, 0.14), WHITE, 10);
                        if reach > 0.02 {
                            sail(m, s, reach, clock, coat, trim);
                        }
                    },
                );
            }
            // Two scarf tails follow the courier instead of orbiting the camera.
            for (s, t) in [(-1., 0.), (1., 0.87)] {
                let mut a = V(-0.27, 0.285, 0.12);
                for i in 1..=6 {
                    let u = i as f32 / 6.;
                    let b = V(
                        -0.27 - 0.32 * u + s * 0.07 * u,
                        0.285 + u * (0.05 + (clock * 4.7 - u * 4. + t).sin() * 0.105 - s * 0.11),
                        0.12 + u * (0.59 + speed * 0.28 + reach * 0.4 + s * 0.09),
                    );
                    m.quad(
                        a - Y * 0.043,
                        a + Y * 0.043,
                        b + Y * 0.043,
                        b - Y * 0.043,
                        if i == 5 { WHITE } else { trim },
                    );
                    a = b;
                }
            }
            m.group(
                Transform::shift(V(0., 0.64, -0.026))
                    .roll(-0.046 * float + wave * 0.038)
                    .yaw(if front { -0.23 } else { 0. }),
                |m| {
                    // A round pilot shell, ivory rim and smoked glass visor.
                    m.ball(ZERO, V(0.56, 0.51, 0.508), coat, 28);
                    m.ball(V(0., -0.04, -0.21), V(0.532, 0.43, 0.377), WHITE, 28);
                    m.ball(V(0., -0.01, -0.31), V(0.48, 0.339, 0.322), INK, 28);
                    let blink = if (clock * 1.1 + 1.23) % 5. < 0.105 {
                        0.13
                    } else {
                        1.
                    };
                    for s in [-1., 1.] {
                        m.ball(
                            V(s * 0.19, -0.005, -0.603),
                            V(0.048, 0.098 * blink, 0.029),
                            0xb4fff6,
                            10,
                        );
                        m.ball(
                            V(s * 0.208, 0.037 * blink, -0.62),
                            V(0.02, 0.027 * blink, 0.012),
                            0xffffff,
                            8,
                        );
                        m.ball(
                            V(s * 0.325, -0.128, -0.527),
                            V(0.059, 0.026, 0.021),
                            0xff9071,
                            8,
                        );
                        m.pole(V(s * 0.48, 0.014, 0.), V(s * 0.594, 0.014, 0.), 0.192, INK);
                        m.taper(
                            V(s * 0.586, 0.014, 0.),
                            V(s * 0.626, 0.014, 0.),
                            0.15,
                            0.12,
                            trim,
                            12,
                        );
                        m.group(
                            Transform::shift(V(s * 0.50, 0.08, 0.02))
                                .roll(-s * 0.63)
                                .pitch(0.38),
                            |m| {
                                m.ball(V(0., 0.17, 0.), V(0.105, 0.265, 0.10), WHITE, 10);
                                m.ball(V(0., 0.285, 0.), V(0.084, 0.16, 0.078), trim, 10);
                            },
                        );
                    }
                    m.taper(
                        V(0., -0.116, -0.57),
                        V(0., -0.16, -0.724),
                        0.096,
                        0.017,
                        trim,
                        8,
                    );
                    m.ball(V(0., 0.315, -0.262), V(0.496, 0.102, 0.355), coat, 14);
                    m.ball(V(0., 0.44, 0.01), V(0.135, 0.102, 0.14), trim, 10);
                    cap_marker(m, outfit, trim, clock);
                    // Embroidered kite on the back of the pilot's cap.
                    m.ball(V(0., 0.04, 0.487), V(0.154, 0.165, 0.042), WHITE, 12);
                    crate::pads::diamond(m, V(0., 0.04, 0.53), 0.13, trim);
                },
            );
        });
    });
}
