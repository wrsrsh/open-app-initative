//! The airfield sits above an archipelago. All buildings, fish-shaped windsocks,
//! foliage, balloons and low clouds are composed of original primitives.
use crate::{
    math::*,
    mesh::*,
    yard::{Course, Kind, Pad},
};
use std::f32::consts::{PI, TAU};

const LEAVES: [Color; 4] = [0x4cd69a, 0xff8685, 0xb4da52, 0x8773ef];
const MEADOW: [Color; 4] = [0x91e477, 0xf6b479, 0xd3e26e, 0xb699ec];
const ROCKS: [Color; 4] = [0x5dbcae, 0xd67375, 0x2aa69c, 0x6e6ac7];
const ROOFS: [Color; 4] = [RED, 0x8253b7, 0xff9a16, 0xfa588c];

fn tree(m: &mut Mesh, p: V, scale: f32, leaf: Color) {
    m.group(Transform::shift(p).scale(V(scale, scale, scale)), |m| {
        m.taper(ZERO, Y * 2., 0.17, 0.12, 0x865138, 7);
        m.ball(Y * 2.16, V(1., 1.3, 1.), leaf, 8);
        m.ball(V(0.47, 2., 0.43), V(0.65, 0.87, 0.65), tint(leaf, 1.12), 8);
    });
}

fn mill(m: &mut Mesh, color: Color) {
    m.taper(ZERO, Y * 5., 1.65, 0.94, WHITE, 10);
    m.taper(Y * 4.8, Y * 5.2, 1.18, 1.14, color, 10);
    m.taper(Y * 5.2, Y * 6.6, 1.17, 0.10, color, 10);
    m.soft_box(V(0., 0.99, 1.47), V(0.84, 1.99, 0.4), 0.2, INK);
    m.ball(V(0., 3.58, 1.10), V(0.31, 0.31, 0.15), INK, 8);
}

fn rotor(m: &mut Mesh, p: V, t: f32, paint: Color) {
    m.at(p, 0., |m| {
        m.pole(ZERO, Z * 1.77, 0.15, INK);
        m.ball(Z * 1.87, V(0.35, 0.35, 0.35), BUTTER, 10);
        for i in 0..4 {
            m.group(
                Transform::shift(Z * 1.68).roll(i as f32 * PI * 0.5 + t),
                |m| {
                    m.cuboid(Y * 1.92, V(0.107, 3.76, 0.11), INK);
                    m.cuboid(V(0.45, 2.32, 0.), V(0.84, 2.75, 0.087), WHITE);
                    m.cuboid(V(0.45, 3.31, 0.), V(0.88, 0.39, 0.10), paint);
                },
            );
        }
    })
}

fn home(m: &mut Mesh, p: V, paint: Color) {
    m.at(p, 0., |m| {
        m.soft_box(Y * 1.37, V(3.7, 2.77, 3.3), 0.21, WHITE);
        m.taper(Y * 2.65, Y * 4.3, 2.9, 0.21, paint, 4);
        m.cuboid(V(-0.65, 0.92, 1.68), V(0.91, 1.85, 0.15), INK);
        m.cuboid(V(0.7, 1.63, 1.68), V(0.87, 0.87, 0.1), AQUA);
        m.cuboid(V(-1., 3.73, 0.61), V(0.57, 1.07, 0.62), paint);
    });
}

fn hill(m: &mut Mesh, p: V, r: f32, theme: usize) {
    let water = V(p.0, -19.3, p.2);
    m.taper(water, p - Y * 0.77, r * 1.21, r, ROCKS[theme], 12);
    m.taper(p - Y * 0.9, p - Y * 0.17, r, r * 1.08, 0xf2d794, 12);
    m.taper(p - Y * 0.2, p, r * 1.05, r * 0.90, MEADOW[theme], 12);
}

