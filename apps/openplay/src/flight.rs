//! Fixed-step third-person platform physics. Pads have one-way upper surfaces.
//! A player can jump up through an overhang and land on the way down.
use crate::{bells::Bells, edge::Edge, lab::Leg, math::*, yard::*};

pub(crate) const DT: f32 = 1. / 120.;
const WALK: f32 = 8.25;
const GRAVITY: f32 = 23.5;
const TAKEOFF: f32 = 10.5;
pub(crate) const RADIUS: f32 = 0.29;
const BREAK_DELAY: f32 = 0.78;
const RESET_DELAY: f32 = 3.1;
const MAX_GLIDE: f32 = 1.5;
const MAX_TRACE: usize = 6000;
pub const TRACE_STEP: f32 = 0.05;

#[derive(Default, Clone, Copy, Debug)]
pub struct Input {
    pub forward: f32,
    pub side: f32,
    pub jump: bool,
    pub yaw: f32,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
#[repr(u8)]
pub enum Event {
    #[default]
    Quiet,
    Land,
    Jump,
    Tear,
    Boost,
    Draft,
    Spring,
    Ribbon,
    OutOfOrder,
    Locked,
    Flag,
    Return,
    Finish,
    Gust,
    Bell,
}

#[derive(Clone, Copy, Debug)]
pub struct Flyer {
    pub feet: V,
    pub velocity: V,
    pub facing: f32,
    pub stride: f32,
    pub grounded: Option<usize>,
    pub gliding: bool,
    pub wind: f32,
    pub boost: f32,
    pub squish: f32,
    pub wings: f32,
    pub bank: f32,
    boost_axis: V,
    coyote: f32,
    buffered: f32,
    updraft: f32,
    held: bool,
}

impl Flyer {
    fn at(pad: Pad, id: usize, time: f32) -> Self {
        let heading = pad.heading();
        Self {
            feet: pad.center(time),
            velocity: ZERO,
            facing: heading.0.atan2(-heading.2),
            stride: 0.,
            grounded: Some(id),
            gliding: false,
            wind: MAX_GLIDE,
            boost: 0.,
            squish: 0.,
            wings: 0.,
            bank: 0.,
            boost_axis: ZERO,
            coyote: 0.,
            buffered: 0.,
            updraft: 0.,
            held: false,
        }
    }
    pub fn wind_level(self) -> f32 {
        self.wind / MAX_GLIDE
    }
}

#[derive(Clone, Copy, Debug, PartialEq)]
#[repr(C)]
pub struct TracePoint {
    pub feet: V,
    pub facing: f32,
}

pub fn trace_at(path: &[TracePoint], time: f32) -> Option<TracePoint> {
    if time < 0. || path.is_empty() {
        return None;
    }
    let step = time / TRACE_STEP;
    let i = step as usize;
    let a = *path.get(i)?;
    let b = path.get(i + 1).copied().unwrap_or(a);
    let t = step.fract();
    let angle = b.facing - a.facing;
    Some(TracePoint {
        feet: a.feet + (b.feet - a.feet) * t,
        facing: a.facing + angle.sin().atan2(angle.cos()) * t,
    })
}

/// The last unsupported crossing. Manual returns never count as a miss.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
#[repr(u8)]
pub enum Miss {
    #[default]
    None,
    Step,
    Jump,
    Glide,
    Launch,
}

pub struct Run {
    pub flyer: Flyer,
    pub bells: Bells,
    pub seconds: f32,
    pub ticks: u32,
    pub complete: bool,
    pub falls: u32,
    pub passed: usize,
    /// First valid crossing of each flag in 120 Hz ticks.
    pub splits: Vec<u32>,
    pub flags: Vec<usize>,
    pub collected: Vec<bool>,
    used: Vec<bool>,
    pub count: usize,
    pub safe: usize,
    pub event: Event,
    pub trace: Vec<TracePoint>,
    pub(crate) poses: Vec<crate::pose::Sample>,
    pub respawn_flash: f32,
    pub celebration: f32,
    last_hoop: Option<(usize, f32)>,
    leg: Option<Leg>,
    school_stops: bool,
    edge: Edge,
    departure: Miss,
    pub recovery: Miss,
    broken: Vec<f32>,
    lowest: f32,
    lifts: bool,
    accumulator: f32,
}

impl Run {
    pub fn in_meet(course: &Course) -> Self {
        let mut run = Self::new(course);
        run.poses.push(crate::pose::Sample::capture(&run.flyer));
        run
    }
    pub fn new(course: &Course) -> Self {
        let id = course.start();
        let flyer = Flyer::at(course.pads[id], id, 0.);
        let lowest = course
            .pads
            .iter()
            .filter(|p| !p.kind.airborne())
            .map(|p| p.top() - p.travel().1)
            .fold(f32::MAX, f32::min);
        Self {
            flyer,
            bells: Bells::new(course),
            seconds: 0.,
            ticks: 0,
            complete: false,
            falls: 0,
            passed: 0,
            splits: Vec::new(),
            flags: course.flags(),
            collected: vec![false; course.pads.len()],
            used: vec![false; course.pads.len()],
            count: 0,
            safe: id,
            event: Event::Quiet,
            poses: Vec::new(),
            trace: vec![TracePoint {
                feet: flyer.feet,
                facing: flyer.facing,
            }],
            respawn_flash: 0.,
            celebration: 0.,
            last_hoop: None,
            leg: None,
            school_stops: false,
            edge: Edge::default(),
            departure: Miss::Step,
            recovery: Miss::None,
            broken: vec![-RESET_DELAY; course.pads.len()],
            lowest,
            lifts: course.pads.iter().any(|p| p.kind == Kind::Tide),
            accumulator: 0.,
        }
    }

