//! A yard is a bounded list of floating pads. Coordinates are whole horizontal
//! units and half-height steps. Flag order follows the list, independent of view.
use crate::math::*;

pub const LIMIT: usize = 180;
pub const BOUND: i16 = 72;
pub const MIN_H: i16 = -12;
pub const MAX_H: i16 = 48;
pub const COLORS: u8 = 8;
pub const THEMES: u8 = 4;
pub const REACH: f32 = 7.6;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u8)]
pub enum Kind {
    Deck,
    Spring,
    Shuttle,
    Flag,
    Paper,
    Draft,
    Boost,
    Start,
    Gate,
    Balloon,
    Koi,
    Mill,
    Hoop,
    Tide,
    Bell,
    Bridge,
}
impl Kind {
    pub const ALL: [Kind; 16] = [
        Kind::Deck,
        Kind::Spring,
        Kind::Shuttle,
        Kind::Flag,
        Kind::Paper,
        Kind::Draft,
        Kind::Boost,
        Kind::Start,
        Kind::Gate,
        Kind::Balloon,
        Kind::Koi,
        Kind::Mill,
        Kind::Hoop,
        Kind::Tide,
        Kind::Bell,
        Kind::Bridge,
    ];
    pub fn scenic(self) -> bool {
        matches!(self, Kind::Balloon | Kind::Koi | Kind::Mill)
    }
    pub fn airborne(self) -> bool {
        self.scenic() || self == Kind::Hoop
    }
    pub fn endpoint(self) -> bool {
        matches!(self, Kind::Start | Kind::Gate)
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Pad {
    pub kind: Kind,
    pub x: i16,
    pub z: i16,
    pub h: i16,
    pub w: u8,
    pub d: u8,
    pub ink: u8,
    pub turn: u8,
    pub ribbon: bool,
}
impl Pad {
    pub fn new(kind: Kind, x: i16, z: i16, h: i16, w: u8, d: u8, ink: u8) -> Self {
        Self {
            kind,
            x,
            z,
            h,
            w,
            d,
            ink,
            turn: 0,
            ribbon: false,
        }
    }
    pub fn ribbon(mut self) -> Self {
        self.ribbon = true;
        self
    }
    pub fn turn(mut self, direction: u8) -> Self {
        self.turn = direction;
        self
    }
    pub fn top(self) -> f32 {
        self.h as f32 * 0.5
    }
    pub fn anchor(self) -> V {
        V(self.x as f32, self.top(), self.z as f32)
    }
    pub fn heading(self) -> V {
        [-Z, X, Z, -X][(self.turn % 4) as usize]
    }
    pub fn half(self) -> V {
        V(self.w as f32 * 0.5, 0., self.d as f32 * 0.5)
    }
    pub fn travel(self) -> V {
        if self.kind == Kind::Tide {
            Y * 2.
        } else if self.kind == Kind::Shuttle {
            if self.turn.is_multiple_of(2) {
                X * 2.
            } else {
                Z * 2.
            }
        } else {
            ZERO
        }
    }
    /// A four-second tide. Quarter turns change which second of the
    /// cycle the lift starts on, without enlarging the swept footprint.
    pub fn center(self, seconds: f32) -> V {
        if self.kind == Kind::Tide {
            let angle = (seconds + self.turn as f32) * std::f32::consts::FRAC_PI_2;
            self.anchor() - self.travel() * angle.cos()
        } else if self.kind == Kind::Shuttle {
            self.anchor() + self.travel() * (seconds * 1.62 + self.x as f32 * 0.41).sin()
        } else {
            self.anchor()
        }
    }
    pub fn spans(self, p: V, center: V, pad: f32) -> bool {
        let delta = p - center;
        let r = self.half();
        delta.0.abs() <= r.0 + pad && delta.2.abs() <= r.2 + pad
    }
    pub fn valid(self) -> bool {
        (2..=14).contains(&self.w)
            && (2..=14).contains(&self.d)
            && self.turn < 4
            && self.ink < COLORS
            && (MIN_H..=MAX_H).contains(&self.h)
            && (-BOUND..=BOUND).contains(&self.x)
            && (-BOUND..=BOUND).contains(&self.z)
    }
    /// Scenery is centered on the grid point. Horizontal dimensions drive
    /// vertical scale, so very wide models still have a visible side view.
    pub fn clearance(self) -> f32 {
        let size = (self.w as f32 * self.d as f32).sqrt();
        match self.kind {
            Kind::Hoop => self.ring_radius(),
            Kind::Tide => 1.5 + self.travel().1,
            Kind::Balloon => size * 0.84,
            Kind::Koi => size * 0.30,
            Kind::Mill => size * 0.78,
            _ => 1.5,
        }
    }

    // Rotation swaps both the hoop's plane and its width/depth sliders.
    pub fn ring_radius(self) -> f32 {
        if self.turn.is_multiple_of(2) {
            self.half().0
        } else {
            self.half().2
        }
    }

    /// Sweep the courier's body center through the circular opening. Entering
    /// the surrounding box or gliding alongside the hoop does not count.
    pub fn crossing(self, from: V, to: V) -> Option<V> {
        let axis = self.heading();
        let p = from + Y * 0.84 - self.anchor();
        let d = to - from;
        let start = p.dot(axis);
        let along = d.dot(axis);
        if start == 0. || start.signum() == along.signum() || along.abs() < start.abs() {
            return None;
        }
        let offset = p - d * (start / along);
        let radius = self.ring_radius() - 0.29;
        (offset.dot(offset) <= radius * radius).then(|| axis * along.signum())
    }

    /// Intersect an ellipsoid around a prop instead of a flat platform.
    /// Picking a balloon near the top works even at a low camera angle.
    fn pick_prop(self, origin: V, ray: V) -> Option<f32> {
        let h = self.half();
        let scale = |v: V| V(v.0 / h.0, v.1 / self.clearance(), v.2 / h.2);
        let p = scale(origin - self.anchor());
        let d = scale(ray);
        let a = d.dot(d);
        let b = p.dot(d);
        let c = p.dot(p) - 1.;
        let discriminant = b * b - a * c;
        if discriminant < 0. || a <= 0. {
            return None;
        }
        let t = (-b - discriminant.sqrt()) / a;
        (t >= 0.).then_some(t)
    }

    pub fn overlaps(self, other: Self) -> bool {
        let a = self.half() + self.travel();
        let b = other.half() + other.travel();
        let d = self.anchor() - other.anchor();
        d.0.abs() < a.0 + b.0
            && d.2.abs() < a.2 + b.2
            && d.1.abs() < self.clearance() + other.clearance()
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Course {
    pub name: String,
    pub theme: u8,
    pub pads: Vec<Pad>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u8)]
pub enum Error {
    None,
    Outside,
    Crowded,
    Endpoint,
    Capacity,
    NoSelection,
    EmptyHistory,
    BadName,
    Invalid,
    Damaged,
    Fixed,
    Budget,
    WrongPart,
}

impl Course {
    pub fn new(name: &str, theme: u8, pads: Vec<Pad>) -> Self {
        Self {
            name: name.to_owned(),
            theme,
            pads,
        }
    }
    pub fn start(&self) -> usize {
        self.pads
            .iter()
            .position(|p| p.kind == Kind::Start)
            .unwrap_or(0)
    }
    pub fn goal(&self) -> usize {
        self.pads
            .iter()
            .position(|p| p.kind == Kind::Gate)
            .unwrap_or(0)
    }
    pub fn flags(&self) -> Vec<usize> {
        self.pads
            .iter()
            .enumerate()
            .filter_map(|(i, p)| (p.kind == Kind::Flag).then_some(i))
            .collect()
    }
    pub fn ribbons(&self) -> usize {
        self.pads.iter().filter(|p| p.ribbon).count()
    }

    pub fn check_pad(&self, pad: Pad, replace: Option<usize>) -> Result<(), Error> {
        if pad.kind.scenic() && pad.ribbon {
            return Err(Error::Invalid);
        }
        if !pad.valid() {
            return Err(Error::Outside);
        }
        if self.pads.len() >= LIMIT && replace.is_none() {
            return Err(Error::Capacity);
        }
        for (i, p) in self.pads.iter().enumerate() {
            if Some(i) != replace && pad.overlaps(*p) {
                return Err(Error::Crowded);
            }
        }
        Ok(())
    }

    pub fn validate(&self) -> Result<(), Error> {
        if self.name.trim().is_empty()
            || self.name.chars().count() > 28
            || self.name.chars().any(char::is_control)
        {
            return Err(Error::BadName);
        }
        if self.theme >= THEMES || self.pads.len() > LIMIT || self.pads.len() < 2 {
            return Err(Error::Invalid);
        }
        for kind in [Kind::Start, Kind::Gate] {
            if self.pads.iter().filter(|p| p.kind == kind).count() != 1 {
                return Err(Error::Endpoint);
            }
        }
        for (i, &pad) in self.pads.iter().enumerate() {
            self.check_pad(pad, Some(i))?;
        }
        Ok(())
    }

    /// A conservative hint for builders. This is a coarse graph of possible
    /// jumps, not a guarantee that a moving course can be finished.
    pub fn isolated(&self) -> Option<usize> {
        let mut arrived = vec![false; self.pads.len()];
        // A bridge may be close enough to jump to before a different path
        // reaches its bell. Keep that edge until its channel becomes live.
        let mut pending = vec![false; self.pads.len()];
        let mut active = 0u8;
        let mut queue = vec![self.start()];
        arrived[queue[0]] = true;
        while let Some(i) = queue.pop() {
            let a = self.pads[i];
            if a.kind == Kind::Bell && active & a.channel() == 0 {
                active |= a.channel();
                for (j, b) in self.pads.iter().enumerate() {
                    if pending[j] && b.available(active) {
                        arrived[j] = true;
                        pending[j] = false;
                        queue.push(j);
                    }
                }
            }
            for (j, b) in self.pads.iter().enumerate() {
                if arrived[j] || pending[j] || b.kind.scenic() {
                    continue;
                }
                let mut rise = b.top() - a.top() - b.travel().1 - a.travel().1;
                if b.kind == Kind::Hoop {
                    rise -= b.ring_radius();
                }
                let extra = match a.kind {
                    Kind::Spring => 4.,
                    Kind::Draft => 5.,
                    Kind::Boost => 2.,
                    Kind::Hoop => 7.,
                    Kind::Tide => 0.75,
                    _ => 0.,
                };
                let r = a.half() + a.travel() + b.half() + b.travel();
                let d = a.anchor() - b.anchor();
                let gap = (d.0.abs() - r.0).max(0.).hypot((d.2.abs() - r.2).max(0.));
                if rise <= 2.4 + extra && gap < REACH + extra + (-rise).max(0.) * 1.7 {
                    if b.available(active) {
                        arrived[j] = true;
                        queue.push(j);
                    } else {
                        pending[j] = true;
                    }
                }
            }
        }
        self.flags()
            .into_iter()
            .chain([self.goal()])
            .find(|&i| !arrived[i])
    }

    pub fn pick(&self, origin: V, ray: V) -> Option<usize> {
        let mut result = None;
        let mut distance = f32::MAX;
        if ray.1 >= -0.00001 {
            return None;
        }
        for (i, &pad) in self.pads.iter().enumerate() {
            let hit = if pad.kind.airborne() {
                pad.pick_prop(origin, ray)
            } else {
                let t = (pad.top() - origin.1) / ray.1;
                (t >= 0. && pad.spans(origin + ray * t, pad.anchor(), 0.)).then_some(t)
            };
            if let Some(t) = hit
                && t < distance
            {
                distance = t;
                result = Some(i);
            }
        }
        result
    }
}
