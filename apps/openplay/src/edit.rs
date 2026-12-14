//! Transactional construction. A drag commits once, and a rejected edit never
//! changes selection, course data, undo history or the redo branch.
use crate::{repairs::Job, yard::*};
use std::collections::VecDeque;

const UNDO_LIMIT: usize = 80;

#[derive(Clone)]
struct Snapshot {
    course: Course,
    selected: Option<usize>,
}

pub struct Studio {
    job: Option<Job>,
    current: Snapshot,
    undo: VecDeque<Snapshot>,
    redo: Vec<Snapshot>,
    pub revision: u32,
}

#[derive(Debug, Clone)]
pub enum Edit {
    Append(Pad),
    Replace(Pad),
    Delete,
    Duplicate,
    Rotate,
    Earlier,
    Later,
    Theme(u8),
    Rename(String),
}

impl Studio {
    pub fn new(course: Course) -> Self {
        Self {
            job: None,
            current: Snapshot {
                course,
                selected: None,
            },
            undo: VecDeque::new(),
            redo: Vec::new(),
            revision: 0,
        }
    }
    pub fn repair(job: Job, draft: Option<Course>) -> Result<Self, Error> {
        let course = draft.unwrap_or_else(|| job.original.clone());
        course.validate()?;
        job.remaining(&course)?;
        let mut studio = Self::new(course);
        studio.job = Some(job);
        Ok(studio)
    }
    pub fn job(&self) -> Option<&Job> {
        self.job.as_ref()
    }
    pub fn preview(&self, pad: Pad, replace: Option<usize>) -> Result<(), Error> {
        if replace.is_some_and(|i| i >= self.course().pads.len()) {
            return Err(Error::NoSelection);
        }
        if let Some(job) = &self.job {
            let mut trial = self.course().clone();
            if let Some(i) = replace {
                trial.pads[i] = pad;
            } else {
                trial.pads.push(pad);
            }
            job.remaining(&trial)?;
        }
        self.course().check_pad(pad, replace)
    }
    pub fn course(&self) -> &Course {
        &self.current.course
    }
    pub fn selected(&self) -> Option<usize> {
        self.current.selected
    }
    pub fn selected_pad(&self) -> Option<Pad> {
        self.selected()
            .and_then(|i| self.course().pads.get(i).copied())
    }
    pub fn select(&mut self, index: Option<usize>) {
        self.current.selected = index.filter(|&i| i < self.course().pads.len());
    }
    pub fn history(&self) -> (usize, usize) {
        (self.undo.len(), self.redo.len())
    }
    pub fn undo(&mut self) -> Result<(), Error> {
        let restored = self.undo.pop_back().ok_or(Error::EmptyHistory)?;
        self.redo
            .push(std::mem::replace(&mut self.current, restored));
        self.revision = self.revision.wrapping_add(1);
        Ok(())
    }
    pub fn redo(&mut self) -> Result<(), Error> {
        let restored = self.redo.pop().ok_or(Error::EmptyHistory)?;
        self.undo
            .push_back(std::mem::replace(&mut self.current, restored));
        self.revision = self.revision.wrapping_add(1);
        Ok(())
    }

    fn duplicate(&self, pad: Pad) -> Result<Pad, Error> {
        if pad.kind.endpoint() {
            return Err(Error::Endpoint);
        }
        if self.course().pads.len() >= LIMIT {
            return Err(Error::Capacity);
        }
        // Prefer adding the next jump ahead. Search outwards until a spare
        // location is found, without nudging any existing geometry.
        let x = pad.w as i16 + 2 + pad.travel().0 as i16 * 2;
        let z = pad.d as i16 + 2 + pad.travel().2 as i16 * 2;
        for scale in 1..=12 {
            for (dx, dz) in [
                (0, -z),
                (x, 0),
                (-x, 0),
                (0, z),
                (x, -z),
                (-x, -z),
                (x, z),
                (-x, z),
            ] {
                let candidate = Pad {
                    x: pad.x + dx * scale,
                    z: pad.z + dz * scale,
                    ..pad
                };
                if self.course().check_pad(candidate, None).is_ok() {
                    return Ok(candidate);
                }
            }
        }
        Err(Error::Crowded)
    }

    pub fn apply(&mut self, change: Edit) -> Result<(), Error> {
        let mut next = self.current.clone();
        let course = &mut next.course;
        match change {
            Edit::Append(pad) => {
                if pad.kind.endpoint() {
                    return Err(Error::Endpoint);
                }
                course.check_pad(pad, None)?;
                next.selected = Some(course.pads.len());
                course.pads.push(pad);
            }
            Edit::Theme(value) => {
                if value >= THEMES {
                    return Err(Error::Invalid);
                }
                course.theme = value;
            }
            Edit::Rename(value) => {
                course.name = value.trim().to_owned();
                course.validate()?;
            }
            kind => {
                let i = next.selected.ok_or(Error::NoSelection)?;
                let pad = course.pads[i];
                match kind {
                    Edit::Replace(value) => {
                        if (pad.kind.endpoint() || value.kind.endpoint()) && pad.kind != value.kind
                        {
                            return Err(Error::Endpoint);
                        }
                        course.check_pad(value, Some(i))?;
                        course.pads[i] = value;
                    }
                    Edit::Rotate => {
                        let rotated = Pad {
                            w: pad.d,
                            d: pad.w,
                            turn: (pad.turn + 1) % 4,
                            ..pad
                        };
                        course.check_pad(rotated, Some(i))?;
                        course.pads[i] = rotated;
                    }
                    Edit::Delete => {
                        if pad.kind.endpoint() {
                            return Err(Error::Endpoint);
                        }
                        course.pads.remove(i);
                        next.selected = None;
                    }
                    Edit::Duplicate => {
                        let copy = self.duplicate(pad)?;
                        next.selected = Some(course.pads.len());
                        course.pads.push(copy);
                    }
                    Edit::Earlier | Edit::Later => {
                        let flags = course.flags();
                        let at = flags
                            .iter()
                            .position(|&index| index == i)
                            .ok_or(Error::NoSelection)?;
                        let delta = if matches!(kind, Edit::Earlier) { -1 } else { 1 };
                        let other = at
                            .checked_add_signed(delta)
                            .and_then(|j| flags.get(j))
                            .ok_or(Error::Outside)?;
                        course.pads.swap(i, *other);
                        next.selected = Some(*other);
                    }
                    _ => unreachable!(),
                }
            }
        }
        if let Some(job) = &self.job {
            job.remaining(&next.course)?;
        }
        if next.course == self.current.course {
            return Ok(());
        }
        if self.undo.len() == UNDO_LIMIT {
            self.undo.pop_front();
        }
        self.undo
            .push_back(std::mem::replace(&mut self.current, next));
        self.redo.clear();
        self.revision = self.revision.wrapping_add(1);
        Ok(())
    }
}
