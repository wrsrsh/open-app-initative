//! Low-poly meshes for the browser renderer. Positions are y-up, local forward
//! is -Z. Packed normals and paint keep a triangle vertex at twenty bytes.
use crate::math::*;
use std::f32::consts::{FRAC_PI_2, PI, TAU};

pub type Color = u32;
pub const INK: Color = 0x243559;
pub const WHITE: Color = 0xfff9e5;
pub const BUTTER: Color = 0xffd04b;
pub const RED: Color = 0xff565f;
pub const AQUA: Color = 0x29cfcb;
pub const BLUE: Color = 0x3970df;

pub fn tint(rgb: Color, shade: f32) -> Color {
    let channel = |s: u32| (((rgb >> s) & 255) as f32 * shade).round().min(255.) as u32;
    (channel(16) << 16) | (channel(8) << 8) | channel(0)
}

#[derive(Clone, Copy)]
pub struct Transform {
    p: V,
    x: V,
    y: V,
    z: V,
}
impl Transform {
    pub const ORIGIN: Self = Self {
        p: ZERO,
        x: X,
        y: Y,
        z: Z,
    };
    pub fn shift(p: V) -> Self {
        Self { p, ..Self::ORIGIN }
    }
    pub fn yaw(mut self, a: f32) -> Self {
        let (s, c) = a.sin_cos();
        (self.x, self.z) = (self.x * c + self.z * s, self.z * c - self.x * s);
        self
    }
    pub fn roll(mut self, a: f32) -> Self {
        let (s, c) = a.sin_cos();
        (self.x, self.y) = (self.x * c + self.y * s, self.y * c - self.x * s);
        self
    }
    pub fn pitch(mut self, a: f32) -> Self {
        let (s, c) = a.sin_cos();
        (self.y, self.z) = (self.y * c + self.z * s, self.z * c - self.y * s);
        self
    }
    pub fn scale(mut self, v: V) -> Self {
        self.x = self.x * v.0;
        self.y = self.y * v.1;
        self.z = self.z * v.2;
        self
    }
    fn dir(self, a: V) -> V {
        self.x * a.0 + self.y * a.1 + self.z * a.2
    }
    fn point(self, a: V) -> V {
        self.p + self.dir(a)
    }
    fn nested(self, b: Self) -> Self {
        Self {
            p: self.point(b.p),
            x: self.dir(b.x),
            y: self.dir(b.y),
            z: self.dir(b.z),
        }
    }
}

#[repr(C)]
#[derive(Clone, Copy)]
pub struct Vertex {
    position: [f32; 3],
    normal: [i8; 4],
    color: [u8; 4],
}
const _: () = assert!(std::mem::size_of::<Vertex>() == 20);

pub struct Mesh {
    pub vertices: Vec<Vertex>,
    transform: Transform,
    normals: Transform,
    pub style: i8,
}
impl Default for Mesh {
    fn default() -> Self {
        Self {
            vertices: vec![],
            transform: Transform::ORIGIN,
            normals: Transform::ORIGIN,
            style: 0,
        }
    }
}

impl Mesh {
    pub fn group(&mut self, local: Transform, build: impl FnOnce(&mut Self)) {
        let prior = (self.transform, self.normals, self.style);
        self.transform = self.transform.nested(local);
        // For these rotation-and-scale groups the inverse transpose is the
        // reciprocal scale of each basis vector, followed by its rotation.
        let reciprocal = |axis: V| axis / axis.dot(axis).max(0.000001);
        self.normals = self.normals.nested(Transform {
            p: ZERO,
            x: reciprocal(local.x),
            y: reciprocal(local.y),
            z: reciprocal(local.z),
        });
        build(self);
        (self.transform, self.normals, self.style) = prior;
    }
    pub fn at(&mut self, center: V, angle: f32, build: impl FnOnce(&mut Self)) {
        self.group(Transform::shift(center).yaw(angle), build);
    }
    fn vertex(&mut self, p: V, n: V, c: Color) {
        let V(x, y, z) = self.normals.dir(n).unit() * 127.;
        self.vertices.push(Vertex {
            position: self.transform.point(p).array(),
            normal: [x as i8, y as i8, z as i8, self.style],
            color: [(c >> 16) as u8, (c >> 8) as u8, c as u8, 255],
        });
    }
    pub fn tri(&mut self, a: V, b: V, c: V, color: Color) {
        let n = (b - a).cross(c - a).unit();
        self.tri_n(a, b, c, n, color);
    }
    pub fn tri_n(&mut self, a: V, b: V, c: V, n: V, color: Color) {
        for p in [a, b, c] {
            self.vertex(p, n, color);
        }
    }
    pub fn quad(&mut self, a: V, b: V, c: V, d: V, color: Color) {
        let n = (b - a).cross(c - a).unit();
        self.tri_n(a, b, c, n, color);
        self.tri_n(a, c, d, n, color);
    }
    fn surface(&mut self, shape: [V; 4], normals: [V; 4], c: Color) {
        for i in [0, 1, 2, 0, 2, 3] {
            self.vertex(shape[i], normals[i], c);
        }
    }

    pub fn cuboid(&mut self, center: V, size: V, color: Color) {
        let x = X * (size.0 * 0.5);
        let y = Y * (size.1 * 0.5);
        let z = Z * (size.2 * 0.5);
        for (r, u, offset) in [
            (x, -z, y),
            (x, z, -y),
            (x, y, z),
            (-x, y, -z),
            (-z, y, x),
            (z, y, -x),
        ] {
            let p = center + offset;
            self.quad(p - r - u, p + r - u, p + r + u, p - r + u, color);
        }
    }

