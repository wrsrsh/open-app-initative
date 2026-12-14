//! Paint, lift pods, sewn edges, checkpoint pennants and finish arches.
use crate::{math::*, mesh::*, yard::*};
use std::f32::consts::{FRAC_PI_2, TAU};

pub const INKS: [Color; 8] = [
    0x10c9c6, 0xff794d, 0xffce42, 0x7d72f0, 0xff577f, 0x48dc93, 0x82b8fb, 0xf8f5eb,
];

fn stitch(m: &mut Mesh, half: V, ink: Color, y: f32) {
    for side in [-1., 1.] {
        for i in 0..6 {
            let t = i as f32 / 5. - 0.5;
            m.cuboid(
                V(t * (half.0 * 2. - 1.2), y, side * (half.2 - 0.32)),
                V((half.0 - 0.4) * 0.21, 0.012, 0.075),
                ink,
            );
            m.cuboid(
                V(side * (half.0 - 0.32), y, t * (half.2 * 2. - 1.2)),
                V(0.075, 0.012, (half.2 - 0.4) * 0.21),
                ink,
            );
        }
    }
}

fn chevron(m: &mut Mesh, p: V, size: f32, color: Color) {
    for s in [-1., 1.] {
        let a = p - Z * (size * 0.4);
        let b = p + V(s * 0.7, 0., 0.08) * size;
        let c = b + Z * size * 0.34;
        let d = a + Z * size * 0.34;
        // Both halves of the chevron face up, even after mirroring.
        if s < 0. {
            m.tri_n(a, b, c, Y, color);
            m.tri_n(a, c, d, Y, color);
        } else {
            m.tri_n(a, c, b, Y, color);
            m.tri_n(a, d, c, Y, color);
        }
    }
}

fn checks(m: &mut Mesh, anchor: V, axis: V, up: V, step: f32, n: usize, rows: usize) {
    for i in 0..n {
        for j in 0..rows {
            let c = if (i + j) % 2 == 0 { WHITE } else { INK };
            let p = anchor + (axis * i as f32 + up * j as f32) * step;
            let (a, b) = if up.2 > 0. { (up, axis) } else { (axis, up) };
            m.quad(p, p + a * step, p + (a + b) * step, p + b * step, c);
        }
    }
}

fn gate(m: &mut Mesh, half: f32, paint: Color) {
    let x = half - 0.24;
    let y = 3.4;
    for s in [-1., 1.] {
        let p = X * (s * x);
        m.pole(p, p + Y * (y + 0.53), 0.114, INK);
        for i in 0..5 {
            let a = p + Y * (i as f32 * 0.69);
            m.pole(a, a + Y * 0.45, 0.132, WHITE);
        }
        m.taper(p, p + Y * 0.56, 0.31, 0.20, paint, 10);
        m.ball(p + Y * (y + 0.6), V(0.22, 0.24, 0.22), BUTTER, 10);
    }
    let width = x * 2.;
    let n = (width / 0.34).round() as usize;
    let step = width / n as f32;
    m.soft_box(
        V(0., y + step, 0.),
        V(width + 0.19, step * 2. + 0.18, 0.16),
        0.065,
        paint,
    );
    checks(m, V(-x, y, 0.086), X, Y, step, n, 2);
    checks(m, V(x, y, -0.086), -X, Y, step, n, 2);
    m.at(V(0., y + 0.32, 0.), 0., |m| {
        m.taper(-Z * 0.13, Z * 0.13, 0.57, 0.57, BUTTER, 20);
        m.taper(Z * 0.13, Z * 0.15, 0.45, 0.45, paint, 20);
        diamond(m, Z * 0.17, 0.34, WHITE);
    });
}

pub fn diamond(m: &mut Mesh, p: V, r: f32, color: Color) {
    let k = [Y * r, X * r * 0.77, -Y * r, -X * r * 0.77];
    for i in 0..4 {
        m.tri(
            p + k[(i + 1) % 4],
            p + k[i],
            p + Z * r * 0.28,
            tint(color, [1., 0.72, 0.86, 1.12][i]),
        );
        m.tri(p + k[i], p + k[(i + 1) % 4], p - Z * r * 0.28, color);
    }
}

