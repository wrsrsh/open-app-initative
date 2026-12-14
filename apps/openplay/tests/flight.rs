use kiteyard::{flight::*, math::*, trails::*, yard::*};

fn walk(run: &mut Run, course: &Course, frames: usize, input: Input) {
    for _ in 0..frames {
        run.advance(course, 1. / 60., input);
    }
}

#[test]
fn time_begins_with_input_and_gliding_reduces_fall() {
    let course = empty();
    let mut hold = Run::new(&course);
    let mut tap = Run::new(&course);
    walk(&mut hold, &course, 120, Input::default());
    assert_eq!(hold.ticks, 0);
    let up = Input {
        jump: true,
        ..Input::default()
    };
    walk(&mut hold, &course, 47, up);
    walk(&mut tap, &course, 1, up);
    walk(&mut tap, &course, 46, Input::default());
    assert!(hold.flyer.feet.1 > tap.flyer.feet.1 + 0.7);
    assert!(hold.flyer.gliding && !tap.flyer.gliding);
    assert_eq!(hold.ticks, tap.ticks);
    assert!(hold.flyer.wind_level() < 1.);
}

#[test]
fn a_moving_pad_carries_the_rider_without_input() {
    let course = trail(0);
    let id = 8;
    let mut run = Run::new(&course);
    run.flyer.grounded = Some(id);
    run.flyer.feet = course.pads[id].center(0.);
    run.ticks = 1;
    walk(&mut run, &course, 100, Input::default());
    assert!((run.flyer.feet - course.pads[id].center(run.seconds)).length() < 0.01);
    assert_eq!(run.flyer.grounded, Some(id));
}

fn drop_on(run: &mut Run, course: &Course, i: usize) {
    run.flyer.grounded = None;
    run.flyer.feet = course.pads[i].center(run.seconds) + Y * 0.1;
    run.flyer.velocity = Y * (-29.);
    run.ticks = run.ticks.max(1);
    run.advance(course, 1. / 120., Input::default());
}

#[test]
fn flags_in_order_unlock_the_gate_and_anchor_recovery() {
    let course = trail(0);
    let mut run = Run::new(&course);
    drop_on(&mut run, &course, 7);
    assert_eq!(run.take_event(), Event::OutOfOrder);
    drop_on(&mut run, &course, 9);
    assert_eq!(run.take_event(), Event::Locked);
    drop_on(&mut run, &course, 3);
    assert_eq!(run.take_event(), Event::Flag);
    run.flyer.feet = V(70., -9., 60.);
    run.flyer.grounded = None;
    run.advance(&course, 1. / 60., Input::default());
    assert_eq!(run.falls, 1);
    assert_eq!(run.flyer.grounded, Some(3));
    drop_on(&mut run, &course, 7);
    assert_eq!(run.passed, 2);
    drop_on(&mut run, &course, 9);
    assert!(run.complete);
    let time = run.seconds;
    walk(&mut run, &course, 10, Input::default());
    assert_eq!(run.seconds, time);
}

#[test]
fn ribbon_is_unique_and_paper_tears_then_restores() {
    let course = trail(0);
    let mut run = Run::new(&course);
    drop_on(&mut run, &course, 2);
    drop_on(&mut run, &course, 2);
    assert_eq!(run.count, 1);
    drop_on(&mut run, &course, 6);
    assert!(run.tearing(6));
    walk(&mut run, &course, 51, Input::default());
    assert!(run.missing(6));
    assert_eq!(run.flyer.grounded, None);
    walk(&mut run, &course, 180, Input::default());
    assert!(!run.missing(6));
}

#[test]
fn replay_interpolates_across_north_and_ends_cleanly() {
    let a = TracePoint {
        feet: ZERO,
        facing: 3.1,
    };
    let b = TracePoint {
        feet: X,
        facing: -3.1,
    };
    let midpoint = trace_at(&[a, b], TRACE_STEP * 0.5).unwrap();
    assert_eq!(midpoint.feet, X * 0.5);
    assert!(midpoint.facing > 3.1);
    assert!(trace_at(&[], 0.).is_none());
    assert!(trace_at(&[a], TRACE_STEP).is_none());
}