fn islands(course: &Course) -> Vec<(V, f32)> {
    let mut list = vec![];
    for (i, (x, z)) in [
        (-15, 7),
        (18, -8),
        (-24, -24),
        (25, 22),
        (31, -38),
        (-25, -63),
        (46, -65),
        (58, 1),
        (-58, 20),
        (4, -89),
        (-46, -17),
        (-36, 48),
        (16, 58),
        (79, -30),
        (-68, -70),
    ]
    .into_iter()
    .enumerate()
    {
        let p = V(x as f32, -6. + (i % 4) as f32 * 1.45, z as f32);
        let radius = 6.7 + (i % 3) as f32 * 2.3;
        if course
            .pads
            .iter()
            .all(|pad| (pad.anchor() - p).flat().length() > radius + pad.half().length() + 1.)
        {
            list.push((p, radius));
        }
    }
    list
}

pub fn draw(m: &mut Mesh, course: &Course) {
    let theme = course.theme as usize;
    let mut random = Seed(1711 + course.theme as u32);
    let far = [0x62c8c6, 0xce7f88, 0x6dbfa5, 0x6860ac][theme];
    for i in 0..32 {
        let a = i as f32 / 32. * TAU;
        let r = 112. + random.unit() * 34.;
        let p = V(a.cos() * r, -20., a.sin() * r);
        let peak = p + Y * (19. + random.unit() * 22.);
        let w = 18. + random.unit() * 14.;
        m.taper(p, peak, w, w * 0.21, far, 7);
        m.taper(
            peak - Y * 2.,
            peak + Y * 2.,
            w * 0.28,
            w * 0.12,
            MEADOW[theme],
            7,
        );
    }
    for (i, (p, r)) in islands(course).into_iter().enumerate() {
        hill(m, p, r, theme);
        if i % 3 == 0 {
            m.at(p, 0., |m| mill(m, ROOFS[theme]));
        } else {
            m.at(p, i as f32 * 0.36, |m| {
                home(m, V(-1.77, 0., 0.), ROOFS[theme]);
                home(
                    m,
                    V(2.28, 0., -1.27),
                    if i % 2 == 0 { BLUE } else { BUTTER },
                );
            });
        }
        for j in 0..7 {
            let angle = j as f32 * 0.87;
            let pos = p + V(angle.cos(), 0., angle.sin()) * (r * 0.74);
            tree(
                m,
                pos,
                0.71 + random.unit() * 0.62,
                if j % 3 == 0 {
                    tint(LEAVES[theme], 0.79)
                } else {
                    LEAVES[theme]
                },
            );
        }
    }
    m.style = 2;
    for i in 0..54 {
        let a = i as f32 * 2.4;
        let d = if i < 24 {
            44. + random.unit() * 64.
        } else {
            25. + random.unit() * 104.
        };
        let altitude = if i < 24 {
            15. + random.unit() * 24.
        } else {
            -16. + random.unit() * 4.
        };
        let p = V(d * a.cos(), altitude, d * a.sin());
        let size = 2.3 + random.unit() * 4.1;
        m.ball(p, V(2.55, 0.65, 1.1) * size, 0xf7fcff, 10);
        m.ball(
            p + V(0.35, 0.55, 0.07) * size,
            V(1.06, 1.06, 0.91) * size,
            0xfefefe,
            10,
        );
        m.ball(
            p + V(-0.91, 0.31, 0.16) * size,
            V(0.93, 0.67, 0.93) * size,
            0xfbfefe,
            8,
        );
    }
    m.style = 0;
}

