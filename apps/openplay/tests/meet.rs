//! Two possible lines through the same yard. The straight line arrives
//! sooner, the short detour through the ribbon wins the collection round.
use kiteyard::{
    flight::*,
    meet::*,
    yard::{Course, Kind::*, Pad},
};

fn lane() -> Course {
    let p = Pad::new;
    let course = Course::new(
        "Side bet",
        0,
        vec![
            p(Start, 0, 12, 0, 8, 6, 0),
            p(Deck, 2, 6, 0, 10, 6, 1).ribbon(),
            p(Flag, 0, 0, 0, 8, 6, 2),
            p(Flag, 0, -6, 0, 8, 6, 1),
            p(Gate, 0, -12, 0, 8, 6, 0),
        ],
    );
    course.validate().unwrap();
    course
}

fn fly(course: &Course, detour: bool, dt: f32) -> Run {
    let mut run = Run::new(course);
    for _ in 0..720 {
        let delta = if detour { 2. - run.flyer.feet.0 } else { 0. };
        let input = Input {
            forward: 1.,
            side: (delta * 0.42).clamp(-1., 1.),
            ..Input::default()
        };
        run.advance(course, dt, input);
        if run.complete {
            assert_eq!(run.count, usize::from(detour));
            assert_eq!(run.splits.len(), 2);
            assert!(run.splits[0] < run.splits[1] && run.splits[1] < run.ticks);
            return run;
        }
    }
    panic!("Missed the finish at {:?}", run.flyer.feet)
}

#[test]
fn scoring_can_reward_a_ribbon_detour_while_the_ghost_keeps_exact_times() {
    let yard = lane();
    for dt in [1. / 120., 1. / 30., 0.10, 0.14, 0.2] {
        let direct = fly(&yard, false, dt);
        let detour = fly(&yard, true, dt);
        assert!(direct.ticks < detour.ticks);
        assert!(direct.ticks + SURCHARGE_TICKS > detour.ticks);
        for (rule, winner) in [(Rule::Sprint, 0), (Rule::Ribbons, 1)] {
            let mut meet = Meet::new(&yard, 2, rule).unwrap();
            assert!(!meet.land(&direct, false));
            assert_eq!(meet.begin(), Some(0));
            assert!(meet.land(&direct, false));
            assert!(!meet.land(&direct, false));
            assert!(!meet.rematch());
            let pace = meet.pace.as_ref().unwrap();
            assert_eq!(pace.pilot, 0);
            assert_eq!(pace.trail, direct.trace);
            assert_eq!(pace.split(&Run::new(&yard)), None);
            assert_eq!(pace.split(&direct), Some(0));
            assert_eq!(
                pace.split(&detour),
                Some(detour.splits[1] as i32 - direct.splits[1] as i32)
            );
            assert_eq!(meet.begin(), Some(1));
            assert!(meet.land(&detour, false));
            assert_eq!(meet.next(), None);
            assert_eq!(meet.pace.unwrap().pilot, winner);
            assert_eq!(meet.pilots[winner].wins, 1);
            assert_eq!(meet.pilots[1 - winner].wins, 0);
        }
    }
}

#[test]
fn four_pilots_can_retire_restart_share_a_win_and_rotate_first_place() {
    let course = lane();
    let mut meet = Meet::new(&course, 4, Rule::Sprint).unwrap();
    let on_deck = Run::new(&course);
    let good = fly(&course, false, 0.12);
    let late = fly(&course, true, 0.12);
    for round in 0..5 {
        assert_eq!(meet.round, round as u32 + 1);
        assert!(meet.pace.is_none());
        for turn in 0..4 {
            let id = (round + turn) % 4;
            assert_eq!(meet.begin(), Some(id));
            assert!(meet.flying());
            assert!(!meet.land(&on_deck, false));
            assert!(!meet.land(&good, true));
            assert_eq!(meet.begin(), Some(id));
            assert!(match id {
                0 => meet.land(&on_deck, true),
                1 => meet.land(&late, false),
                _ => meet.land(&good, false),
            });
            assert!(!meet.flying());
        }
        assert_eq!(meet.begin(), None);
        assert_eq!(meet.pilots[0].standing, Standing::Retired);
        assert_eq!(meet.pilots[0].wins, 0);
        assert_eq!(meet.pilots[1].wins, 0);
        for pilot in &meet.pilots[2..] {
            assert_eq!(pilot.wins, round as u32 + 1);
        }
        assert!(meet.rematch());
    }
}

#[test]
fn unfinished_turns_cannot_win_and_courses_without_ribbons_only_offer_sprints() {
    let mut course = lane();
    for n in [0, 1, 5, usize::MAX] {
        assert!(Meet::new(&course, n, Rule::Sprint).is_none());
    }
    course.pads[1].ribbon = false;
    assert!(Meet::new(&course, 3, Rule::Ribbons).is_none());
    let mut meet = Meet::new(&course, 3, Rule::Sprint).unwrap();
    for _ in 0..3 {
        assert!(meet.begin().is_some());
        assert!(meet.land(&Run::new(&course), true));
    }
    assert!(meet.next().is_none());
    assert!(meet.pace.is_none());
    assert!(meet.pilots.iter().all(|p| p.wins == 0));
}