fn deck(m: &mut Mesh, pad: Pad, paint: Color) {
    let h = pad.half();
    let size = h * 2.;
    m.soft_box(-Y * 0.655, size + V(-0.24, 0.54, -0.24), 0.38, INK);
    m.soft_box(-Y * 0.466, size + Y * 0.55, 0.48, paint);
    m.soft_box(-Y * 0.218, size + V(0.02, 0.14, 0.02), 0.49, WHITE);
    m.soft_box(
        -Y * 0.132,
        size + V(-0.07, 0.205, -0.07),
        0.45,
        tint(paint, 1.08),
    );
    let top = if pad.kind == Kind::Paper {
        0xfef1c4
    } else if matches!(pad.kind, Kind::Deck | Kind::Start | Kind::Flag | Kind::Gate) {
        WHITE
    } else {
        tint(paint, 1.16)
    };
    m.style = 6;
    m.soft_box(-Y * 0.052, size + V(-0.46, 0.11, -0.46), 0.25, top);
    m.style = 0;
    for s in [-1., 1.] {
        for t in [-1., 1.] {
            let p = V((h.0 - 0.59) * s, -0.85, (h.2 - 0.59) * t);
            m.taper(p - Y * 0.66, p, 0.18, 0.42, tint(paint, 0.86), 8);
            m.taper(p - Y * 0.72, p - Y * 0.57, 0.22, 0.24, INK, 8);
            m.pole(p - Y * 0.75, p - Y * 0.72, 0.149, 0x80fffb);
        }
        // A pair of shadowed attachment slots faces the rider.
        for t in [-1., 1.] {
            let p = V((h.0 - 0.65) * s, -0.468, (h.2 + 0.004) * t);
            m.cuboid(p, V(0.35, 0.14, 0.02), tint(paint, 0.62));
            m.cuboid(p + Z * (0.014 * t), V(0.21, 0.058, 0.02), WHITE);
        }
    }
}

/// A striped life ring and two depth gauges. Each post stays fixed
/// at the middle of the travel while the floor rides.
fn tide(m: &mut Mesh, span: V, r: f32, paint: Color, middle: f32) {
    let r = r.min(1.42);
    m.taper(Y * 0.012, Y * 0.038, r, r, INK, 28);
    m.taper(Y * 0.038, Y * 0.048, r * 0.91, r * 0.91, WHITE, 28);
    m.taper(Y * 0.048, Y * 0.056, r * 0.56, r * 0.56, paint, 24);
    m.taper(Y * 0.056, Y * 0.067, r * 0.42, r * 0.42, INK, 24);
    for i in 0..4 {
        m.group(Transform::ORIGIN.yaw(i as f32 * FRAC_PI_2), |m| {
            m.cuboid(V(0., 0.054, r * 0.71), V(r * 0.27, 0.023, r * 0.36), RED);
        });
    }
    // A little white wave is visible from directly above.
    for j in 0..4 {
        let x = (j as f32 - 2.) * 0.15;
        let dz = if j % 2 == 0 { 0.08 } else { -0.08 };
        m.pole(
            V(x * r, 0.091, -dz * r),
            V((x + 0.15) * r, 0.091, dz * r),
            r * 0.036,
            WHITE,
        );
    }
    for sign in [-1., 1.] {
        let base = X * (sign * (span.0 + 0.09));
        let center = base + Y * middle;
        m.taper(center - Y * 2.63, center + Y * 2.36, 0.083, 0.083, INK, 8);
        for n in -2..=2 {
            let at = center + Y * n as f32;
            let color = if n == 2 { BUTTER } else { WHITE };
            m.taper(at - Y * 0.23, at + Y * 0.02, 0.117, 0.117, color, 8);
        }
        m.ball(center + Y * 2.39, V(0.145, 0.145, 0.145), BUTTER, 8);
        m.taper(base - Y * 0.62, base - Y * 0.14, 0.28, 0.27, INK, 12);
        m.taper(base - Y * 0.54, base - Y * 0.21, 0.29, 0.29, paint, 12);
        m.taper(base - Y * 0.21, base - Y * 0.115, 0.254, 0.245, BUTTER, 12);
        for n in [-1., 1.] {
            let rear = base + Z * (n * (span.2 - 0.5)) - X * (sign * 0.31);
            m.taper(rear - Y * 0.55, rear + Y * 0.18, 0.155, 0.148, INK, 10);
            m.taper(rear - Y * 0.03, rear + Y * 0.20, 0.16, 0.16, WHITE, 10);
            m.ball(
                rear + Y * 0.2,
                V(0.14, 0.14, 0.14),
                if middle < -0.7 { BUTTER } else { RED },
                8,
            );
        }
    }
}

