//! The browser owns its camera and menus. These calls are the only way to
//! modify a course or advance the race. Pointers are borrowed until the next
//! call that may grow Wasm memory.
use crate::{
    codec::MAX_BYTES,
    edit::*,
    flight::*,
    math::*,
    meet::{Meet, Rule, SURCHARGE_TICKS, Standing},
    mesh::Mesh,
    repairs::Job,
    scene::{self, Mode, View},
    trails,
    yard::*,
};
use std::cell::RefCell;

const BUFFER_LIMIT: usize = 6000 * 8;
struct Session {
    studio: Studio,
    run: Run,
    view: View,
    still: Mesh,
    live: Mesh,
    overlay: usize,
    line_info: [f32; 18],
    dirty: bool,
    transfer: Vec<u8>,
    header: [f32; 45],
    meet: Option<(Meet, usize)>,
    meet_info: [u32; 32],
    plan: Vec<i16>,
    isolated: Option<usize>,
}

impl Session {
    fn new(course: Course) -> Self {
        let run = Run::new(&course);
        let isolated = course.isolated();
        Self {
            studio: Studio::new(course),
            run,
            view: View::default(),
            still: Mesh::default(),
            live: Mesh::default(),
            overlay: 0,
            line_info: [0.; 18],
            dirty: true,
            transfer: vec![],
            header: [0.; 45],
            meet: None,
            meet_info: [0; 32],
            plan: vec![],
            isolated,
        }
    }
    fn open(&mut self, course: Course) {
        self.studio = Studio::new(course);
        self.view.mode = Mode::Lobby;
        self.changed();
    }
    fn leave_meet(&mut self) {
        if let Some((_, outfit)) = self.meet.take() {
            self.view.outfit = outfit;
            self.view.ghost_outfit = None;
            self.view.ghost_poses.clear();
            self.view.ghost.clear();
        }
    }
    fn changed(&mut self) {
        self.leave_meet();
        self.run = Run::new(self.studio.course());
        self.view.preview = None;
        self.view.chart = None;
        self.view.ghost.clear();
        self.dirty = true;
        self.isolated = self.studio.course().isolated();
    }
    fn edited(&mut self, result: Result<(), Error>) -> u32 {
        match result {
            Ok(()) => {
                self.changed();
                0
            }
            Err(e) => e as u32,
        }
    }
}

thread_local! {
    static SESSION:RefCell<Session>=RefCell::new(Session::new(trails::trail(0)));
}
fn with<T>(run: impl FnOnce(&mut Session) -> T) -> T {
    SESSION.with_borrow_mut(run)
}

#[unsafe(no_mangle)]
pub extern "C" fn open_course(index: u32, seed: u32) {
    with(|s| {
        s.open(match index {
            4 => trails::empty(),
            5 => trails::generated(seed),
            6 => trails::school(),
            7..=10 => trails::wind_race(index as usize - 7),
            i => trails::trail(i as usize),
        })
    });
}

