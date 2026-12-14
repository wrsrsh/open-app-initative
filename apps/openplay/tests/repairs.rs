//! Each flight uses the public fixed-step input and the same editor as a
//! player. A valid course draft alone cannot earn the repair badge.
use kiteyard::{edit::*, flight::*, repairs::*, yard::*};

fn draft(id: usize) -> Studio {
    Studio::repair(Job::open(id).unwrap(), None).unwrap()
}

fn restored(id: usize, alternate: bool) -> Studio {
    let mut s = draft(id);
    while let Some(mut p) = s.job().unwrap().suggestion(s.course(), None) {
        if alternate {
            p.kind = match p.kind {
                Kind::Deck => Kind::Paper,
                Kind::Spring => Kind::Draft,
                k => k,
            };
            p.ribbon = false;
            p.x += 1;
        }
        s.apply(Edit::Append(p)).unwrap();
    }
    s
}

fn fly(course: &Course, dt: f32) -> Run {
    let mut run = Run::new(course);
    let mut targets: Vec<_> = course
        .pads
        .iter()
        .enumerate()
        .filter(|(_, p)| !p.kind.scenic() && p.kind != Kind::Start)
        .map(|(i, p)| (p.z, i))
        .collect();
    targets.sort_unstable();
    let mut held = false;
    for _ in 0..(30. / dt).ceil() as u32 {
        let id = targets.last().unwrap().1;
        let f = run.flyer;
        let piece = course.pads[id];
        let lead = if f.grounded.is_some() { 0.7 } else { 0.12 };
        let mut destination = piece.center(run.seconds + lead);
        if piece.kind == Kind::Hoop {
            destination += piece.heading() * 4.;
        }
        let diff = (destination - f.feet).flat();
        let dir = diff.unit();
        let mut movement = dir * (diff.length() * 0.46).min(1.);
        let jump = if let Some(on) = f.grounded {
            let base = course.pads[on];
            let near_edge = !base.spans(
                f.feet + dir * (dt * 8.25 + 0.18).max(0.70),
                base.center(run.seconds),
                0.,
            );
            if base.kind == Kind::Tide {
                // Jump in the gold zone. Otherwise ease back to the middle
                // of the deck, including when waiting through a full cycle.
                let y = base.center(run.seconds).1;
                let rising = base.center(run.seconds + 0.05).1 > y;
                if !held && rising && y > base.top() + 0.46 {
                    true
                } else {
                    movement = (base.anchor() - f.feet).flat() * 0.46;
                    false
                }
            } else {
                !held && on != id && (near_edge || diff.length() < 5.9)
            }
        } else {
            true
        };
        run.advance(
            course,
            dt,
            Input {
                forward: -movement.2,
                side: movement.0,
                jump,
                yaw: 0.,
            },
        );
        if run.complete {
            return run;
        }
        assert_eq!(
            run.falls, 0,
            "{} fell targeting {piece:?} at {dt}, feet {:?}",
            course.name, f.feet
        );
        if run.used(id) {
            targets.pop();
        }
        run.take_event();
        held = jump;
    }
    panic!(
        "{} stalled at {dt}, feet {:?}, targets {targets:?}",
        course.name, run.flyer.feet
    );
}

#[test]
fn each_order_accepts_more_than_one_physical_solution() {
    assert!(Job::open(JOBS).is_none());
    for id in 0..JOBS {
        for alt in [false, true] {
            let s = restored(id, alt);
            let c = s.course();
            let j = s.job().unwrap();
            c.validate().unwrap();
            assert_eq!(c.isolated(), None);
            for dt in [1. / 120., 1. / 60., 1. / 30., 0.083, 0.135, 0.2] {
                let run = fly(c, dt);
                assert!(j.certified(c, &run));
                assert_eq!(run.falls, 0);
                assert_eq!(run.count, c.ribbons());
                assert_eq!(run.passed, c.flags().len());
                assert_eq!(j.used(c, &run), j.kit.len());
                assert!(!j.certified(c, &Run::new(c)));
            }
        }
    }
}

#[test]
fn protected_starters_and_illegal_parts_do_not_change_history() {
    let mut s = draft(0);
    let original = s.course().clone();
    let part = s.job().unwrap().suggestion(&original, None).unwrap();
    let other = Pad {
        kind: Kind::Boost,
        ..part
    };
    s.select(Some(1));
    assert_eq!(s.apply(Edit::Delete), Err(Error::Fixed));
    assert_eq!(s.apply(Edit::Rotate), Err(Error::Fixed));
    assert_eq!(s.preview(other, None), Err(Error::WrongPart));
    assert_eq!(s.apply(Edit::Append(other)), Err(Error::WrongPart));
    assert_eq!(s.course(), &original);
    assert_eq!(s.history(), (0, 0));
    s.apply(Edit::Append(part)).unwrap();
    let full = s.course().clone();
    let another = Pad { x: 28, ..part };
    assert_eq!(s.preview(another, None), Err(Error::Budget));
    assert_eq!(s.apply(Edit::Append(another)), Err(Error::Budget));
    assert_eq!(s.history(), (1, 0));
    s.undo().unwrap();
    assert_eq!(s.course(), &original);
    assert_eq!(s.apply(Edit::Append(other)), Err(Error::WrongPart));
    s.redo().unwrap();
    assert_eq!(s.course(), &full);
    s.undo().unwrap();
    s.apply(Edit::Append(another)).unwrap();
    assert_eq!(s.redo(), Err(Error::EmptyHistory));
}

