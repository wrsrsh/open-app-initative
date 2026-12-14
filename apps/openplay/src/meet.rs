//! Same-device races on the selected course. Keep the leading pilot's
//! replay in memory. Nothing here can replace a personal record or a yard.

use crate::{
    flight::{Run, TracePoint},
    yard::Course,
};

pub const MAX_PILOTS: usize = 4;
pub const SURCHARGE_TICKS: u32 = 240;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Rule {
    Sprint,
    Ribbons,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Finish {
    pub elapsed: u32,
    pub misses: u32,
    pub falls: u32,
    pub total: u32,
}

impl Finish {
    fn score(run: &Run, ribbons: usize, rule: Rule) -> Self {
        let misses = ribbons.saturating_sub(run.count) as u32;
        let penalty = match rule {
            Rule::Sprint => 0,
            Rule::Ribbons => misses.saturating_mul(SURCHARGE_TICKS),
        };
        Self {
            elapsed: run.ticks,
            misses,
            falls: run.falls,
            total: run.ticks.saturating_add(penalty),
        }
    }
}

#[derive(Clone, Copy, Default, Debug, PartialEq, Eq)]
pub enum Standing {
    #[default]
    Waiting,
    Retired,
    Finished(Finish),
}

#[derive(Clone, Copy, Default, Debug)]
pub struct Pilot {
    pub standing: Standing,
    pub wins: u32,
}

#[derive(Default)]
pub struct Pace {
    pub pilot: usize,
    pub ticks: u32,
    pub trail: Vec<TracePoint>,
    pub(crate) poses: Vec<crate::pose::Sample>,
    flags: Vec<u32>,
}

impl Pace {
    /// Split compares actual flag times. Missed ribbons are counted only
    /// at the finish, as the two players may collect them in a different order.
    pub fn split(&self, run: &Run) -> Option<i32> {
        let flag = run.splits.len().checked_sub(1)?;
        let other = *self.flags.get(flag)?;
        let diff = run.splits[flag] as i64 - other as i64;
        Some(diff.clamp(-(i32::MAX as i64), i32::MAX as i64) as i32)
    }
}

pub struct Meet {
    pub pilots: Vec<Pilot>,
    pub rule: Rule,
    pub round: u32,
    pub pace: Option<Pace>,
    ribbons: usize,
    pad_count: usize,
    opener: usize,
    turns: usize,
    flying: bool,
}

impl Meet {
    pub fn new(course: &Course, count: usize, rule: Rule) -> Option<Self> {
        let ribbons = course.ribbons();
        if !(2..=MAX_PILOTS).contains(&count) || rule == Rule::Ribbons && ribbons == 0 {
            return None;
        }
        Some(Self {
            pilots: vec![Pilot::default(); count],
            rule,
            pace: None,
            round: 1,
            ribbons,
            pad_count: course.pads.len(),
            opener: 0,
            turns: 0,
            flying: false,
        })
    }

    pub fn next(&self) -> Option<usize> {
        (self.turns < self.pilots.len()).then(|| (self.opener + self.turns) % self.pilots.len())
    }

    pub fn flying(&self) -> bool {
        self.flying
    }

    pub fn begin(&mut self) -> Option<usize> {
        let pilot = self.next()?;
        self.flying = true;
        Some(pilot)
    }

    /// Only a completed run can get a time. Retiring a pilot or restarting
    /// their run must never overwrite a finish already on the board.
    pub fn land(&mut self, run: &Run, retire: bool) -> bool {
        let Some(id) = self.next() else { return false };
        if !self.flying || run.complete == retire || run.collected.len() != self.pad_count {
            return false;
        }
        self.pilots[id].standing = if retire {
            Standing::Retired
        } else {
            let result = Finish::score(run, self.ribbons, self.rule);
            if self
                .pace
                .as_ref()
                .is_none_or(|lead| result.total < lead.ticks)
            {
                self.pace = Some(Pace {
                    pilot: id,
                    ticks: result.total,
                    trail: run.trace.clone(),
                    poses: run.poses.clone(),
                    flags: run.splits.clone(),
                });
            }
            Standing::Finished(result)
        };
        self.turns += 1;
        self.flying = false;
        // All tied finishers earn the round. No one wins an empty board.
        if self.next().is_none()
            && let Some(lead) = &self.pace
        {
            for pilot in &mut self.pilots {
                if let Standing::Finished(score) = pilot.standing
                    && score.total == lead.ticks
                {
                    pilot.wins = pilot.wins.saturating_add(1);
                }
            }
        }
        true
    }

    pub fn rematch(&mut self) -> bool {
        if self.next().is_some() {
            return false;
        }
        self.round = self.round.saturating_add(1);
        self.opener = (self.opener + 1) % self.pilots.len();
        self.turns = 0;
        self.pace = None;
        for pilot in &mut self.pilots {
            pilot.standing = Standing::Waiting;
        }
        true
    }
}
