//! Short experiments in the yard. The guide flies the same fixed steps,
//! openings and moving surfaces as the player. A miss describes one line,
//! never a proof that a different route or timing cannot work.
mod map;
use crate::{
    flight::{DT, Input, RADIUS, Run, TracePoint},
    math::*,
    pose::Sample,
    yard::*,
};

/// A takeoff and its target are indices into one version of a course.
/// Changing the document closes the experiment before either is reused.
#[derive(Clone, Copy, Debug)]
pub struct Leg {
    from: usize,
    to: usize,
    yaw: f32,
    edge: f32,
    lift: bool,
    active: u8,
}

impl Leg {
    pub fn new(course: &Course, from: usize, to: usize) -> Option<Self> {
        let a = *course.pads.get(from)?;
        let b = *course.pads.get(to)?;
        if a.kind.airborne() || a.kind == Kind::Gate || b.kind.scenic() || from == to {
            return None;
        }
        // A bell is already down when it is the takeoff. Starting on a
        // bridge models the prior landing on a matching bell.
        let active = if matches!(a.kind, Kind::Bridge | Kind::Bell) {
            a.channel() & course.channels(Kind::Bell)
        } else {
            0
        };
        if !a.available(active) {
            return None;
        }
        let delta = (b.anchor() - a.center(0.)).flat();
        let heading = if delta.length() < 0.01 {
            a.heading()
        } else {
            delta.unit()
        };
        let half = a.half();
        let edge = (half.0 / heading.0.abs()).min(half.2 / heading.2.abs());
        Some(Self {
            from,
            to,
            yaw: heading.0.atan2(-heading.2),
            edge,
            lift: matches!(a.kind, Kind::Spring | Kind::Draft),
            active,
        })
    }
    pub fn from(self) -> usize {
        self.from
    }
    pub fn to(self) -> usize {
        self.to
    }
    pub fn yaw(self) -> f32 {
        self.yaw
    }
    pub fn lift(self) -> bool {
        self.lift
    }
    pub fn active(self) -> u8 {
        self.active
    }

    /// Launch only on the same unchanged document used to select the leg.
    pub fn launch(self, course: &Course) -> Option<Run> {
        let mut current = Self::new(course, self.from, self.to)?;
        current.active |= self.active & course.channels(Kind::Bell);
        Some(Run::practice(course, current))
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u8)]
pub enum Line {
    Jump = 1,
    Glide,
    ShortJump,
    ShortGlide,
    EdgeJump,
    EdgeGlide,
}

impl Line {
    const ALL: [Self; 6] = [
        Self::Jump,
        Self::Glide,
        Self::ShortJump,
        Self::ShortGlide,
        Self::EdgeJump,
        Self::EdgeGlide,
    ];
    pub fn glide(self) -> bool {
        (self as u8).is_multiple_of(2)
    }
    fn run_up(self, leg: Leg) -> f32 {
        if leg.lift {
            return 0.;
        }
        match self {
            Self::Jump | Self::Glide => 0.,
            Self::ShortJump | Self::ShortGlide => leg.edge * 0.46,
            Self::EdgeJump | Self::EdgeGlide => leg.edge - 0.45,
        }
    }
}

pub struct Chart {
    pub leg: Leg,
    pub line: Line,
    pub path: Vec<TracePoint>,
    pub poses: Vec<Sample>,
    pub seconds: f32,
    pub jump_at: f32,
    pub takeoff: V,
    pub arrived: bool,
    pub closest: f32,
    pub touched: Option<usize>,
}

/// Distance from the collision probe to the target at a sampled tick.
/// The vertical component matters for high shelves and low ring passes.
fn distance(p: Pad, feet: V, time: f32) -> f32 {
    let mut d = feet - p.center(time);
    if p.kind == Kind::Hoop {
        d.1 += 0.84;
        let axis = p.heading();
        let along = d.dot(axis);
        let side = (d - axis * along).length();
        return along.hypot((side - p.ring_radius() + RADIUS).max(0.));
    }
    let r = p.half();
    V(
        (d.0.abs() - r.0 - RADIUS).max(0.),
        d.1,
        (d.2.abs() - r.2 - RADIUS).max(0.),
    )
    .length()
}