    /// Stage a practice flight from the resting center of a piece. At time
    /// zero, springs, boosts, drafts and paper respond just as on landing.
    pub(crate) fn practice(course: &Course, leg: Leg) -> Self {
        let mut run = Self::new(course);
        run.leg = Some(leg);
        run.bells.practice(leg.active());
        let id = leg.from();
        run.safe = id;
        let pad = course.pads[id];
        run.flyer = Flyer::at(pad, id, 0.);
        run.flyer.facing = leg.yaw();
        if matches!(
            pad.kind,
            Kind::Spring | Kind::Draft | Kind::Boost | Kind::Paper
        ) {
            run.land(course, id);
        }
        run.trace[0] = TracePoint {
            feet: run.flyer.feet,
            facing: leg.yaw(),
        };
        run
    }

    /// The introductory run uses two fixed takeoff cues, independent of
    /// the optional edge stops on regular courses.
    pub fn school(course: &Course) -> Self {
        Self {
            school_stops: true,
            ..Self::new(course)
        }
    }

    pub fn edge_stops(&mut self, enabled: bool) {
        self.edge
            .enable(enabled && !self.school_stops && self.leg.is_none());
    }

    pub fn edge_heading(&self) -> Option<V> {
        self.edge.heading
    }

    pub fn next(&self, course: &Course) -> usize {
        if let Some(leg) = self.leg {
            return leg.to();
        }
        self.flags
            .get(self.passed)
            .copied()
            .unwrap_or_else(|| course.goal())
    }

    /// Landings and successful hoop crossings count, even without ribbons.
    /// Starting a new run clears this record. Checkpoints retain it.
    pub fn used(&self, i: usize) -> bool {
        self.used.get(i).copied().unwrap_or(false)
    }

    pub fn hoop_age(&self, i: usize) -> f32 {
        match self.last_hoop {
            Some((id, when)) if id == i => self.seconds - when,
            _ => f32::INFINITY,
        }
    }
    pub fn paper_age(&self, i: usize) -> f32 {
        self.seconds - self.broken[i]
    }
    pub fn missing(&self, i: usize) -> bool {
        (BREAK_DELAY..RESET_DELAY).contains(&self.paper_age(i))
    }
    pub fn tearing(&self, i: usize) -> bool {
        self.paper_age(i) < BREAK_DELAY
    }
    fn emit(&mut self, e: Event) {
        // Preserve the numeric wire values. A chime can accompany its
        // ribbon but must never hide a flag, recovery or finish.
        let rank = |event: Event| match event {
            Event::Bell => Event::Ribbon as u8 * 2 + 1,
            _ => event as u8 * 2,
        };
        if rank(e) > rank(self.event) {
            self.event = e;
        }
    }
    pub fn take_event(&mut self) -> Event {
        std::mem::take(&mut self.event)
    }

