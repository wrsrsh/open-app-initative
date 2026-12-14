//! Optional edge stops. The player chooses the takeoff direction and the
//! moment to jump. No target search, extra lift or change to the race clock.
use crate::{
    flight::{DT, Flyer},
    math::{V, ZERO},
    yard::{Course, Kind},
};

#[derive(Default)]
pub(crate) struct Edge {
    enabled: bool,
    pub heading: Option<V>,
    hop: Option<V>,
}

impl Edge {
    pub fn enable(&mut self, enabled: bool) {
        if !enabled {
            self.clear();
        }
        self.enabled = enabled;
    }

    pub fn clear(&mut self) {
        self.heading = None;
        self.hop = None;
    }

    /// Releasing the stick at a stop frees that hand for Jump. Supply the
    /// saved direction on the way up only. New steering always wins.
    pub fn steer(&mut self, input: V, jumping: bool, rising: bool) -> V {
        if !self.enabled {
            return input;
        }
        if jumping {
            self.hop = self.heading.take();
        } else if !rising {
            self.hop = None;
        }
        if input != ZERO {
            self.hop = None;
        }
        self.hop.unwrap_or(input)
    }

    /// Check the next physics step against the moving footprint. There is
    /// no edge where another walkable pad continues at the same height.
    pub fn brake(
        &mut self,
        course: &Course,
        flyer: &Flyer,
        time: f32,
        velocity: V,
        present: impl Fn(usize) -> bool,
    ) -> V {
        let Some(id) = flyer.grounded else {
            self.heading = None;
            return velocity;
        };
        let pad = course.pads[id];
        if !self.enabled || flyer.boost > 0. || pad.kind == Kind::Paper {
            self.heading = None;
            return velocity;
        }
        if velocity == ZERO {
            return ZERO;
        }
        let center = pad.center(time);
        let h = pad.half();
        let mut probe = flyer.feet + velocity * DT;
        let delta = probe - center;
        // A slightly wider margin at rest prevents a held stick repeatedly
        // accelerating for a frame, stopping and flickering the jump prompt.
        let margin = if self.heading.is_some() { 0.25 } else { 0.15 };
        let x = delta.0.abs() > h.0 - margin && delta.0 * velocity.0 > 0.;
        let z = delta.2.abs() > h.2 - margin && delta.2 * velocity.2 > 0.;
        if x {
            probe.0 = center.0 + delta.0.signum() * (h.0 + 0.02);
        }
        if z {
            probe.2 = center.2 + delta.2.signum() * (h.2 + 0.02);
        }
        if (x || z)
            && !course.pads.iter().enumerate().any(|(i, other)| {
                if i == id || other.kind.airborne() || !present(i) {
                    return false;
                }
                let at = other.center(time);
                (at.1 - center.1).abs() < 0.001 && other.spans(probe, at, 0.)
            })
        {
            self.heading = Some(velocity.unit());
            return ZERO;
        }
        self.heading = None;
        velocity
    }
}