pub fn platform(m: &mut Mesh, pad: Pad, p: V, clock: f32) {
    let paint = INKS[pad.ink as usize];
    if pad.kind == Kind::Hoop {
        return crate::hoops::frame(m, pad, paint);
    }
    if pad.kind.scenic() {
        return crate::scenery::ornament(m, pad, paint, clock);
    }
    if matches!(pad.kind, Kind::Bell | Kind::Bridge) {
        crate::bells::art::hardware(m, pad);
        if pad.kind == Kind::Bridge {
            return;
        }
    }
    let h = pad.half();
    m.at(p, 0., |m| {
        deck(m, pad, paint);
        if pad.kind == Kind::Paper {
            stitch(m, h, 0xa06e42, 0.012);
            for t in -2..=2 {
                let q = X * (t as f32 * 0.22) + Y * 0.014;
                m.quad(
                    q - Z * (h.2 - 0.51),
                    q + Z * (h.2 - 0.51),
                    q + Z * (h.2 - 0.51) + X * 0.03,
                    q - Z * (h.2 - 0.51) + X * 0.03,
                    0xefce98,
                );
            }
        }
    });
    let span = if pad.turn.is_multiple_of(2) {
        h
    } else {
        V(h.2, 0., h.0)
    };
    let fit = span.0.min(span.2);
    let r = (fit - 0.44).min(1.62);
    m.at(p, pad.turn as f32 * FRAC_PI_2, |m| match pad.kind {
        Kind::Start => {
            let size = (span.0 - 0.55) * 2.;
            checks(
                m,
                V(-size * 0.5, 0.014, -span.2 + 0.42),
                X,
                Z,
                size / 20.,
                20,
                2,
            );
            m.taper(Y * 0.004, Y * 0.016, r, r, paint, 32);
            m.taper(Y * 0.016, Y * 0.020, r - 0.1, r - 0.1, WHITE, 32);
            for tz in [-0.28, 0.19] {
                chevron(m, V(0., 0.024, tz * r), r * 0.86, paint);
            }
        }
        Kind::Deck => {
            for s in [-1., 1.] {
                for t in [-1., 1.] {
                    let p = V(s * (span.0 - 0.56), 0.008, t * (span.2 - 0.56));
                    m.taper(p, p + Y * 0.014, 0.078, 0.071, tint(paint, 0.88), 8);
                }
            }
        }
        Kind::Flag => {
            m.taper(Y * 0.005, Y * 0.016, r, r, paint, 24);
            m.taper(Y * 0.016, Y * 0.020, r - 0.13, r - 0.13, WHITE, 24);
            m.group(Transform::shift(Y * 0.027).yaw(FRAC_PI_2 * 0.5), |m| {
                m.cuboid(ZERO, V(r * 0.82, 0.014, r * 0.82), paint);
            });
        }
        Kind::Gate => gate(m, span.0, paint),
        Kind::Shuttle => {
            for s in [-1., 1.] {
                m.at(X * (s * span.0 * 0.45) + Y * 0.014, s * FRAC_PI_2, |m| {
                    chevron(m, ZERO, r * 0.73, WHITE);
                });
            }
            for side in [-1., 1.] {
                let pod = X * (side * (span.0 + 0.29)) - Y * 0.42;
                m.soft_box(pod, V(0.83, 0.56, 1.55), 0.27, INK);
                m.soft_box(pod + Y * 0.13, V(0.85, 0.43, 1.48), 0.26, paint);
                m.taper(pod + Y * 0.22, pod + Y * 0.37, 0.28, 0.23, WHITE, 12);
                m.at(pod + Y * 0.40, clock * 10. * side, |m| {
                    m.soft_box(ZERO, V(1.18, 0.08, 0.16), 0.08, INK);
                    m.ball(ZERO, V(0.12, 0.12, 0.12), BUTTER, 8);
                });
            }
        }
        Kind::Tide => tide(m, span, r, paint, pad.top() - p.1),
        Kind::Paper
        | Kind::Balloon
        | Kind::Mill
        | Kind::Koi
        | Kind::Hoop
        | Kind::Bell
        | Kind::Bridge => {}
        Kind::Boost => {
            for i in -1..=1 {
                chevron(m, V(0., 0.016, i as f32 * r * 0.48), r * 0.9, WHITE);
            }
        }
        Kind::Spring | Kind::Draft => {
            m.taper(Y * 0.005, Y * 0.075, r, r, INK, 24);
            m.taper(Y * 0.075, Y * 0.105, r * 0.89, r * 0.89, WHITE, 24);
            m.taper(Y * 0.105, Y * 0.125, r * 0.81, r * 0.81, paint, 24);
            if pad.kind == Kind::Spring {
                m.taper(Y * 0.124, Y * 0.137, r * 0.46, r * 0.46, WHITE, 24);
                m.taper(Y * 0.137, Y * 0.143, r * 0.33, r * 0.33, BUTTER, 24);
            } else {
                for i in 0..6 {
                    m.at(Y * 0.14, i as f32 * TAU / 6. + clock * 4., |m| {
                        m.tri_n(
                            ZERO,
                            V(0.1, 0., r * 0.72),
                            V(0.32 * r, 0., r * 0.47),
                            Y,
                            WHITE,
                        );
                    });
                }
            }
        }
    });
}