    pub fn recover(&mut self, course: &Course) {
        if self.complete {
            return;
        }
        if let Some(leg) = self.leg {
            // Rewind the moving pieces too, so every attempt has the same
            // timing as the line shown in the lab.
            let falls = self.falls;
            *self = Self::practice(course, leg);
            self.falls = falls;
        } else {
            self.flyer = Flyer::at(course.pads[self.safe], self.safe, self.seconds);
            self.broken.fill(-RESET_DELAY);
            self.last_hoop = None;
        }
        self.edge.clear();
        self.departure = Miss::Step;
        self.recovery = Miss::None;
        self.falls = self.falls.saturating_add(1);
        self.respawn_flash = 0.42;
        self.emit(Event::Return);
    }

    /// Elapsed race time begins on the first movement or jump, after the
    /// player has had a chance to inspect the course.
    pub fn advance(&mut self, course: &Course, dt: f32, input: Input) {
        self.advance_with_press(course, dt, input, false);
    }

    /// A held wing control can span an entire flight. A fresh button press
    /// on landing still counts, even without a sampled frame at rest.
    pub fn advance_with_press(&mut self, course: &Course, dt: f32, input: Input, pressed: bool) {
        if self.complete {
            self.celebration += dt.clamp(0., 0.2);
            return;
        }
        if self.ticks == 0 && !input.jump && input.forward.abs() + input.side.abs() < 0.001 {
            // The reset flash can fade before the next practice attempt.
            self.respawn_flash = (self.respawn_flash - dt.clamp(0., 0.2)).max(0.);
            return;
        }
        if input.jump || input.forward.abs() + input.side.abs() >= 0.001 {
            self.recovery = Miss::None;
        }
        if input.jump && (pressed || !self.flyer.held) {
            self.flyer.buffered = 0.14;
        }
        self.flyer.held = input.jump;
        self.accumulator += dt.clamp(0., 0.20);
        let falls = self.falls;
        while self.accumulator >= DT && !self.complete {
            self.accumulator -= DT;
            // A fall can happen halfway through a long frame. The previous
            // steering command must not move the pilot off the respawn point.
            let current = if self.falls == falls {
                input
            } else {
                Input::default()
            };
            self.step(course, current);
        }
    }

