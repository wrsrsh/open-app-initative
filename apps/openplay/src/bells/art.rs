//! Brass wind bells, numbered enamel plates and retractable plank bridges.
//! Their shared paint is reinforced by a high-contrast number on both ends.
use crate::{math::*, mesh::*, pads::INKS, yard::*};
use std::f32::consts::{FRAC_PI_2, TAU};

fn axes(p: Pad) -> (f32, V) {
    let h = p.half();
    let span = if p.turn.is_multiple_of(2) {
        h
    } else {
        V(h.2, 0., h.0)
    };
    (p.turn as f32 * FRAC_PI_2, span)
}

fn panel(m: &mut Mesh, center: V, x: f32, z: f32, color: Color) {
    let side = X * x;
    let end = Z * z;
    m.quad(
        center - side + end,
        center + side + end,
        center + side - end,
        center - side - end,
        color,
    );
}

// Seven segments keep the numbers readable from above, even with a narrow
// bridge or the fast render setting. Index zero is the first paint slot.
fn number(m: &mut Mesh, ink: u8, r: f32, light: Color) {
    m.taper(Y * 0.012, Y * 0.038, r, r, light, 12);
    m.taper(Y * 0.038, Y * 0.052, r * 0.87, r * 0.87, INK, 12);
    digit(m, ink, r);
}

fn digit(m: &mut Mesh, ink: u8, r: f32) {
    let mask = [0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07, 0x7f][ink as usize];
    m.style = 1;
    for (i, (x, z)) in [(0, -2), (1, -1), (1, 1), (0, 2), (-1, 1), (-1, -1), (0, 0)]
        .into_iter()
        .enumerate()
    {
        if mask & (1 << i) == 0 {
            continue;
        }
        let shift = if ink == 0 { -1 } else { 0 };
        let p = V((x + shift) as f32 * 0.30 * r, 0.058, z as f32 * 0.30 * r);
        let (width, depth) = if x == 0 { (0.31, 0.07) } else { (0.07, 0.31) };
        panel(m, p, width * r, depth * r, WHITE);
    }
}

fn mast(h: V) -> V {
    V(0.26 - h.0, 0., 0.35 - h.2)
}

fn hook(h: V) -> V {
    mast(h) + V((h.0 * 0.48).clamp(0.65, 1.1), 2.04, 0.)
}

/// The frame and supports never move and are uploaded only on an edit.
pub(crate) fn hardware(m: &mut Mesh, p: Pad) {
    let (yaw, h) = axes(p);
    let paint = INKS[p.ink as usize];
    m.at(p.anchor(), yaw, |m| {
        if p.kind == Kind::Bell {
            let foot = mast(h);
            let hook = hook(h);
            m.pole(foot, foot + Y * 2.21, 0.097, INK);
            m.taper(foot, foot + Y * 0.48, 0.21, 0.13, BUTTER, 8);
            m.pole(foot + Y * 1.48, hook - Y * 0.07, 0.055, INK);
            m.cuboid(
                (hook + foot + Y * 2.18) * 0.5,
                V(hook.0 - foot.0 + 0.41, 0.16, 0.22),
                INK,
            );
            m.cuboid(foot + Y * 2.18, V(0.30, 0.30, 0.30), paint);
            m.pole(hook - Y * 0.16, hook + Y * 0.21, 0.07, RED);
            for side in [-1., 1.] {
                m.cuboid(
                    V(0., 0.011, side * (h.2 - 0.28)),
                    V(h.0 * 1.2, 0.019, 0.12),
                    WHITE,
                );
            }
        } else {
            for s in [-1., 1.] {
                let start = X * (s * (h.0 - 0.11));
                m.cuboid(start - Y * 0.20, V(0.16, 0.34, 2. * h.2 - 0.2), INK);
                for z in [-1., 1.] {
                    let corner = start + Z * (z * (h.2 - 0.17));
                    m.cuboid(corner - Y * 0.32, V(0.35, 0.70, 0.36), paint);
                    m.cuboid(corner - Y * 0.12, V(0.37, 0.15, 0.37), WHITE);
                    m.cuboid(corner + Y * 0.055, V(0.28, 0.08, 0.28), BUTTER);
                }
            }
        }
    });
}

fn chime(m: &mut Mesh, h: V, age: f32) {
    let swing = if age < 1.2 {
        (age * 20.).sin() * 0.82 * (-age * 3.).exp()
    } else {
        0.
    };
    m.group(Transform::shift(hook(h)).roll(swing), |m| {
        m.pole(ZERO, -Y * 0.34, 0.042, INK);
        m.taper(-Y * 0.23, -Y * 0.42, 0.14, 0.275, BUTTER, 12);
        m.taper(-Y * 0.42, -Y * 0.76, 0.27, 0.32, 0xffac30, 12);
        m.taper(-Y * 0.54, -Y * 0.62, 0.31, 0.32, BUTTER, 12);
        m.taper(-Y * 0.76, -Y * 0.89, 0.32, 0.395, BUTTER, 12);
        m.taper(-Y * 0.89, -Y * 0.92, 0.35, 0.36, INK, 12);
        m.pole(-Y * 0.90, -Y * 1.10, 0.04, INK);
        m.taper(-Y * 1.04, -Y * 1.23, 0.13, 0.09, RED, 8);
    });
}