// Enter a repair bay without modifying the active document on a bad draft.
// Restored drafts must match every protected starter island and the parts list.
#[unsafe(no_mangle)]
pub extern "C" fn repair(index: u32, resume: u32) -> u32 {
    with(|s| {
        let Some(job) = Job::open(index as usize) else {
            return Error::Invalid as u32;
        };
        let draft = if resume == 0 {
            None
        } else {
            if s.transfer.len() > MAX_BYTES {
                return Error::Damaged as u32;
            }
            match Course::decode(&s.transfer) {
                Ok(course) => Some(course),
                Err(e) => return e as u32,
            }
        };
        match Studio::repair(job, draft) {
            Ok(studio) => {
                s.studio = studio;
                s.view.mode = Mode::Build;
                s.changed();
                0
            }
            Err(e) => e as u32,
        }
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn repair_status(brush: i32) -> *const i16 {
    with(|s| {
        let Some(job) = s.studio.job() else {
            return std::ptr::null();
        };
        let course = s.studio.course();
        let fixed = job.original.pads.len();
        let remaining = job
            .remaining(course)
            .expect("only legal repairs can be committed");
        let mut mask = 0;
        for (i, part) in job.kit.iter().enumerate() {
            if remaining & (1 << i) != 0 {
                mask |= part.allowed;
            }
        }
        s.plan.clear();
        s.plan.extend([
            job.index as i16,
            fixed as i16,
            (course.pads.len() - fixed) as i16,
            job.kit.len() as i16,
            job.used(course, &s.run) as i16,
            i16::from(job.certified(course, &s.run)),
            remaining as i16,
            mask as i16,
        ]);
        let chosen = Kind::ALL.get(brush as usize).copied();
        if let Some(p) = job.suggestion(course, chosen) {
            s.plan.extend([
                p.kind as i16,
                p.x,
                p.h,
                p.z,
                p.w as i16,
                p.d as i16,
                p.ink as i16,
                p.turn as i16,
                p.ribbon as i16,
            ]);
        } else {
            s.plan.extend([-1; 9]);
        }
        s.plan.as_ptr()
    })
}

/// Start a local meet, fly or restart a turn, finish, retire or race again.
/// Returning to another mode or editing the course discards the whole meet.
#[unsafe(no_mangle)]
pub extern "C" fn meet(op: u32, count: usize, rule: u32) -> u32 {
    with(|s| {
        if op == 1 {
            if s.view.mode != Mode::Lobby || s.studio.job().is_some() || s.meet.is_some() {
                return 0;
            }
            let rules = match rule {
                0 => Rule::Sprint,
                1 => Rule::Ribbons,
                _ => return 0,
            };
            let Some(board) = Meet::new(s.studio.course(), count, rules) else {
                return 0;
            };
            s.meet = Some((board, s.view.outfit));
            return 1;
        }
        let Some((board, _)) = s.meet.as_mut() else {
            return 0;
        };
        match op {
            2 => {
                let Some(pilot) = board.begin() else { return 0 };
                s.view.mode = Mode::Flight;
                s.view.preview = None;
                s.view.outfit = pilot;
                s.view.ghost.clear();
                s.view.ghost_outfit = None;
                s.view.ghost_poses.clear();
                if let Some(lead) = &board.pace {
                    s.view.ghost.clone_from(&lead.trail);
                    s.view.ghost_poses.clone_from(&lead.poses);
                    s.view.ghost_outfit = Some(lead.pilot);
                }
                s.run = Run::in_meet(s.studio.course());
                1
            }
            3 | 4 => board.land(&s.run, op == 4) as u32,
            5 => board.rematch() as u32,
            _ => 0,
        }
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn meet_board() -> *const u32 {
    with(|s| {
        let Some((board, _)) = &s.meet else {
            return std::ptr::null();
        };
        let info = &mut s.meet_info;
        info[..8].copy_from_slice(&[
            board.pilots.len() as u32,
            (board.rule == Rule::Ribbons) as u32,
            board.round,
            board.next().map_or(0, |id| id as u32 + 1),
            board.pace.as_ref().map_or(0, |lead| lead.pilot as u32 + 1),
            s.studio.course().ribbons() as u32,
            board.flying() as u32,
            SURCHARGE_TICKS,
        ]);
        for (row, player) in info[8..]
            .as_chunks_mut::<6>()
            .0
            .iter_mut()
            .zip(&board.pilots)
        {
            *row = match player.standing {
                Standing::Waiting => [0, 0, 0, 0, 0, player.wins],
                Standing::Retired => [1, 0, 0, 0, 0, player.wins],
                Standing::Finished(f) => [2, f.elapsed, f.misses, f.falls, f.total, player.wins],
            };
        }
        info.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn meet_split() -> i32 {
    with(|s| {
        s.meet
            .as_ref()
            .and_then(|(board, _)| board.pace.as_ref())
            .and_then(|lead| lead.split(&s.run))
            .unwrap_or(i32::MIN)
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn mode(value: u32) {
    with(|s| {
        s.leave_meet();
        s.view.mode = match value {
            1 | 3 => Mode::Flight,
            2 => Mode::Build,
            _ => Mode::Lobby,
        };
        s.view.preview = None;
        s.view.chart = None;
        s.run = if value == 3 {
            Run::school(s.studio.course())
        } else {
            Run::new(s.studio.course())
        };
    });
}

/// Ask for one of the six launch examples or let the lab choose. Proposals
/// stay separate from the editable piece list, its revision and its history.
#[unsafe(no_mangle)]
pub extern "C" fn chart(
    from: usize,
    to: usize,
    method: usize,
    animate: u32,
    bells: u32,
) -> *const f32 {
    with(|s| {
        if s.view.mode != Mode::Build || s.studio.job().is_some() {
            return std::ptr::null();
        }
        let Some(line) =
            crate::lab::Chart::with_bells(s.studio.course(), from, to, method, bells != 0)
        else {
            return std::ptr::null();
        };
        let mut min = line.takeoff;
        let mut max = min;
        for t in &line.path {
            let V(x, y, z) = t.feet;
            min = V(min.0.min(x), min.1.min(y), min.2.min(z));
            max = V(max.0.max(x), max.1.max(y), max.2.max(z));
        }
        s.line_info = [
            line.line as u8 as f32,
            line.arrived as u8 as f32,
            line.seconds,
            line.closest,
            line.touched.map_or(-1., |i| i as f32),
            line.jump_at,
            line.leg.yaw(),
            line.leg.lift() as u8 as f32,
            min.0,
            min.1,
            min.2,
            max.0,
            max.1,
            max.2,
            line.takeoff.0,
            line.takeoff.1,
            line.takeoff.2,
            line.leg.active() as f32,
        ];
        s.view.chart = Some(line);
        s.view.animate_chart = animate != 0;
        s.view.preview = None;
        s.line_info.as_ptr()
    })
}

/// Retry the same approach, including the start phase of moving pieces.
#[unsafe(no_mangle)]
pub extern "C" fn try_line() -> u32 {
    with(|s| {
        let Some(chart) = &s.view.chart else { return 0 };
        let Some(run) = chart.leg.launch(s.studio.course()) else {
            return 0;
        };
        s.run = run;
        s.view.mode = Mode::Flight;
        s.view.ghost.clear();
        1
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn advance(dt: f32, forward: f32, side: f32, jump: u32, yaw: f32, stops: u32) {
    with(|s| {
        if s.view.mode == Mode::Flight {
            s.run.edge_stops(stops != 0);
            s.run.advance_with_press(
                s.studio.course(),
                dt,
                Input {
                    forward,
                    side,
                    jump: jump & 1 != 0,
                    yaw,
                },
                jump & 2 != 0,
            );
        }
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn recover() {
    with(|s| s.run.recover(s.studio.course()));
}

#[unsafe(no_mangle)]
pub extern "C" fn appearance(outfit: u32, ghost: u32) {
    with(|s| {
        let chosen = outfit as usize % crate::courier::LIVERIES.len();
        if let Some((_, old)) = &mut s.meet {
            *old = chosen;
        } else {
            s.view.outfit = chosen;
        }
        s.view.show_ghost = ghost != 0;
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn swatch(index: u32, part: u32) -> u32 {
    use crate::courier::LIVERIES;
    let (coat, trim) = LIVERIES[index as usize % LIVERIES.len()];
    if part == 0 { coat } else { trim }
}

#[unsafe(no_mangle)]
pub extern "C" fn pick(x: f32, y: f32, z: f32, u: f32, v: f32, w: f32) -> i32 {
    with(|s| {
        s.studio
            .course()
            .pick(V(x, y, z), V(u, v, w))
            .map_or(-1, |i| i as i32)
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn select(index: i32) {
    with(|s| s.studio.select((index >= 0).then_some(index as usize)));
}

#[unsafe(no_mangle)]
pub extern "C" fn clear_preview() {
    with(|s| s.view.preview = None);
}

/// 0 and 1 preview a new or a moved pad. 2 and 3 commit the same operation.
#[unsafe(no_mangle)]
pub extern "C" fn pad(
    action: u32,
    kind: u32,
    x: i32,
    h: i32,
    z: i32,
    w: u32,
    d: u32,
    ink: u32,
    turn: u32,
    ribbon: u32,
) -> u32 {
    with(|s| {
        let Some(&kind) = Kind::ALL.get(kind as usize) else {
            return Error::Invalid as u32;
        };
        if [x, h, z].iter().any(|&v| i16::try_from(v).is_err())
            || [w, d, ink, turn].iter().any(|&v| v > 255)
        {
            return Error::Outside as u32;
        }
        let value = Pad {
            kind,
            x: x as i16,
            h: h as i16,
            z: z as i16,
            w: w as u8,
            d: d as u8,
            ink: ink as u8,
            turn: turn as u8,
            ribbon: ribbon != 0,
        };
        if action < 2 {
            let selected = if action == 1 {
                s.studio.selected()
            } else {
                None
            };
            let result = s.studio.preview(value, selected);
            s.view.preview = Some((value, result.is_ok()));
            return result.err().unwrap_or(Error::None) as u32;
        }
        let result = s.studio.apply(if action == 2 {
            Edit::Append(value)
        } else {
            Edit::Replace(value)
        });
        s.edited(result)
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn edit(op: u32, value: u32) -> u32 {
    with(|s| {
        let result = match op {
            0 => s.studio.undo(),
            1 => s.studio.redo(),
            2 => s.studio.apply(Edit::Delete),
            3 => s.studio.apply(Edit::Duplicate),
            4 => s.studio.apply(Edit::Rotate),
            5 => s.studio.apply(Edit::Earlier),
            6 => s.studio.apply(Edit::Later),
            7 if value < 4 => s.studio.apply(Edit::Theme(value as u8)),
            _ => Err(Error::Invalid),
        };
        s.edited(result)
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn snapshot() -> *const f32 {
    with(|s| {
        let r = &mut s.run;
        let event = r.take_event();
        let c = s.studio.course();
        let (undo, redo) = s.studio.history();
        let f = r.flyer;
        let next = r.next(c);
        let p = if s.view.chart.is_some() {
            c.pads[next].center(r.seconds)
        } else {
            c.pads[next].anchor()
        };
        let (lift, rising) = if let Some(i) = f.grounded
            && c.pads[i].kind == Kind::Tide
        {
            let floor = c.pads[i];
            let level = 0.5 + 0.5 * (f.feet.1 - floor.top()) / floor.travel().1;
            let up = floor.center(r.seconds + DT).1 > f.feet.1;
            (level.clamp(0., 1.), up as u8 as f32)
        } else {
            (-1., 0.)
        };
        s.header = [
            s.view.mode as u8 as f32,
            s.studio.revision as f32,
            c.theme as f32,
            c.pads.len() as f32,
            r.flags.len() as f32,
            c.ribbons() as f32,
            s.studio.selected().map_or(-1., |i| i as f32),
            undo as f32,
            redo as f32,
            s.isolated.map_or(-1., |i| i as f32),
            r.seconds,
            r.complete as u8 as f32,
            r.passed as f32,
            r.count as f32,
            r.falls as f32,
            f.feet.0,
            f.feet.1,
            f.feet.2,
            f.velocity.0,
            f.velocity.1,
            f.velocity.2,
            f.facing,
            f.grounded.map_or(-1., |i| i as f32),
            f.wind_level(),
            f.gliding as u8 as f32,
            f.boost,
            r.respawn_flash,
            event as u8 as f32,
            next as f32,
            p.0,
            p.1,
            p.2,
            r.safe as f32,
            r.celebration,
            s.view.outfit as f32,
            r.ticks as f32,
            lift,
            rising,
            r.bells.switches as f32,
            r.bells.bridges as f32,
            r.bells.active() as f32,
            r.bells.last().map_or(-1., |n| n as f32),
            r.edge_heading().is_some() as u8 as f32,
            r.edge_heading().map_or(0., |v| v.0.atan2(-v.2)),
            r.recovery as u8 as f32,
        ];
        s.header.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn plan() -> *const i16 {
    with(|s| {
        s.plan.clear();
        let mut flags = 0;
        for &p in &s.studio.course().pads {
            let order = if p.kind == Kind::Flag {
                flags += 1;
                flags
            } else {
                0
            };
            s.plan.extend([
                p.kind as i16,
                p.x,
                p.h,
                p.z,
                p.w as i16,
                p.d as i16,
                p.ink as i16,
                p.turn as i16,
                p.ribbon as i16,
                order,
            ]);
        }
        s.plan.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn name_len() -> usize {
    with(|s| s.studio.course().name.len())
}
#[unsafe(no_mangle)]
pub extern "C" fn name_ptr() -> *const u8 {
    with(|s| s.studio.course().name.as_ptr())
}

#[unsafe(no_mangle)]
pub extern "C" fn reserve(length: usize) -> *mut u8 {
    with(|s| {
        if length > BUFFER_LIMIT {
            return std::ptr::null_mut();
        }
        s.transfer.resize(length, 0);
        s.transfer.as_mut_ptr()
    })
}
#[unsafe(no_mangle)]
pub extern "C" fn rename() -> u32 {
    with(|s| {
        let Ok(name) = std::str::from_utf8(&s.transfer) else {
            return Error::BadName as u32;
        };
        let result = s.studio.apply(Edit::Rename(name.to_owned()));
        s.edited(result)
    })
}
#[unsafe(no_mangle)]
pub extern "C" fn load() -> u32 {
    with(|s| {
        if s.transfer.len() > MAX_BYTES {
            return Error::Damaged as u32;
        }
        match Course::decode(&s.transfer) {
            Ok(c) => {
                s.open(c);
                0
            }
            Err(e) => e as u32,
        }
    })
}
#[unsafe(no_mangle)]
pub extern "C" fn save() -> usize {
    with(|s| {
        s.transfer = s.studio.course().encode();
        s.transfer.len()
    })
}
#[unsafe(no_mangle)]
pub extern "C" fn transfer() -> *const u8 {
    with(|s| s.transfer.as_ptr())
}

// Replay points are quantized in centimetres and milliradians at 20 Hz.
#[unsafe(no_mangle)]
pub extern "C" fn trace() -> usize {
    with(|s| {
        s.transfer.clear();
        for point in &s.run.trace {
            let V(x, y, z) = point.feet;
            for v in [x * 100., y * 100., z * 100., point.facing * 1000.] {
                s.transfer.extend((v.round() as i16).to_le_bytes());
            }
        }
        s.transfer.len()
    })
}
#[unsafe(no_mangle)]
pub extern "C" fn ghost() {
    with(|s| {
        s.view.ghost.clear();
        s.view.ghost_poses.clear();
        for bytes in s.transfer.as_chunks::<8>().0 {
            let read = |i: usize| i16::from_le_bytes([bytes[i], bytes[i + 1]]) as f32;
            s.view.ghost.push(TracePoint {
                feet: V(read(0), read(2), read(4)) * 0.01,
                facing: read(6) * 0.001,
            });
        }
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn refresh() {
    with(|s| s.dirty = true);
}
#[unsafe(no_mangle)]
pub extern "C" fn background() -> *const u8 {
    with(|s| {
        if !s.dirty {
            return std::ptr::null();
        }
        scene::background(&mut s.still, s.studio.course());
        s.dirty = false;
        s.still.vertices.as_ptr().cast()
    })
}
#[unsafe(no_mangle)]
pub extern "C" fn foreground(clock: f32) -> *const u8 {
    with(|s| {
        s.overlay = scene::foreground(&mut s.live, &s.studio, &s.run, &s.view, clock);
        s.live.vertices.as_ptr().cast()
    })
}
#[unsafe(no_mangle)]
pub extern "C" fn overlay() -> usize {
    with(|s| s.overlay)
}
#[unsafe(no_mangle)]
pub extern "C" fn vertices(layer: u32) -> usize {
    with(|s| {
        if layer == 0 {
            s.still.vertices.len()
        } else {
            s.live.vertices.len()
        }
    })
}