#[test]
fn either_order_works_and_drafts_are_portable() {
    let mut s = draft(3);
    let ring = s.job().unwrap().kit[1].suggested;
    s.apply(Edit::Append(ring)).unwrap();
    assert_eq!(s.job().unwrap().remaining(s.course()), Ok(1));
    let copy = Course::decode(&s.course().encode()).unwrap();
    assert!(Studio::repair(Job::open(2).unwrap(), Some(copy.clone())).is_err());
    let mut s = Studio::repair(Job::open(3).unwrap(), Some(copy)).unwrap();
    let remaining = s.job().unwrap().suggestion(s.course(), None).unwrap();
    let extra = Pad { x: 35, ..ring };
    assert_eq!(s.apply(Edit::Append(extra)), Err(Error::Budget));
    s.apply(Edit::Append(remaining)).unwrap();
    let c = s.course();
    let run = fly(c, 0.135);
    assert!(s.job().unwrap().certified(c, &run));
    let mut free = Studio::new(Course::decode(&c.encode()).unwrap());
    free.select(Some(1));
    free.apply(Edit::Delete).unwrap();
}

#[test]
fn the_hint_keeps_a_selected_part_including_the_second_slot() {
    let mut s = draft(3);
    let hint = |s: &Studio, kind| s.job().unwrap().suggestion(s.course(), Some(kind)).unwrap();
    let ring = hint(&s, Kind::Hoop);
    assert_eq!(ring, s.job().unwrap().kit[1].suggested);
    let paper = hint(&s, Kind::Paper);
    assert_eq!(paper.kind, Kind::Paper);
    assert_eq!(paper.z, 17);
    s.apply(Edit::Append(ring)).unwrap();
    assert_eq!(hint(&s, Kind::Hoop).kind, Kind::Deck);
    assert_eq!(hint(&s, Kind::Paper), paper);
    s.apply(Edit::Append(paper)).unwrap();
    assert!(s.job().unwrap().suggestion(s.course(), None).is_none());
}

#[test]
fn installing_the_two_lifts_in_reverse_keeps_the_low_hint() {
    let mut s = draft(6);
    let j = s.job().unwrap();
    let low = j.kit[0].suggested;
    let mut high = j.kit[1].suggested;
    high.x += 1;
    s.apply(Edit::Append(high)).unwrap();
    assert_eq!(s.job().unwrap().remaining(s.course()), Ok(1));
    assert_eq!(
        s.job().unwrap().suggestion(s.course(), Some(Kind::Tide)),
        Some(low)
    );
    s.apply(Edit::Append(low)).unwrap();
    assert_eq!(s.job().unwrap().remaining(s.course()), Ok(0));
    s.undo().unwrap();
    assert_eq!(s.job().unwrap().remaining(s.course()), Ok(1));
    s.redo().unwrap();
    let data = s.course().encode();
    let restored =
        Studio::repair(Job::open(6).unwrap(), Some(Course::decode(&data).unwrap())).unwrap();
    let c = restored.course();
    assert!(restored.job().unwrap().certified(c, &fly(c, 0.135)));
    assert!(Studio::repair(Job::open(4).unwrap(), Some(c.clone())).is_err());
}

#[test]
fn three_part_freight_accepts_all_six_installation_orders() {
    for order in [
        [0, 1, 2],
        [0, 2, 1],
        [1, 0, 2],
        [1, 2, 0],
        [2, 0, 1],
        [2, 1, 0],
    ] {
        let mut s = draft(7);
        for id in order {
            let part = s.job().unwrap().kit[id].suggested;
            assert_eq!(
                s.job().unwrap().suggestion(s.course(), Some(part.kind)),
                Some(part)
            );
            s.apply(Edit::Append(part)).unwrap();
        }
        let job = s.job().unwrap();
        let c = s.course();
        assert!(job.certified(c, &fly(c, 0.135)));
        let mut untouched = Run::new(c);
        untouched.complete = true;
        assert!(!job.certified(c, &untouched));
    }
}

#[test]
fn an_unflown_order_does_not_earn_a_badge() {
    let s = restored(0, false);
    let j = s.job().unwrap();
    let c = s.course();
    let mut run = Run::new(c);
    // Completing a course and proving contact with the repair are
    // independent conditions. A ribbon alone is not a landing.
    run.complete = true;
    let added = j.original.pads.len();
    run.collected[added] = true;
    assert!(!j.certified(c, &run));
    assert_eq!(j.used(c, &run), 0);
    assert!(!j.certified(&j.original, &run));
}
