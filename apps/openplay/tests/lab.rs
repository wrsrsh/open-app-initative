use kiteyard::{
    flight::{Input, Run},
    lab::{Chart, Leg},
    trails,
    yard::{Course, Kind::*, Pad},
};

// Drive just the same buttons available on the keyboard. No positions,
// velocities, contacts or collected ribbons are patched after launch.
fn fly(course: &Course, chart: &Chart, dt: f32) -> Run {
    let mut run = chart.leg.launch(course).unwrap();
    for _ in 0..520 {
        let jump = run.seconds >= chart.jump_at
            && (chart.line.glide() || (!chart.leg.lift() && run.seconds - chart.jump_at < 0.1));
        let input = Input {
            forward: 1.,
            jump,
            yaw: chart.leg.yaw(),
            side: 0.,
        };
        run.advance(course, dt, input);
        if run.complete || run.falls > 0 {
            break;
        }
    }
    run
}

#[test]
fn a_missed_jump_can_be_replaced_with_a_running_glide() {
    let course = trails::empty();
    let original = course.encode();
    let miss = Chart::preview(&course, 0, 1, 1).unwrap();
    assert!(!miss.arrived && miss.closest > 1.);
    let best = Chart::preview(&course, 0, 1, 0).unwrap();
    assert!(best.arrived && best.jump_at > 0. && best.line.glide());
    for dt in [1. / 120., 1. / 60., 1. / 30., 0.075, 0.1, 0.14] {
        let landed = fly(&course, &best, dt);
        assert!(landed.complete, "{dt}: {:?}", landed.flyer.feet);
        assert_eq!(landed.safe, 0);
        assert_eq!(landed.next(&course), 1);
    }
    assert_eq!(original, course.encode());
}

#[test]
fn a_straight_line_can_conclude_with_a_hoop_or_continue_through_it() {
    let mut c = trails::empty();
    c.pads.push(Pad::new(Hoop, 0, 1, 6, 6, 2, 2).ribbon());
    c.validate().unwrap();
    let chart = Chart::preview(&c, 0, 2, 0).unwrap();
    let hoop = fly(&c, &chart, 1. / 60.);
    assert!(chart.arrived && hoop.complete && hoop.used(2));
    assert_eq!(hoop.count, 1);
    let beyond = Chart::preview(&c, 0, 1, 0).unwrap();
    let goal = fly(&c, &beyond, 1. / 120.);
    assert!(beyond.arrived && goal.complete && goal.used(2));
    assert!(goal.ticks > hoop.ticks);
}

#[test]
fn targets_and_restarts_leave_checkpoint_order_unchanged_in_real_runs() {
    let course = trails::trail(0);
    let from = course.flags()[0];
    let to = from + 1;
    let test = Chart::preview(&course, from, to, 0).unwrap();
    let launch = test.leg.launch(&course).unwrap();
    assert_eq!(launch.safe, from);
    assert_eq!(launch.next(&course), to);
    let run = fly(&course, &test, 1. / 120.);
    assert!(run.complete && run.used(to));
    assert_eq!(run.passed, 0);
    let race = Run::new(&course);
    assert_eq!(race.next(&course), from);
    assert_eq!(race.safe, course.start());
    assert!(!race.complete && !race.used(to));
}

#[test]
fn paper_lift_boost_and_shuttle_restart_from_the_same_state() {
    for kind in [Paper, Spring, Draft, Boost, Shuttle] {
        let mut c = trails::empty();
        c.pads.push(Pad::new(kind, 0, 0, 0, 4, 4, 1));
        c.validate().unwrap();
        let leg = Leg::new(&c, 2, 1).unwrap();
        let mut run = leg.launch(&c).unwrap();
        let first = run.flyer;
        for _ in 0..4 {
            run.advance(
                &c,
                0.12,
                Input {
                    forward: 1.,
                    ..Input::default()
                },
            );
            run.recover(&c);
            assert_eq!(run.flyer.feet, first.feet);
            assert_eq!(run.flyer.velocity, first.velocity);
            assert_eq!(run.flyer.boost, first.boost);
            assert_eq!(run.flyer.grounded, first.grounded);
            assert_eq!(run.ticks, 0);
            assert_eq!(run.tearing(2), kind == Paper);
            assert_eq!(run.safe, 2);
            assert_eq!(run.trace.len(), 1);
            for _ in 0..3 {
                run.advance(&c, 0.2, Input::default());
            }
            assert_eq!(run.respawn_flash, 0.);
            assert_eq!(run.ticks, 0);
            assert_eq!(run.flyer.feet, first.feet);
        }
        assert_eq!(run.falls, 4);
    }
}

#[test]
fn no_scenery_as_targets_no_midair_launches_or_dangling_pieces() {
    let mut c = trails::school();
    c.pads.push(Pad::new(Hoop, 0, -17, 6, 4, 2, 4));
    c.validate().unwrap();
    for (a, b) in [
        (0, 0),
        (0, 4),
        (4, 0),
        (3, 2),
        (7, 0),
        (0, usize::MAX),
        (usize::MAX, 0),
    ] {
        assert!(Chart::preview(&c, a, b, 0).is_none());
    }
    assert!(Chart::preview(&c, 0, 1, usize::MAX).is_none());
    let ring = Leg::new(&c, 0, 7).unwrap();
    c.pads.pop();
    assert!(ring.launch(&c).is_none());
}

#[test]
fn every_predicted_contact_can_be_flown_at_120_hz() {
    let mut checks = 0;
    let mut attempts = 0;
    let courses = (0..4)
        .map(trails::trail)
        .chain((0..4).map(trails::wind_race))
        .chain((0..6).map(trails::generated));
    for course in courses {
        for i in 0..course.pads.len() - 1 {
            if Leg::new(&course, i, i + 1).is_none() {
                continue;
            }
            for method in 0..=6 {
                let Some(chart) = Chart::preview(&course, i, i + 1, method) else {
                    continue;
                };
                attempts += 1;
                assert!(chart.closest.is_finite() && chart.jump_at.is_finite());
                assert!(chart.path.len() <= 82);
                assert_eq!(chart.poses.len(), chart.path.len());
                if chart.arrived {
                    let test = fly(&course, &chart, 1. / 120.);
                    assert!(test.complete, "{} {i} {method}", course.name);
                    assert_eq!(test.flyer.feet, chart.path.last().unwrap().feet);
                    assert_eq!(test.seconds, chart.seconds);
                    checks += 1;
                }
            }
        }
    }
    println!("{checks} predicted contacts from {attempts} lines, all reproduced");
    assert!(checks >= 250);
}