fn balloon(m: &mut Mesh, p: V, scale: f32, paint: Color) {
    m.group(Transform::shift(p).scale(V(scale, scale, scale)), |m| {
        let loops = [
            (-2.8, 0.52),
            (-1.2, 1.68),
            (0.23, 2.05),
            (1.32, 1.77),
            (2.05, 0.97),
            (2.33, 0.07),
        ];
        for i in 0..14 {
            let f = |j: f32, h: f32, r: f32| {
                let a = j * TAU / 14.;
                V(a.cos() * r, h, a.sin() * r)
            };
            for row in loops.windows(2) {
                let (ya, ra) = row[0];
                let (yb, rb) = row[1];
                let c = if i % 2 == 0 { paint } else { WHITE };
                m.quad(
                    f(i as f32, ya, ra),
                    f(i as f32, yb, rb),
                    f(i as f32 + 1., yb, rb),
                    f(i as f32 + 1., ya, ra),
                    c,
                );
            }
        }
        m.soft_box(-Y * 3.9, V(1.05, 0.69, 1.05), 0.12, 0xb06538);
        m.soft_box(-Y * 3.59, V(1.11, 0.17, 1.11), 0.13, INK);
        for s in [-1., 1.] {
            for t in [-1., 1.] {
                m.pole(
                    V(s * 0.47, -3.55, t * 0.47),
                    V(s * 0.31, -2.74, t * 0.31),
                    0.025,
                    INK,
                );
            }
        }
    });
}

// A festival carp windsock is made of alternating cloth sleeves. Its tail
// sways farther from the hoop as the wind passes along the fabric.
fn fish(m: &mut Mesh, p: V, angle: f32, clock: f32, paint: Color, scale: f32) {
    m.group(
        Transform::shift(p).yaw(angle).scale(V(scale, scale, scale)),
        |m| {
            let spine = |t: f32| {
                V(
                    t * 5.,
                    t * 0.32 + (t * 4. + clock).sin() * 0.32,
                    (t * 3. + clock).sin() * t * 0.95,
                )
            };
            let sections = [
                (0.0, 0.64),
                (0.055, 0.67),
                (0.31, 0.83),
                (0.44, 0.77),
                (0.57, 0.65),
                (0.73, 0.55),
                (0.84, 0.33),
            ];
            let fabric = [WHITE, paint, WHITE, paint, tint(paint, 0.84), paint];
            for (i, pair) in sections.windows(2).enumerate() {
                let (t, r) = pair[0];
                let (u, q) = pair[1];
                m.taper(spine(t), spine(u), r, q, fabric[i], 12);
            }
            m.taper(
                spine(0.) - X * 0.026,
                spine(0.) - X * 0.015,
                0.54,
                0.54,
                INK,
                12,
            );
            for s in [-1., 1.] {
                let eye = spine(0.17) + V(0., 0.21, s * 0.70);
                m.ball(eye, V(0.25, 0.25, 0.075), WHITE, 10);
                m.ball(
                    eye + V(-0.056, 0., s * 0.041),
                    V(0.149, 0.155, 0.078),
                    INK,
                    8,
                );
                let a = spine(0.76);
                let b = spine(1.22) + Y * (s * 0.67);
                let c = spine(1.);
                m.tri(a, b, c, paint);
                m.tri(a, b, spine(0.83) + Y * (s * 0.32), WHITE);
                m.tri(
                    spine(0.34) + Z * (s * 0.53),
                    spine(0.62) + Z * (s * 0.50),
                    spine(0.58) + Z * (s * 1.49) - Y * 0.42,
                    BUTTER,
                );
            }
        },
    );
}

