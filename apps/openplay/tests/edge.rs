use kiteyard::{
    flight::{Input, Miss, Run},
    lab::Leg,
    math::*,
    trails,
    yard::{Course, Kind, Kind::*, Pad},
};

fn move_to(heading: V) -> Input {
    Input {
        side: heading.0,
        forward: -heading.2,
        ..Input::default()
    }
}

fn brace(c: &Course, r: &mut Run, direction: V) {
    r.edge_stops(true);
    let mut stopped = None;
    for _ in 0..20 {
        r.advance(c, 0.1, move_to(direction));
        assert_eq!(r.falls, 0);
        if let Some(v) = r.edge_heading() {
            assert!(v.dot(direction.unit()) > 0.99);
            assert_eq!(r.flyer.velocity, ZERO);
            let ground = r.flyer.grounded.unwrap();
            let relative = r.flyer.feet - c.pads[ground].center(r.seconds);
            let prior = *stopped.get_or_insert(relative);
            assert!((relative - prior).length() < 0.001);
        } else {
            assert!(stopped.is_none(), "edge stop flickered");
        }
    }
    assert!(stopped.is_some());
    r.advance(c, 0.20, Input::default());
    assert!(r.edge_heading().is_some());
}

fn hop(c: &Course, r: &mut Run, glide: bool) {
    let jump = Input {
        jump: true,
        ..Input::default()
    };
    r.advance(c, 0.02, jump);
    assert!(r.edge_heading().is_none() && r.flyer.grounded.is_none());
    for _ in 0..13 {
        r.advance(c, 0.14, if glide { jump } else { Input::default() });
        if r.flyer.grounded.is_some() {
            break;
        }
    }
    assert_eq!(r.falls, 0);
}

fn crossing(kind: Kind, gap: i16) -> Course {
    let p = Pad::new;
    let c = Course::new(
        "Sandbar",
        0,
        vec![
            p(Start, 0, 0, 0, 6, 6, 1),
            p(kind, 0, -6 - gap, 0, 6, 6, 2),
            p(Gate, 0, -15, 0, 6, 6, 3),
        ],
    );
    c.validate().unwrap();
    c
}

#[test]
fn let_go_then_hop_to_the_first_deck_with_or_without_gliding() {
    let c = trails::trail(0);
    for glide in [true, false] {
        let mut r = Run::new(&c);
        brace(&c, &mut r, -Z);
        assert!(r.seconds > 2.);
        assert_eq!(r.passed, 0);
        hop(&c, &mut r, glide);
        assert_eq!(r.flyer.grounded, Some(1));
        assert!(r.used(1) && !r.complete);
    }
}

#[test]
fn a_new_press_can_launch_on_the_landing_frame_but_holding_cannot() {
    let c = trails::trail(0);
    for pressed in [false, true] {
        let mut r = Run::new(&c);
        brace(&c, &mut r, -Z);
        hop(&c, &mut r, true);
        assert_eq!(r.flyer.grounded, Some(1));
        let input = Input {
            jump: true,
            ..Input::default()
        };
        r.advance_with_press(&c, 0.08, input, pressed);
        assert_eq!(r.flyer.grounded.is_none(), pressed);
        assert_eq!(r.flyer.velocity.1 > 0., pressed);
    }
}

#[test]
fn stop_in_any_direction_and_welcome_manual_steering() {
    let c = trails::trail(0);
    for direction in [X, -X, Z, -Z, X + Z, X - Z, -X - Z, Z - X] {
        let mut r = Run::new(&c);
        brace(&c, &mut r, direction);
        let feet = r.flyer.feet;
        r.advance(&c, 0.2, move_to(-direction));
        assert!(r.edge_heading().is_none());
        assert!((r.flyer.feet - feet).dot(direction) < -0.5);
    }
    let mut r = Run::new(&c);
    brace(&c, &mut r, -Z);
    r.advance(
        &c,
        0.05,
        Input {
            jump: true,
            ..Input::default()
        },
    );
    r.advance(&c, 0.2, move_to(X));
    assert!(r.flyer.velocity.0 > 5. && r.flyer.velocity.2.abs() < 0.75);
    r.advance(&c, 0.15, Input::default());
    assert!(
        r.flyer.velocity.2.abs() < 0.75,
        "steering cancelled the hop"
    );
}

#[test]
fn no_brakes_on_joined_decks_or_an_active_boost() {
    for kind in [Deck, Boost] {
        let c = crossing(kind, 0);
        let mut r = Run::new(&c);
        r.edge_stops(true);
        for _ in 0..10 {
            r.advance(&c, 0.1, move_to(-Z));
        }
        assert!(r.used(1));
        assert!(r.edge_heading().is_none());
        if kind == Boost {
            r.advance(&c, 0.2, move_to(-Z));
            assert!(
                r.flyer.grounded.is_none(),
                "a boost still launches at speed"
            );
        }
    }
    let c = crossing(Bridge, 0);
    let mut r = Run::new(&c);
    brace(&c, &mut r, -Z);
    assert!(!r.used(1), "a closed bridge does not count as ground");
}

#[test]
fn a_shuttle_carries_the_waiting_pilot_and_paper_still_tears() {
    let c = crossing(Shuttle, 1);
    let mut r = Run::new(&c);
    brace(&c, &mut r, -Z);
    hop(&c, &mut r, false);
    assert_eq!(r.flyer.grounded, Some(1));
    brace(&c, &mut r, -Z);
    assert_eq!(r.flyer.grounded, Some(1));

    let c = crossing(Paper, 1);
    let mut r = Run::new(&c);
    brace(&c, &mut r, -Z);
    hop(&c, &mut r, false);
    assert_eq!(r.flyer.grounded, Some(1));
    for _ in 0..20 {
        r.advance(&c, 0.1, Input::default());
    }
    assert_eq!(r.falls, 1);
    assert_eq!(r.recovery, Miss::Launch);
}

#[test]
fn recovery_distinguishes_missed_inputs_and_discards_residual_steering() {
    let c = trails::trail(0);
    for reason in [Miss::Step, Miss::Jump, Miss::Glide] {
        let mut r = Run::new(&c);
        brace(&c, &mut r, X);
        r.edge_stops(false);
        assert!(r.edge_heading().is_none());
        for index in 0..20 {
            let jump = reason == Miss::Glide || (index == 0 && reason == Miss::Jump);
            r.advance(&c, 0.19, Input { jump, ..move_to(X) });
            if r.falls > 0 {
                break;
            }
        }
        assert_eq!(r.recovery, reason);
        assert_eq!(r.flyer.feet, c.pads[0].anchor());
        assert_eq!(r.flyer.velocity, ZERO);
        r.advance(&c, 0.2, Input::default());
        assert_eq!(r.recovery, reason);
        r.advance(&c, 0.1, move_to(X));
        assert_eq!(r.recovery, Miss::None);
        r.recover(&c);
        assert_eq!(r.recovery, Miss::None);
    }
}

#[test]
fn school_and_lab_keep_their_own_takeoff_rules() {
    let c = trails::school();
    let mut r = Run::school(&c);
    r.edge_stops(true);
    for _ in 0..25 {
        r.advance(&c, 0.1, move_to(-Z));
    }
    assert_eq!(r.falls, 0);
    assert!(r.edge_heading().is_none());
    let c = trails::trail(0);
    let mut r = Leg::new(&c, 0, 1).unwrap().launch(&c).unwrap();
    r.edge_stops(true);
    for _ in 0..20 {
        r.advance(&c, 0.1, move_to(-Z));
    }
    assert_eq!(r.falls, 1);
    assert!(r.edge_heading().is_none());
}
