use kiteyard::{
    edit::{Edit, Studio},
    flight::{Event, Input, Run},
    math::*,
    yard::{Course, Error, Kind::*, Pad},
};

fn course() -> Course {
    Course::new(
        "First wind",
        0,
        vec![
            Pad::new(Start, 0, 8, 0, 8, 8, 0),
            Pad::new(Hoop, 0, 0, 6, 6, 2, 1).ribbon(),
            Pad::new(Gate, 0, -14, 2, 9, 9, 0),
        ],
    )
}

#[test]
fn a_crossing_uses_the_opening_and_the_actual_direction() {
    let p = course().pads[1];
    let center = p.anchor() - Y * 0.84;
    for turn in 0..4 {
        let ring = if turn % 2 == 0 {
            p.turn(turn)
        } else {
            Pad {
                w: p.d,
                d: p.w,
                ..p
            }
            .turn(turn)
        };
        let axis = ring.heading();
        assert_eq!(ring.ring_radius(), 3.);
        assert_eq!(ring.crossing(center - axis, center + axis), Some(axis));
        assert_eq!(ring.crossing(center + axis, center - axis), Some(-axis));
        assert_eq!(ring.crossing(center - axis, center), Some(axis));
        assert_eq!(ring.crossing(center, center + axis), None);
        assert_eq!(ring.crossing(center - axis, center - axis * 0.1), None);
        assert_eq!(
            ring.crossing(center - axis + Y * 2.7, center + axis + Y * 2.7),
            Some(axis)
        );
        for offset in [
            Y * 2.8,
            -Y * 3.,
            axis.cross(Y) * 3.,
            Y * 2. + axis.cross(Y) * 2.,
        ] {
            assert_eq!(
                ring.crossing(center - axis + offset, center + axis + offset),
                None
            );
        }
        // The intersection, not either endpoint, determines the result.
        assert_eq!(
            ring.crossing(center - axis - Y * 5., center + axis + Y * 5.),
            Some(axis)
        );
    }
}

fn fly(dt: f32, with_ring: bool) -> Run {
    let mut course = course();
    if !with_ring {
        course.pads.remove(1);
    }
    let mut run = Run::new(&course);
    let mut gust = false;
    let mut jumped = false;
    for _ in 0..(5. / dt).ceil() as u32 {
        jumped |= run.flyer.feet.2 < 6.1;
        run.advance(
            &course,
            dt,
            Input {
                forward: 1.,
                jump: jumped,
                ..Input::default()
            },
        );
        if run.take_event() == Event::Gust {
            assert!(!gust);
            gust = true;
            assert_eq!(run.count, 1);
            assert_eq!(run.flyer.wind_level(), 1.);
            assert!(run.flyer.boost > 0. && run.flyer.velocity.1 > 0.);
        }
        if run.complete || run.falls > 0 {
            break;
        }
    }
    assert_eq!(gust, with_ring);
    run
}

#[test]
fn a_single_jump_can_span_a_twenty_two_unit_gap_with_a_hoop() {
    for dt in [1. / 120., 1. / 60., 1. / 30., 0.083, 0.135, 0.2] {
        let run = fly(dt, true);
        assert!(run.complete, "dt={dt}, {:?}", run.flyer);
        assert_eq!((run.count, run.falls), (1, 0));
        let miss = fly(dt, false);
        assert!(!miss.complete && miss.falls > 0);
    }
}

#[test]
fn a_missed_ring_cannot_be_landed_on_or_looted_from_below() {
    let course = course();
    let mut run = Run::new(&course);
    let ring = course.pads[1];
    run.flyer.feet = ring.anchor() + Y * 0.1 - Z * 0.05;
    run.flyer.grounded = None;
    run.flyer.velocity = -Y * 18.;
    run.ticks = 1;
    run.advance(&course, 0.2, Input::default());
    assert!(run.flyer.feet.1 < 0.);
    assert_eq!(run.flyer.grounded, None);
    assert_eq!(run.count, 0);
    assert_eq!(run.flyer.boost, 0.);
    assert!(run.hoop_age(1).is_infinite());
}

#[test]
fn respawning_clears_the_burst_but_keeps_each_ribbon_once() {
    let course = course();
    let mut run = Run::new(&course);
    let press = Input {
        forward: 1.,
        jump: true,
        ..Input::default()
    };
    for lap in 1..=2 {
        run.advance(
            &course,
            0.2,
            Input {
                jump: false,
                ..press
            },
        );
        run.advance(
            &course,
            0.1,
            Input {
                jump: false,
                ..press
            },
        );
        for _ in 0..8 {
            run.advance(&course, 0.1, press);
            if run.hoop_age(1).is_finite() {
                break;
            }
        }
        assert!(run.hoop_age(1) < 0.11);
        assert_eq!(run.count, 1);
        assert!(run.collected[1]);
        run.recover(&course);
        assert_eq!(run.falls, lap);
        assert!(run.hoop_age(1).is_infinite());
        assert_eq!(run.flyer.boost, 0.);
    }
}

#[test]
fn editing_rotates_the_opening_and_preserves_course_bytes() {
    let course = course();
    course.validate().unwrap();
    assert_eq!(course.isolated(), None);
    assert_eq!(course.pick(V(0., 6., 5.), V(0., -0.25, -1.)), Some(1));
    let encoded = course.encode();
    let mut studio = Studio::new(course);
    studio.select(Some(1));
    for turn in 1..=4 {
        studio.apply(Edit::Rotate).unwrap();
        let p = studio.selected_pad().unwrap();
        assert_eq!(p.ring_radius(), 3.);
        assert_eq!(p.turn, turn % 4);
        assert_eq!(
            Course::decode(&studio.course().encode()).unwrap(),
            *studio.course()
        );
    }
    assert_eq!(encoded, studio.course().encode());
    studio.apply(Edit::Duplicate).unwrap();
    assert_eq!(studio.course().ribbons(), 2);
    studio.undo().unwrap();
    assert_eq!(encoded, studio.course().encode());
    let blocked = Pad::new(Deck, 0, 0, 0, 2, 2, 1);
    assert_eq!(studio.apply(Edit::Append(blocked)), Err(Error::Crowded));
    studio.redo().unwrap();
    assert_eq!(studio.course().pads.len(), 4);
}