    fn step(&mut self, course: &Course, input: Input) {
        let prior = self.seconds;
        self.ticks = self.ticks.saturating_add(1);
        self.seconds = self.ticks as f32 * DT;
        self.respawn_flash = (self.respawn_flash - DT).max(0.);
        let previous_ground = self.flyer.grounded;
        let mut rise = 0.;
        if let Some(i) = previous_ground {
            let p = course.pads[i];
            if self.missing(i) {
                self.flyer.grounded = None;
            } else {
                let carried = p.center(self.seconds) - p.center(prior);
                self.flyer.feet += carried;
                rise = (carried.1 / DT).max(0.);
                self.flyer.coyote = 0.115;
                self.flyer.wind = MAX_GLIDE;
            }
        }
        let f = &mut self.flyer;
        let jumping = f.coyote > 0. && f.buffered > 0.;
        let wish = V(input.side, 0., -input.forward).rotate_y(input.yaw);
        let wish = self.edge.steer(wish, jumping, f.velocity.1 > 0.);
        let mut target = wish / wish.length().max(1.) * WALK;
        if f.boost > 0. {
            target = f.boost_axis * 11.8 + target * 0.36;
            f.boost -= DT;
        }
        if self.school_stops
            && f.buffered <= 0.
            && let Some(id) = f.grounded
        {
            let pad = course.pads[id];
            // Keep a little room for deceleration at both north-facing
            // ledges. A fresh press can always take off from the stop.
            if matches!(pad.kind, Kind::Deck | Kind::Flag)
                && f.feet.2 <= pad.anchor().2 - pad.half().2 + 1.45
            {
                target.2 = target.2.max(0.);
            }
        }
        let acceleration = if f.grounded.is_some() { 63. } else { 28. };
        let mut horizontal = f.velocity.flat().towards(target, acceleration * DT);
        if !jumping {
            horizontal = self.edge.brake(course, f, self.seconds, horizontal, |i| {
                course.pads[i].available(self.bells.active())
                    && !(BREAK_DELAY..RESET_DELAY).contains(&(self.seconds - self.broken[i]))
            });
        }
        f.velocity.0 = horizontal.0;
        f.velocity.2 = horizontal.2;
        let speed = horizontal.length();
        let mut bank = 0.;
        if speed > 0.25 {
            let turn = horizontal.0.atan2(-horizontal.2) - f.facing;
            bank = (turn.sin() * 2.4).clamp(-1., 1.);
            f.facing += turn.sin().atan2(turn.cos()) * 0.18;
            f.facing = f.facing.sin().atan2(f.facing.cos());
        }
        f.bank = lerp(f.bank, bank, 0.10);
        if f.grounded.is_some() {
            f.stride = (f.stride + speed * DT * 2.45) % std::f32::consts::TAU;
        }
        if jumping {
            // Jumping off a rising lift carries its upward velocity.
            f.velocity.1 = TAKEOFF + rise;
            f.coyote = 0.;
            f.buffered = 0.;
            f.grounded = None;
        }
        f.coyote -= DT;
        f.buffered -= DT;
        f.gliding = input.jump && f.velocity.1 < 0. && f.grounded.is_none() && f.wind > 0.;
        f.squish = (f.squish - DT * 4.8).max(0.);
        f.wings = lerp(f.wings, if f.gliding { 1. } else { 0. }, 0.2);
        if f.updraft > 0. {
            f.updraft -= DT;
            f.velocity.1 = 10.8;
        } else if f.gliding {
            f.wind = (f.wind - DT).max(0.);
            f.velocity.1 = (f.velocity.1 - 5.8 * DT).max(-4.35);
        } else {
            f.velocity.1 = (f.velocity.1 - GRAVITY * DT).max(-36.);
        }

        let from = f.feet;
        f.feet += f.velocity * DT;
        f.grounded = None;
        if jumping {
            self.emit(Event::Jump);
        }
        // Sweep the feet down through every potential landing and keep the
        // highest crossed surface. A thin pad cannot be skipped by a fast fall.
        let descending = self.flyer.velocity.1 <= 0.;
        if descending || self.lifts {
            let mut best = None;
            let mut top = f32::NEG_INFINITY;
            for (i, &p) in course.pads.iter().enumerate() {
                if p.kind == Kind::Tide {
                    // Test in the frame of the moving deck. A rising lift
                    // can catch a slow ascent near the apex. For a rider,
                    // the carry step already moved the feet to the new frame.
                    if !p.spans(self.flyer.feet, p.anchor(), RADIUS) {
                        continue;
                    }
                    let y = p.center(self.seconds).1;
                    let start = if previous_ground == Some(i) {
                        y
                    } else {
                        p.center(prior).1
                    };
                    if start <= from.1 + 0.0001 && y >= self.flyer.feet.1 && y > top {
                        best = Some(i);
                        top = y;
                    }
                } else if descending
                    && !p.kind.airborne()
                    && p.top() <= from.1 + 0.0001
                    && p.top() >= self.flyer.feet.1
                    && p.top() > top
                    && !self.missing(i)
                    && p.available(self.bells.active())
                    && p.spans(self.flyer.feet, p.center(self.seconds), RADIUS)
                {
                    best = Some(i);
                    top = p.top();
                }
            }
            if let Some(i) = best {
                self.flyer.feet.1 = top;
                self.flyer.velocity.1 = 0.;
                self.flyer.grounded = Some(i);
                self.flyer.gliding = false;
                if previous_ground != Some(i) {
                    self.land(course, i);
                }
            }
        }
        for (i, &p) in course.pads.iter().enumerate() {
            if p.kind == Kind::Hoop {
                if self.flyer.grounded.is_none()
                    && self.hoop_age(i) > 0.72
                    && let Some(direction) = p.crossing(from, self.flyer.feet)
                {
                    self.through_hoop(i, direction);
                    if p.ribbon && !self.collected[i] {
                        self.collected[i] = true;
                        self.count += 1;
                    }
                }
                continue;
            }
            if !p.ribbon || self.collected[i] || !p.available(self.bells.active()) {
                continue;
            }
            let d = self.flyer.feet - p.center(self.seconds);
            if d.flat().length() < 1.52 && (-0.35..=2.2).contains(&d.1) {
                self.collected[i] = true;
                self.count += 1;
                self.emit(Event::Ribbon);
            }
        }
        if self.flyer.grounded.is_some() {
            self.departure = Miss::Step;
        } else if self.flyer.gliding {
            self.departure = Miss::Glide;
        } else if jumping {
            self.departure = Miss::Jump;
        } else if self.flyer.boost > 0.
            || self.flyer.updraft > 0.
            || previous_ground.is_some_and(|i| course.pads[i].kind == Kind::Paper)
        {
            self.departure = Miss::Launch;
        }
        if self.flyer.feet.1 < self.lowest - 8. {
            let missed = self.departure;
            self.recover(course);
            self.recovery = missed;
        }
        if self.ticks.is_multiple_of(6) && self.trace.len() < MAX_TRACE {
            if !self.poses.is_empty() {
                self.poses.push(crate::pose::Sample::capture(&self.flyer));
            }
            self.trace.push(TracePoint {
                feet: self.flyer.feet,
                facing: self.flyer.facing,
            });
        }
    }

