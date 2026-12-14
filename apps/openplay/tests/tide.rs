use kiteyard::{
    edit::{Edit, Studio},
    flight::{Input, Run},
    lab::{Chart, Leg},
    math::{V, Y},
    trails,
    yard::{Course, Error, Kind::*, Pad},
};

fn pier(turn: u8) -> Course {
    let p = Pad::new;
    let c = Course::new(
        "Buoy test",
        0,
        vec![
            p(Start, 0, 8, 0, 7, 7, 0),
            p(Tide, 0, 0, 0, 6, 6, 6).turn(turn).ribbon(),
            p(Gate, 0, -8, 6, 8, 7, 1),
        ],
    );
    c.validate().unwrap();
    c
}

#[test]
fn four_phases_survive_an_edit_and_an_export() {
    let mut studio = Studio::new(trails::empty());
    let before = studio.course().encode();
    let pad = Pad::new(Tide, 0, 0, 2, 6, 4, 6);
    studio.apply(Edit::Append(pad)).unwrap();
    for turn in 0..4 {
        let p = studio.selected_pad().unwrap();
        assert_eq!(p.turn, turn);
        let expected = [-1., 1., 3., 1.][turn as usize];
        assert!((p.center(0.).1 - expected).abs() < 0.00001);
        assert!((p.center(4.).1 - expected).abs() < 0.00001);
        let bytes = studio.course().encode();
        assert_eq!(Course::decode(&bytes).unwrap().encode(), bytes);
        studio.apply(Edit::Rotate).unwrap();
    }
    assert_eq!(studio.selected_pad(), Some(pad));
    for _ in 0..5 {
        studio.undo().unwrap();
    }
    assert_eq!(studio.course().encode(), before);
    studio.redo().unwrap();
    assert_eq!(studio.selected_pad(), Some(pad));
}

#[test]
fn vertical_sweep_reserves_room_in_both_directions() {
    let mut c = pier(0);
    c.pads[1].h = 4;
    assert_eq!(c.pads[1].travel(), Y * 2.);
    for (kind, h) in [(Deck, 10), (Tide, 14)] {
        for sign in [-1, 1] {
            let mut p = Pad::new(kind, 0, 0, 4 + (h - 1) * sign, 4, 4, 0);
            assert_eq!(c.check_pad(p, None), Err(Error::Crowded));
            p.h = 4 + h * sign;
            c.check_pad(p, None).unwrap();
        }
    }
}

#[test]
fn the_deck_carries_a_rider_across_six_cycles_without_drift() {
    for turn in 0..4 {
        for dt in [1. / 120., 1. / 60., 1. / 30., 0.083, 0.135, 0.2] {
            let c = pier(turn);
            let mut run = Leg::new(&c, 1, 2).unwrap().launch(&c).unwrap();
            run.advance(
                &c,
                1. / 120.,
                Input {
                    side: 0.02,
                    ..Input::default()
                },
            );
            let x = run.flyer.feet.0;
            while run.seconds < 24. {
                run.advance(&c, dt, Input::default());
                assert_eq!(run.flyer.grounded, Some(1));
                assert_eq!(run.flyer.feet.1, c.pads[1].center(run.seconds).1);
                assert_eq!(run.flyer.feet.0, x);
                assert_eq!(run.flyer.velocity.1, 0.);
            }
            assert_eq!(run.falls, 0);
            assert_eq!(run.count, 1);
        }
    }
}

#[test]
fn the_surface_can_catch_a_slow_ascent_but_never_from_underneath() {
    let c = pier(1);
    for (start, lands) in [(0.01, true), (-0.01, false), (0.08, false)] {
        let mut r = Run::new(&c);
        r.flyer.grounded = None;
        r.flyer.feet = V(0., start, 0.);
        r.flyer.velocity = Y;
        r.advance(
            &c,
            1. / 120.,
            Input {
                side: 0.01,
                ..Input::default()
            },
        );
        assert_eq!(r.flyer.grounded == Some(1), lands);
    }
}

#[test]
fn a_rising_lift_adds_enough_height_to_reach_the_finish() {
    for (turn, expected) in [(1, true), (3, false)] {
        let c = pier(turn);
        let chart = Chart::preview(&c, 1, 2, 2).unwrap();
        assert_eq!(chart.arrived, expected);
        let mut run = chart.leg.launch(&c).unwrap();
        run.advance(
            &c,
            1. / 120.,
            Input {
                jump: true,
                ..Input::default()
            },
        );
        assert_eq!(run.flyer.velocity.1 > 13., expected);
        run.recover(&c);
        assert_eq!(run.seconds, 0.);
        assert_eq!(run.flyer.feet, c.pads[1].center(0.));
    }
}

// Start an ordinary race in the middle of the dock, steer onto a
// descending tide, then jump toward the arch as the floor rises.
#[test]
fn a_whole_course_can_be_completed_by_waiting_for_the_crest() {
    for dt in [1. / 120., 1. / 60., 1. / 30., 0.083, 0.135, 0.2] {
        let c = pier(2);
        let mut run = Run::new(&c);
        let mut riding = false;
        let mut jump = false;
        for _ in 0..1200 {
            let f = run.flyer;
            if f.grounded == Some(1) {
                riding = true;
                if f.feet.1 > 0.5 && run.seconds > 2. {
                    jump = true;
                }
            }
            let input = Input {
                forward: if jump {
                    1.
                } else if riding {
                    0.
                } else {
                    (f.feet.2 * 0.62).clamp(-1., 1.)
                },
                jump: jump || !riding,
                ..Input::default()
            };
            run.advance(&c, dt, input);
            if run.complete || run.falls > 0 {
                break;
            }
        }
        assert!(
            riding && run.complete && run.falls == 0,
            "dt {dt}, t={} landed={riding} {:?}",
            run.seconds,
            run.flyer.feet
        );
        assert!(run.used(1));
        assert_eq!(run.count, 1);
    }
}