fn deck(m: &mut Mesh, h: V, paint: Color, age: f32) {
    let rise = (age / 0.32).clamp(0., 1.);
    // The thin upper sheet becomes solid immediately, in step with the
    // physics. The battens lift into place under it as the bell rings.
    m.cuboid(-Y * 0.05, V(h.0 * 2. - 0.15, 0.089, h.2 * 2. - 0.15), paint);
    let width = h.0 * 2. - 0.32;
    let n = (h.2 * 2.).round() as usize;
    for i in 0..n {
        let z = i as f32 + 0.5 - h.2;
        let lift = (rise * 1.6 - 0.6 * (z / h.2).abs()).clamp(0., 1.);
        let y = -0.18 - (1. - lift).powi(2) * 1.35;
        let ink = if i % 2 == 0 { tint(paint, 1.14) } else { paint };
        m.cuboid(V(0., y, z), V(width, 0.37, 0.94), ink);
        for s in [-1., 1.] {
            panel(m, V(s * (h.0 - 0.27), 0.007, z), 0.067, 0.33, WHITE);
        }
    }
}

// Hang the number on the lock while the span is open air. In particular,
// no plate floats in the middle where it could be mistaken for a foothold.
fn lock(m: &mut Mesh, h: V, ink: u8) {
    let scale = h.0.min(h.2).clamp(0., 1.5) * 0.72;
    let edge = X * (h.0 - 0.20);
    m.group(Transform::shift(edge).scale(V(scale, scale, scale)), |m| {
        m.cuboid(Y * 0.16, V(0.12, 0.5, 0.18), INK);
        for s in [-1., 1.] {
            let x = s * 0.31;
            m.cuboid(V(x, 1.34, 0.), V(0.13, 0.54, 0.13), INK);
            m.cuboid(V(x, 1.39, 0.012), V(0.11, 0.43, 0.14), BUTTER);
        }
        m.cuboid(V(0., 1.58, 0.), V(0.69, 0.13, 0.15), BUTTER);
        m.cuboid(Y * 0.77, V(1.08, 0.98, 0.19), INK);
        for turn in [0., 2. * FRAC_PI_2] {
            m.group(Transform::shift(Y * 0.77).yaw(turn).pitch(FRAC_PI_2), |m| {
                panel(m, Y * 0.096, 0.51, 0.46, INKS[ink as usize]);
                panel(m, Y * 0.101, 0.437, 0.394, INK);
                m.group(Transform::shift(Y * 0.05), |m| digit(m, ink, 0.49));
            });
        }
    });
}

fn frame(m: &mut Mesh, h: V, paint: Color) {
    for s in [-1., 1.] {
        for i in -2..=2 {
            let delta = i as f32 * 0.37;
            panel(
                m,
                V(s * (h.0 - 0.11), 0.012, delta * h.2),
                0.097,
                h.2 * 0.11,
                paint,
            );
            panel(
                m,
                V(delta * h.0, 0.012, s * (h.2 - 0.11)),
                h.0 * 0.11,
                0.097,
                paint,
            );
        }
    }
}

fn ripple(m: &mut Mesh, r: f32, age: f32) {
    let life = age / 0.6;
    if !(0.0..1.).contains(&life) {
        return;
    }
    let distance = r * (0.36 + life * 1.20);
    let point = |angle: f32, rad: f32| V(rad * angle.sin(), 0.12 + life * 0.5, rad * angle.cos());
    for i in 0..18 {
        let a = TAU * i as f32 / 18.;
        let b = TAU * (i + 1) as f32 / 18.;
        let inner = distance * (0.90 + life * 0.10);
        m.quad(
            point(a, inner),
            point(a, distance),
            point(b, distance),
            point(b, inner),
            BUTTER,
        );
    }
}

pub(crate) fn moving(m: &mut Mesh, p: Pad, active: u8, age: f32) {
    let (yaw, h) = axes(p);
    let paint = INKS[p.ink as usize];
    let on = p.channel() & active != 0;
    m.at(p.anchor(), yaw, |m| {
        if p.kind == Kind::Bell {
            chime(m, h, age);
        } else if on {
            deck(m, h, paint, age);
        } else {
            frame(m, h, paint);
            lock(m, h, p.ink);
        }
        if on {
            m.style = 1;
            ripple(m, h.0.min(h.2), age);
        }
    });
    if !on && p.kind == Kind::Bridge {
        return;
    }
    // The digits stay north-up when a player rotates the deck.
    let r = (h.0.min(h.2) * 0.56).min(1.21);
    m.at(p.anchor(), 0., |m| {
        number(m, p.ink, r, if on { BUTTER } else { WHITE })
    });
}

/// Editor only. A dotted arch makes the painted pairing visible across a gap.
pub(crate) fn links(m: &mut Mesh, course: &Course, source: Pad) {
    let other = match source.kind {
        Kind::Bell => Kind::Bridge,
        Kind::Bridge => Kind::Bell,
        _ => return,
    };
    let color = INKS[source.ink as usize];
    m.group(Transform::ORIGIN, |m| {
        m.style = 1;
        for target in course
            .pads
            .iter()
            .filter(|q| q.kind == other && q.ink == source.ink)
        {
            let delta = target.anchor() - source.anchor();
            let side = if delta.0.abs() > delta.2.abs() { Z } else { X };
            let tip = |p: Pad| p.anchor() + Y * 0.24 + side * (p.half().dot(side) * 0.69);
            let start = tip(source);
            let span = tip(*target) - start;
            let height = (span.length() * 0.16).clamp(1.12, 4.);
            let point =
                |t: f32| start + span * t + (Y * height + side * 0.49) * (4. * t * (1. - t));
            let n = (span.length() / 0.72).clamp(6., 28.) as usize;
            for i in 0..n {
                let a = i as f32 / n as f32;
                let b = (i as f32 + 0.65) / n as f32;
                m.taper(
                    point(a),
                    point(b),
                    0.13,
                    0.13,
                    if i % 2 == 0 { INK } else { color },
                    4,
                );
            }
        }
    });
}