    fn reach_target(&mut self, i: usize) -> bool {
        if self.leg.is_some_and(|leg| leg.to() == i) {
            self.complete = true;
            self.emit(Event::Finish);
            return true;
        }
        false
    }
    fn through_hoop(&mut self, i: usize, direction: V) {
        self.used[i] = true;
        self.last_hoop = Some((i, self.seconds));
        let f = &mut self.flyer;
        f.gliding = false;
        f.wind = MAX_GLIDE;
        f.velocity.1 = f.velocity.1.max(9.8);
        f.boost = 0.44;
        f.boost_axis = direction;
        f.buffered = 0.;
        f.coyote = 0.;
        if !self.reach_target(i) {
            self.emit(Event::Gust);
        }
    }

    fn land(&mut self, course: &Course, i: usize) {
        self.used[i] = true;
        self.flyer.squish = 1.;
        self.emit(Event::Land);
        if self.bells.ring(course.pads[i], self.seconds) {
            self.emit(Event::Bell);
        }
        if self.reach_target(i) {
            return;
        }
        match course.pads[i].kind {
            Kind::Flag | Kind::Gate if self.leg.is_some() => {}
            Kind::Spring | Kind::Draft => {
                self.departure = Miss::Launch;
                self.flyer.grounded = None;
                self.flyer.coyote = 0.;
                self.flyer.buffered = 0.;
                self.flyer.wind = MAX_GLIDE;
                if course.pads[i].kind == Kind::Spring {
                    self.flyer.velocity.1 = 15.8;
                    self.emit(Event::Spring);
                } else {
                    self.flyer.updraft = 0.36;
                    self.flyer.velocity.1 = 10.8;
                    self.emit(Event::Draft);
                }
            }
            Kind::Boost => {
                self.flyer.boost = 0.72;
                self.flyer.boost_axis = course.pads[i].heading();
                self.emit(Event::Boost);
            }
            Kind::Flag => {
                if self.flags.get(self.passed) == Some(&i) {
                    self.safe = i;
                    self.passed += 1;
                    self.splits.push(self.ticks);
                    self.emit(Event::Flag);
                } else if !self.flags[..self.passed].contains(&i) {
                    self.emit(Event::OutOfOrder);
                }
            }
            Kind::Gate => {
                if self.passed == self.flags.len() {
                    self.complete = true;
                    self.emit(Event::Finish);
                } else {
                    self.emit(Event::Locked);
                }
            }
            Kind::Paper if !self.tearing(i) => {
                self.broken[i] = self.seconds;
                self.emit(Event::Tear);
            }
            _ => {}
        }
    }
}