    /// A rounded rectangle with a bevel across the top shoulder.
    pub fn soft_box(&mut self, center: V, size: V, radius: f32, color: Color) {
        let half = size * 0.5;
        let r = radius.min(half.0).min(half.2);
        let bevel = (r * 0.6).min(half.1 * 0.8).min(0.13);
        let count = 16;
        let mut ring = [(ZERO, ZERO); 16];
        for (i, entry) in ring.iter_mut().enumerate() {
            let corner = i / 4;
            let sx = if corner == 0 || corner == 3 { 1. } else { -1. };
            let sz = if corner < 2 { 1. } else { -1. };
            let angle = FRAC_PI_2 * (corner as f32 + (i % 4) as f32 / 3.);
            let (s, c) = angle.sin_cos();
            let n = V(c, 0., s);
            *entry = (
                center + V(sx * (half.0 - r), 0., sz * (half.2 - r)) + n * r,
                n,
            );
        }
        let bottom = center - Y * half.1;
        let top = center + Y * half.1;
        for i in 0..count {
            let (a, na) = ring[i];
            let (b, nb) = ring[(i + 1) % count];
            let a0 = a - Y * half.1;
            let b0 = b - Y * half.1;
            let a1 = a + Y * (half.1 - bevel);
            let b1 = b + Y * (half.1 - bevel);
            let a2 = a + Y * half.1 - na * bevel;
            let b2 = b + Y * half.1 - nb * bevel;
            self.tri_n(bottom, a0, b0, -Y, color);
            self.surface([a0, a1, b1, b0], [na, na, nb, nb], color);
            self.surface([a1, a2, b2, b1], [na + Y, Y, Y, nb + Y], color);
            self.tri_n(top, b2, a2, Y, color);
        }
    }

    pub fn ball(&mut self, p: V, r: V, c: Color, sides: usize) {
        let bands = sides / 2;
        let mut ring = Vec::with_capacity(sides);
        for i in 0..sides {
            let (s, d) = (TAU * i as f32 / sides as f32).sin_cos();
            ring.push(X * d + Z * s);
        }
        let sample = |n: V| p + V(n.0 * r.0, n.1 * r.1, n.2 * r.2);
        let normal = |n: V| V(n.0 / r.0, n.1 / r.1, n.2 / r.2);
        for j in 0..bands {
            let (v0, u0) = (PI * j as f32 / bands as f32 - FRAC_PI_2).sin_cos();
            let (v1, u1) = (PI * (j + 1) as f32 / bands as f32 - FRAC_PI_2).sin_cos();
            for i in 0..sides {
                let a = ring[i];
                let b = ring[(i + 1) % sides];
                let q = [
                    a * u0 + Y * v0,
                    a * u1 + Y * v1,
                    b * u1 + Y * v1,
                    b * u0 + Y * v0,
                ];
                self.surface(q.map(sample), q.map(normal), c);
            }
        }
    }

    /// Tapered strut or disc with smoothly shaded sides and flat end caps.
    pub fn taper(&mut self, a: V, b: V, r0: f32, r1: f32, c: Color, sides: usize) {
        let dir = (b - a).unit();
        let x = dir.cross(if dir.1.abs() < 0.96 { Y } else { Z }).unit();
        let z = dir.cross(x).unit();
        let mut n = x;
        let rise = (r0 - r1) / (b - a).length().max(0.00001);
        for i in 1..=sides {
            let (s, d) = (TAU * i as f32 / sides as f32).sin_cos();
            let v = x * d + z * s;
            let a0 = a + n * r0;
            let a1 = a + v * r0;
            let b0 = b + n * r1;
            let b1 = b + v * r1;
            let na = n + dir * rise;
            let nb = v + dir * rise;
            self.tri_n(a, a1, a0, -dir, c);
            self.tri_n(b, b0, b1, dir, c);
            self.surface([a0, a1, b1, b0], [na, nb, nb, na], c);
            n = v;
        }
    }

    pub fn pole(&mut self, a: V, b: V, r: f32, c: Color) {
        self.taper(a, b, r, r, c, 8);
    }

    pub fn arc(&mut self, p: V, u: V, v: V, radius: f32, thick: f32, c: Color) {
        let mut a = p + u * radius;
        for i in 1..=20 {
            let (s, d) = (i as f32 * TAU / 20.).sin_cos();
            let b = p + (u * d + v * s) * radius;
            self.pole(a, b, thick, c);
            a = b;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{
        pads,
        yard::{Kind, Pad},
    };

    #[test]
    fn starting_line_and_direction_marks_face_up_after_rotation() {
        let point = |v: &Vertex| {
            let [x, y, z] = v.position;
            V(x, y, z)
        };
        for turn in 0..4 {
            let p = Pad::new(Kind::Start, 0, 0, 0, 8, 8, 0).turn(turn);
            let mut m = Mesh::default();
            pads::platform(&mut m, p, ZERO, 0.);
            let mut count = 0;
            for tri in m.vertices.as_chunks::<3>().0 {
                let (a, b, c) = (point(&tri[0]), point(&tri[1]), point(&tri[2]));
                // The start checks and chevrons are thin sheets on the deck.
                if (a.1 == 0.014 || a.1 == 0.024) && a.1 == b.1 && b.1 == c.1 {
                    assert!((b - a).cross(c - a).1 > 0.);
                    count += 1;
                }
            }
            assert_eq!(count, 88);
        }
    }
}
