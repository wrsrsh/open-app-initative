use std::ops::{Add, AddAssign, Div, Mul, Neg, Sub};

#[derive(Default, Clone, Copy, Debug, PartialEq)]
#[repr(C)]
pub struct V(pub f32, pub f32, pub f32);

pub const X: V = V(1., 0., 0.);
pub const Y: V = V(0., 1., 0.);
pub const Z: V = V(0., 0., 1.);
pub const ZERO: V = V(0., 0., 0.);

impl Add for V {
    type Output = Self;
    fn add(self, b: Self) -> Self {
        Self(self.0 + b.0, self.1 + b.1, self.2 + b.2)
    }
}
impl AddAssign for V {
    fn add_assign(&mut self, b: Self) {
        *self = *self + b;
    }
}
impl Mul<f32> for V {
    type Output = Self;
    fn mul(self, t: f32) -> Self {
        Self(self.0 * t, self.1 * t, self.2 * t)
    }
}
impl Div<f32> for V {
    type Output = Self;
    fn div(self, t: f32) -> Self {
        Self(self.0 / t, self.1 / t, self.2 / t)
    }
}
impl Sub for V {
    type Output = Self;
    fn sub(self, b: Self) -> Self {
        Self(self.0 - b.0, self.1 - b.1, self.2 - b.2)
    }
}
impl Neg for V {
    type Output = Self;
    fn neg(self) -> Self {
        self * (-1.)
    }
}

impl V {
    pub fn array(self) -> [f32; 3] {
        [self.0, self.1, self.2]
    }
    pub fn dot(self, b: Self) -> f32 {
        self.0 * b.0 + self.1 * b.1 + self.2 * b.2
    }
    pub fn cross(self, b: Self) -> Self {
        Self(
            self.1 * b.2 - self.2 * b.1,
            self.2 * b.0 - self.0 * b.2,
            self.0 * b.1 - self.1 * b.0,
        )
    }
    pub fn length(self) -> f32 {
        self.dot(self).sqrt()
    }
    pub fn flat(self) -> Self {
        Self(self.0, 0., self.2)
    }
    pub fn unit(self) -> Self {
        self / self.length().max(0.00001)
    }
    pub fn rotate_y(self, angle: f32) -> Self {
        let (s, c) = angle.sin_cos();
        Self(self.0 * c - self.2 * s, self.1, self.0 * s + self.2 * c)
    }
    pub fn towards(self, target: Self, step: f32) -> Self {
        let d = target - self;
        let t = step / d.length().max(0.00001);
        self + d * t.min(1.)
    }
}

pub fn smooth(t: f32) -> f32 {
    let x = t.clamp(0., 1.);
    x * x * (3. - 2. * x)
}
pub fn lerp(a: f32, b: f32, t: f32) -> f32 {
    a + (b - a) * t
}

pub struct Seed(pub u32);
impl Seed {
    pub fn roll(&mut self) -> u32 {
        self.0 = self.0.wrapping_mul(1664525).wrapping_add(1013904223);
        let a = self.0 ^ (self.0 >> 17);
        a.wrapping_mul(0x27d4eb2d)
    }
    pub fn unit(&mut self) -> f32 {
        (self.roll() >> 8) as f32 / 16777216.
    }
}
