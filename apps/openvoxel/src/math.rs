use std::ops::{Add, Mul, Sub};

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Vec3(pub f32, pub f32, pub f32);
impl Add for Vec3 {
    type Output = Self;
    fn add(self, b: Self) -> Self {
        Self(self.0 + b.0, self.1 + b.1, self.2 + b.2)
    }
}
impl Sub for Vec3 {
    type Output = Self;
    fn sub(self, b: Self) -> Self {
        self + b * (-1.0)
    }
}
impl Mul<f32> for Vec3 {
    type Output = Self;
    fn mul(self, t: f32) -> Self {
        Self(self.0 * t, self.1 * t, self.2 * t)
    }
}
impl Vec3 {
    pub fn cell(self) -> Cell {
        Cell(
            self.0.floor() as i32,
            self.1.floor() as i32,
            self.2.floor() as i32,
        )
    }
    pub fn length_sq(self) -> f32 {
        self.0 * self.0 + self.1 * self.1 + self.2 * self.2
    }
    pub fn array(self) -> [f32; 3] {
        [self.0, self.1, self.2]
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Default)]
pub struct Cell(pub i32, pub i32, pub i32);

impl Cell {
    pub fn base(self) -> Vec3 {
        Vec3(self.0 as f32, self.1 as f32, self.2 as f32)
    }
    pub fn center(self) -> Vec3 {
        self.base() + Vec3(0.5, 0.5, 0.5)
    }
}
impl Add for Cell {
    type Output = Self;
    fn add(self, b: Self) -> Self {
        Self(self.0 + b.0, self.1 + b.1, self.2 + b.2)
    }
}
impl Mul<i32> for Cell {
    type Output = Self;
    fn mul(self, t: i32) -> Self {
        Self(self.0 * t, self.1 * t, self.2 * t)
    }
}

pub fn mix(a: f32, b: f32, t: f32) -> f32 {
    a + (b - a) * t
}
pub fn smooth(t: f32) -> f32 {
    let x = t.clamp(0.0, 1.0);
    x * x * (3.0 - 2.0 * x)
}

pub fn hash(seed: u32, x: i32, z: i32) -> u32 {
    let mut h = seed ^ (x as u32).wrapping_mul(0x9e3779b1) ^ (z as u32).wrapping_mul(0x243f6a89);
    h = (h ^ (h >> 16)).wrapping_mul(0x7feb352d);
    h = (h ^ (h >> 15)).wrapping_mul(0x846ca68b);
    h ^ (h >> 16)
}

pub fn noise(seed: u32, x: f32, z: f32, period: f32) -> f32 {
    let (x, z) = (x / period, z / period);
    let (i, j) = (x.floor() as i32, z.floor() as i32);
    let (s, t) = (smooth(x - i as f32), smooth(z - j as f32));
    let f = |a, b| (hash(seed, a, b) >> 8) as f32 * (2.0 / 16777216.0) - 1.0;
    mix(
        mix(f(i, j), f(i + 1, j), s),
        mix(f(i, j + 1), f(i + 1, j + 1), s),
        t,
    )
}