impl Chart {
    /// 0 asks for the best straight crossing of the six examples. If several
    /// land, prefer an easy reach near the center over a narrow edge catch.
    pub fn preview(course: &Course, from: usize, to: usize, method: usize) -> Option<Self> {
        Self::with_bells(course, from, to, method, false)
    }

    pub fn with_bells(
        course: &Course,
        from: usize,
        to: usize,
        method: usize,
        all: bool,
    ) -> Option<Self> {
        let mut leg = Leg::new(course, from, to)?;
        if all {
            leg.active = course.channels(Kind::Bell);
        }
        let lines = if leg.lift {
            &Line::ALL[..2]
        } else {
            &Line::ALL[..]
        };
        if method > 0 {
            return Some(Self::fly(course, leg, *lines.get(method - 1)?));
        }
        let target = course.pads[to];
        let rank = |chart: &Self| {
            if chart.arrived {
                let feet = chart.path.last().unwrap().feet;
                let middle = target.center(chart.seconds);
                let radius = target.half();
                let d = feet - middle;
                let offset = if target.kind == Kind::Hoop {
                    (d + Y * 0.84).length() / target.ring_radius()
                } else {
                    (d.0.abs() / radius.0).max(d.2.abs() / radius.2)
                };
                // Prefer a simple button press whenever it comes close.
                offset + (chart.line as u8 as f32) * 0.07
            } else {
                100. + chart.closest
            }
        };
        lines
            .iter()
            .map(|&line| Self::fly(course, leg, line))
            .min_by(|a, b| rank(a).total_cmp(&rank(b)))
    }

    fn fly(course: &Course, leg: Leg, line: Line) -> Self {
        let a = course.pads[leg.from];
        let b = course.pads[leg.to];
        let mut run = Run::practice(course, leg);
        run.poses.push(Sample::capture(&run.flyer));
        let mut takeoff = run.flyer.feet;
        let mut closest = distance(b, takeoff, 0.);
        let mut jump_at = None;
        let mut touched = None;
        let mut airborne = leg.lift;
        let limit = a.top().min(b.top()) - 3.5;
        let run_up = line.run_up(leg);
        for _ in 0..480 {
            let step = (run.flyer.feet - a.center(run.seconds)).flat().length();
            if step >= run_up && jump_at.is_none() {
                jump_at = Some(run.seconds);
                takeoff = run.flyer.feet;
            }
            let jump =
                jump_at.is_some_and(|t| line.glide() || (!leg.lift && run.seconds - t < 0.10));
            run.advance(
                course,
                DT,
                Input {
                    forward: 1.,
                    jump,
                    yaw: leg.yaw,
                    side: 0.,
                },
            );
            closest = closest.min(distance(b, run.flyer.feet, run.seconds));
            if run.complete || run.flyer.feet.1 < limit {
                break;
            }
            if let Some(id) = run.flyer.grounded {
                if airborne || id != leg.from {
                    touched = Some(id);
                    break;
                }
            } else {
                airborne = true;
            }
        }
        // Most contacts occur between the normal 20 Hz samples. Retain the
        // exact final point as well, so the drawn line touches the landing.
        if !run.ticks.is_multiple_of(6) {
            run.trace.push(TracePoint {
                feet: run.flyer.feet,
                facing: run.flyer.facing,
            });
            run.poses.push(Sample::capture(&run.flyer));
        }
        Self {
            leg,
            line,
            path: run.trace,
            poses: run.poses,
            seconds: run.seconds,
            jump_at: jump_at.unwrap_or(0.),
            takeoff,
            arrived: run.complete,
            closest,
            touched,
        }
    }
}