/// Place animated festival decorations at authored positions. A half turn
/// can face the mill or windsock the other way without changing the footprint.
pub fn ornament(m: &mut Mesh, pad: Pad, color: Color, clock: f32) {
    let (w, d) = if pad.turn.is_multiple_of(2) {
        (pad.w, pad.d)
    } else {
        (pad.d, pad.w)
    };
    let size = V(w as f32, pad.clearance(), d as f32);
    let pose = Transform::shift(pad.anchor()).yaw(pad.turn as f32 * PI * 0.5);
    let t = clock + 0.37 * pad.x as f32 + 0.11 * pad.z as f32;
    match pad.kind {
        Kind::Balloon => {
            let stretch = V(size.0 / 4.2, size.1 / 3.5, size.2 / 4.2);
            m.group(pose.scale(stretch), |m| {
                let p = Y * (0.95 + 0.17 * (t * 1.4).sin());
                balloon(m, p, 1., color);
                // Bunting on all sides of the little basket.
                for i in 0..4 {
                    m.at(p - Y * 3.7, i as f32 * PI * 0.5, |m| {
                        for j in -1..=1 {
                            let x = X * (j as f32 * 0.31) + Z * 0.54;
                            let ink = if j == 0 { WHITE } else { color };
                            m.tri(x - X * 0.15, x + X * 0.15, x - Y * 0.25, ink);
                        }
                    });
                }
            });
        }
        Kind::Koi => {
            m.group(
                pose.scale(V(size.0 / 6.2, size.1 / 1.25, size.2 / 3.9)),
                |m| {
                    fish(m, -X * 3. - Y * 0.1, 0., t * 2., color, 1.);
                },
            );
        }
        Kind::Mill => {
            m.group(
                pose.scale(V(size.0 / 7.9, size.1 / 5.25, size.2 / 5.)),
                |m| {
                    m.at(-Y * 3., 0., |m| {
                        m.taper(-Y * 2., -Y * 0.42, 0.54, 2.41, 0x537884, 9);
                        m.taper(-Y * 0.46, -Y * 0.15, 2.34, 2.5, 0xf9bb65, 9);
                        m.taper(-Y * 0.18, ZERO, 2.45, 2.33, 0x80d977, 9);
                        mill(m, color);
                        rotor(m, Y * 4.36, t * 1.12, color);
                        for i in [-1., 1.] {
                            m.ball(V(i * 1.7, 0.19, 1.04), V(0.39, 0.62, 0.4), 0x50b889, 8);
                            m.ball(V(i * 1.42, 0.1, 1.49), V(0.32, 0.4, 0.33), 0xb7e95f, 8);
                        }
                    });
                },
            );
        }
        _ => {}
    }
}

pub fn drifting(m: &mut Mesh, course: &Course, clock: f32, editing: bool) {
    let paint = ROOFS[course.theme as usize];
    for (i, (pos, _)) in islands(course).into_iter().enumerate() {
        if i % 3 == 0 {
            rotor(m, pos + Y * 4.36, clock * 0.71, paint);
        }
    }
    // Keep the editor free of ambient balloon and windsock lookalikes.
    if editing {
        return;
    }
    for (i, (p, s, c)) in [
        (V(16., 6., -4.), 1.35, paint),
        (V(-33., 13., -39.), 1.72, BUTTER),
        (V(37., 10., -64.), 2., AQUA),
        (V(-18., 4., -69.), 1., paint),
        (V(-22., 7., 35.), 1.18, BLUE),
        (V(18., 11., 43.), 1.8, RED),
    ]
    .into_iter()
    .enumerate()
    {
        if course
            .pads
            .iter()
            .any(|pad| (pad.anchor() - p).flat().length() < 8.)
        {
            continue;
        }
        balloon(
            m,
            p + Y * ((clock * 0.47 + i as f32 * 1.8).sin() * 0.85),
            s,
            c,
        );
    }
    let phase = clock * 0.82;
    for (i, (p, a, ink, s)) in [
        (V(-12., 6., 1.), -0.15, paint, 1.12),
        (V(-10., 3.3, -2.), -0.1, BUTTER, 0.68),
        (V(8., 8., -37.), PI + 0.29, AQUA, 0.98),
        (V(20., 5., 25.), -0.22, paint, 1.31),
    ]
    .into_iter()
    .enumerate()
    {
        if course
            .pads
            .iter()
            .any(|pad| (pad.anchor() - p).flat().length() < 6.)
        {
            continue;
        }
        fish(
            m,
            p + Y * (phase + i as f32).sin(),
            a,
            clock * 1.82 + i as f32,
            ink,
            s,
        );
    }
}
