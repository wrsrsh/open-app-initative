//! Flight Lab's line is a sequence of physical samples, with the jump
//! cue on the platform and a separate outline around the actual goal.
use super::Chart;
use crate::{math::*, mesh::*, pads, yard::*};

impl Chart {
    pub(crate) fn time(&self, clock: f32, animate: bool) -> f32 {
        if animate {
            ((clock * 0.76) % (self.seconds + 1.) - 0.42).clamp(0., self.seconds)
        } else {
            self.jump_at + (self.seconds - self.jump_at) * 0.54
        }
    }

    pub(crate) fn draw(&self, m: &mut Mesh, c: &Course, phase: f32, preview: bool) {
        let target = c.pads[self.leg.to()];
        let source = c.pads[self.leg.from()];
        let color = if self.arrived { 0x158eff } else { 0xff603d };
        let paint = if self.arrived { 0x19e5b0 } else { BUTTER };
        m.style = 1;
        let outline = |m: &mut Mesh, p: Pad, ink: Color| {
            if p.kind == Kind::Hoop {
                let normal = p.heading();
                let tangent = normal.cross(Y);
                m.arc(p.anchor(), tangent, Y, p.ring_radius() + 0.15, 0.08, ink);
            } else {
                m.group(Transform::shift(p.center(phase) - p.anchor()), |m| {
                    pads::outline(m, p, ink)
                });
            }
        };
        outline(m, target, paint);
        if preview {
            outline(m, source, INK);
        }
        // The rings stay in world space. They mark the same point in time
        // even if the courier takes off from a moving shuttle.
        let point = self.takeoff + Y * 0.105;
        m.arc(point, X, Z, 0.54, 0.089, INK);
        m.arc(point + Y * 0.04, X, Z, 0.54, 0.06, BUTTER);
        let d = (-Z).rotate_y(self.leg.yaw());
        for sign in [-1., 1.] {
            let q = point + d * 0.15 + Y * 0.045;
            let p = q - d * 0.29 + d.cross(Y) * 0.18 * sign;
            m.pole(p, q, 0.065, BUTTER);
            // Keep the takeoff visible on both sides of the courier.
            if !preview && self.jump_at > 0. {
                let side = d.cross(Y) * sign;
                for width in [1.06, 1.51] {
                    let head = point + side * width;
                    for step in [-1., 1.] {
                        let tail = head + side * 0.26 + d * (0.24 * step);
                        m.pole(head, tail, 0.10, INK);
                        m.pole(head + Y * 0.06, tail + Y * 0.06, 0.076, BUTTER);
                    }
                }
            }
        }
        if preview {
            for (i, pair) in self.path.windows(2).enumerate() {
                let a = pair[0].feet + Y * 0.15;
                let b = pair[1].feet + Y * 0.15;
                if (b - a).length() < 0.008 {
                    continue;
                }
                let bar = if i % 3 == 0 { INK } else { color };
                m.taper(a, b, 0.071, 0.071, bar, 6);
                if i % 3 == 0 {
                    m.ball(a, V(0.13, 0.13, 0.13), WHITE, 6);
                }
            }
            if let Some(end) = self.path.last() {
                let p = end.feet + Y * 0.16;
                if self.arrived {
                    m.arc(p, X, Z, 0.41, 0.074, INK);
                    m.taper(p, p + Y * 0.026, 0.34, 0.34, paint, 16);
                } else {
                    let side = d.cross(Y);
                    for sign in [-1., 1.] {
                        let q = d * 0.29 + Y * (sign * 0.29);
                        m.pole(p - q, p + q, 0.085, RED);
                        let q = side * 0.29 + Y * (sign * 0.29);
                        m.pole(p - q, p + q, 0.085, RED);
                    }
                }
            }
        } else {
            // A sparse row of reference points keeps the view clear during
            // play. The courier remains free to fly a different approach.
            for sample in self.path.iter().step_by(4) {
                m.ball(sample.feet + Y * 0.14, V(0.089, 0.089, 0.089), color, 6);
            }
        }
        m.style = 0;
    }
}