// Exercise every jump using only the same direction and jump inputs as play.
// This steers toward the next pad, with a short look-ahead for ferries.
fn pilot(course: &Course) -> Run {
    let mut run = Run::new(course);
    let mut target = 1usize;
    let mut held = false;
    for _ in 0..60 * 65 {
        let f = run.flyer;
        let goal = course.pads[target];
        let aim = goal.center(run.seconds + if f.grounded.is_some() { 0.7 } else { 0.12 });
        let offset = (aim - f.feet).flat();
        let dir = offset.unit();
        let wish = dir * (offset.length() * 0.46).min(1.);
        let jump = if let Some(id) = f.grounded {
            let stand = course.pads[id];
            let edge = !stand.spans(f.feet + dir * 0.66, stand.center(run.seconds), 0.);
            id != target && !held && (edge || offset.length() < 5.9)
        } else {
            true
        };
        run.advance(
            course,
            1. / 60.,
            Input {
                forward: -wish.2,
                side: wish.0,
                jump,
                yaw: 0.,
            },
        );
        held = jump;
        let event = run.take_event();
        if run.complete {
            return run;
        }
        assert_eq!(run.falls, 0, "{} fell before pad {target}", course.name);
        if (run.flyer.grounded == Some(target) && (!goal.ribbon || run.collected[target]))
            || matches!(event, Event::Spring | Event::Draft)
        {
            target += 1;
        }
    }
    panic!("{} timed out on pad {target}, {:?}", course.name, run.flyer);
}

#[test]
fn courier_banks_into_a_glide_turn_and_unwinds_on_recovery() {
    let course = empty();
    let mut run = Run::new(&course);
    let leap = Input {
        forward: 1.,
        jump: true,
        ..Input::default()
    };
    walk(&mut run, &course, 42, leap);
    assert!(run.flyer.gliding);
    assert_eq!(run.flyer.bank, 0.);
    walk(
        &mut run,
        &course,
        12,
        Input {
            forward: 0.,
            side: 1.,
            ..leap
        },
    );
    assert!(run.flyer.gliding && run.flyer.bank > 0.15);
    run.recover(&course);
    assert_eq!(run.flyer.bank, 0.);
    assert_eq!(run.flyer.wings, 0.);
}

#[test]
fn school_brakes_then_accepts_a_tap_and_a_held_glide() {
    let course = school();
    course.validate().unwrap();
    assert_eq!(course.isolated(), None);
    let forward = Input {
        forward: 1.,
        ..Input::default()
    };
    let jump = Input {
        jump: true,
        ..forward
    };
    for dt in [1. / 120., 1. / 60., 1. / 30., 0.083, 0.137, 0.2] {
        let mut run = Run::school(&course);
        let hold = |run: &mut Run, input| {
            for _ in 0..(2.4_f32 / dt).ceil() as usize {
                run.advance(&course, dt, input);
            }
        };
        hold(&mut run, forward);
        assert_eq!(run.flyer.grounded, Some(1));
        assert_eq!(run.count, 1);
        assert_eq!(run.flyer.velocity, ZERO);
        run.advance(&course, dt, jump);
        hold(&mut run, forward);
        assert_eq!(run.safe, 2);
        assert_eq!(run.passed, 1);
        assert_eq!(run.flyer.grounded, Some(2));
        assert_eq!(run.flyer.velocity, ZERO);
        hold(&mut run, jump);
        assert_eq!(run.falls, 0);
        assert!(run.complete, "failed to land at dt={dt}, {:?}", run.flyer);
    }
}

#[test]
fn a_short_second_jump_teaches_recovery_and_races_remain_unassisted() {
    let course = school();
    let forward = Input {
        forward: 1.,
        ..Input::default()
    };
    let jump = Input {
        jump: true,
        ..forward
    };
    let mut run = Run::school(&course);
    walk(&mut run, &course, 120, forward);
    for _ in 0..2 {
        walk(&mut run, &course, 1, jump);
        walk(&mut run, &course, 160, forward);
    }
    assert_eq!(run.falls, 1);
    assert!(!run.complete);
    assert_eq!(run.flyer.grounded, Some(2));
    walk(&mut run, &course, 120, jump);
    assert!(run.complete);
    let mut race = Run::new(&course);
    walk(&mut race, &course, 160, forward);
    assert!(race.falls > 0);
}

#[test]
fn every_published_trail_can_be_flown_without_skips() {
    for i in 0..4 {
        let course = trail(i);
        let run = pilot(&course);
        assert_eq!(run.passed, course.flags().len());
        assert_eq!(run.count, course.ribbons());
        assert!(!run.trace.is_empty());
        println!("{} finished in {:.2}s", course.name, run.seconds);
    }
}
