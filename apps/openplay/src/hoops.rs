//! Wind hoops. The striped wooden ring uploads with the static course.
//! Only the streamers, moving glints and hit burst change during a race.
use crate::{
    math::*,
    mesh::*,
    pads::{INKS, diamond},
    yard::Pad,
};
use std::f32::consts::{FRAC_PI_2, TAU};

fn circle(t: f32) -> V {
    let (s, c) = t.sin_cos();
    V(c, s, 0.)
}

pub fn frame(m: &mut Mesh, p: Pad, paint: Color) {
    m.at(p.anchor(), p.turn as f32 * FRAC_PI_2, |m| {
        let radius = p.ring_radius();
        let inner = radius - 0.29;
        let profile = [
            (radius, -0.13),
            (radius, 0.13),
            (radius - 0.08, 0.21),
            (inner + 0.045, 0.21),
            (inner, 0.13),
            (inner, -0.13),
            (inner + 0.045, -0.21),
            (radius - 0.08, -0.21),
        ];
        let cross = |a: V| profile.map(|(r, d)| a * r + Z * d);
        let mut left = cross(X);
        for i in 1..=32 {
            let right = cross(circle(i as f32 * TAU / 32.));
            let panel = if i % 4 == 0 { WHITE } else { paint };
            let cap = if i % 4 == 0 { paint } else { tint(paint, 1.14) };
            for (j, ink) in [INK, cap, panel, BUTTER, WHITE, BUTTER, panel, cap]
                .into_iter()
                .enumerate()
            {
                let k = (j + 1) % profile.len();
                m.quad(left[j], right[j], right[k], left[k], ink);
            }
            left = right;
        }
        for side in [-1., 1.] {
            let pin = X * (side * (radius - 0.15));
            m.taper(pin - Z * 0.27, pin + Z * 0.27, 0.28, 0.28, INK, 8);
            for front in [-1., 1.] {
                diamond(m, pin + Z * (0.28 * front), 0.21, BUTTER);
            }
        }
    });
}

pub fn wind(m: &mut Mesh, p: Pad, seconds: f32, age: f32) {
    m.at(p.anchor(), p.turn as f32 * FRAC_PI_2, |m| {
        let radius = p.ring_radius();
        let depth = if p.turn.is_multiple_of(2) {
            p.half().2
        } else {
            p.half().0
        };
        let paint = INKS[p.ink as usize];
        // Each strip is a folded sail, catching wind along the hoop axis.
        for side in [-1., 1.] {
            let edge = |n: usize| {
                let u = n as f32 / 7.;
                let wave = (u * 7. - seconds * 5. + side).sin();
                let center = V(
                    (radius - 0.15) * side + 0.25 * wave * u,
                    -u * radius * 0.5 + wave * u * 0.25,
                    -depth * u,
                );
                let width = X * (0.18 - 0.11 * u) + Z * (0.05 * wave);
                (center - width, center + width)
            };
            let mut a = edge(0);
            for n in 1..=7 {
                let b = edge(n);
                let color = if n == 2 || n == 6 { WHITE } else { paint };
                m.quad(a.0, a.1, b.1, b.0, color);
                m.quad(a.0, b.0, b.1, a.1, color);
                a = b;
            }
        }
        m.style = 1;
        let hit = (1. - age * 1.5).clamp(0., 1.);
        for i in 0..12 {
            let angle = i as f32 * TAU / 12. + seconds * 0.89;
            let point = circle(angle) * (radius - 0.48 + hit * 0.72);
            let q = point + Z * (0.23 * (angle * 2. + seconds).cos());
            let paint = if i % 2 == 0 { 0x72ffef } else { WHITE };
            diamond(m, q, 0.078 + hit * 0.19, paint);
            if hit > 0. {
                let spark = circle(angle) * (radius + (1. - hit) * 1.95);
                diamond(m, spark, hit * 0.25, BUTTER);
            }
        }
    });
}