pub fn pennant(m: &mut Mesh, pad: Pad, clock: f32, lit: bool) {
    let paint = if lit { BUTTER } else { INKS[pad.ink as usize] };
    let x = if pad.turn.is_multiple_of(2) {
        pad.half().0
    } else {
        pad.half().2
    };
    let offset = X * (-x + 0.32);
    m.at(pad.anchor(), pad.turn as f32 * FRAC_PI_2, |m| {
        m.pole(offset, offset + Y * 3.36, 0.054, INK);
        m.taper(offset, offset + Y * 0.42, 0.21, 0.105, INK, 8);
        m.ball(offset + Y * 3.41, V(0.12, 0.12, 0.12), BUTTER, 8);
        for i in 0..5 {
            let f = |j: f32| {
                offset
                    + V(
                        j * 0.345,
                        3.17 + 0.08 * (clock * 4. - j * 0.65).sin(),
                        0.18 * (j * 0.85 - clock * 4.).cos(),
                    )
            };
            let a = f(i as f32);
            let b = f(i as f32 + 1.);
            let edge = if i == 4 { Y * 0.27 } else { ZERO };
            m.quad(
                a,
                a - Y * 0.90,
                b - Y * 0.9 + edge,
                b - edge,
                if i == 1 || i == 3 { WHITE } else { paint },
            );
        }
    });
}

pub fn collectible(m: &mut Mesh, p: V, clock: f32) {
    m.at(
        p + Y * (1.37 + 0.13 * (2.7 * clock).sin()),
        clock * 1.8,
        |m| {
            m.style = 1;
            diamond(m, ZERO, 0.57, 0xffb320);
            for s in [-1., 1.] {
                m.tri_n(
                    V(-0.28, 0., s * 0.12),
                    V(0., 0.38, s * 0.06),
                    V(0., -0.32, s * 0.13),
                    Z * s,
                    0xffef87,
                );
                m.tri_n(
                    V(0.28, 0., s * 0.12),
                    V(0., 0.38, s * 0.06),
                    V(0., -0.32, s * 0.13),
                    Z * s,
                    0xffd82b,
                );
            }
            m.pole(-Y * 0.5, V(0.13, -0.78, 0.), 0.035, RED);
            m.pole(V(0.13, -0.78, 0.), V(-0.05, -0.94, 0.), 0.033, RED);
        },
    )
}

pub fn outline(m: &mut Mesh, pad: Pad, paint: Color) {
    let p = pad.anchor() + Y * 0.09;
    let h = pad.half();
    for s in [-1., 1.] {
        m.cuboid(p + X * (h.0 * s), V(0.115, 0.145, h.2 * 2. + 0.07), paint);
        m.cuboid(p + Z * (h.2 * s), V(h.0 * 2. + 0.07, 0.145, 0.115), paint);
        for t in [-1., 1.] {
            m.ball(p + V(h.0 * s, 0.04, h.2 * t), V(0.16, 0.16, 0.16), paint, 8);
        }
    }
}
