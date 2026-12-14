use kiteyard::{flight::*, trails::*, yard::*};

// Fly the authored sequence using only movement and jump. Aim through
// each hoop rather than braking at the center of an airborne waypoint.
fn pilot(course: &Course, dt: f32) -> Run {
    let mut run = Run::new(course);
    let mut target = 1;
    let mut held = false;
    for _ in 0..(80. / dt).ceil() as u32 {
        let f = run.flyer;
        let pad = course.pads[target];
        let mut aim = pad.center(run.seconds + if f.grounded.is_some() { 0.7 } else { 0.12 });
        if pad.kind == Kind::Hoop {
            aim += pad.heading() * 4.;
        }
        let offset = (aim - f.feet).flat();
        let dir = offset.unit();
        let force = (offset.length() * 0.46).min(1.);
        let moving = dir * force;
        let jump = if let Some(id) = f.grounded {
            let stand = course.pads[id];
            let edge = !stand.spans(
                f.feet + dir * (dt * 8.25 + 0.18).max(0.70),
                stand.center(run.seconds),
                0.,
            );
            id != target && !held && (edge || offset.length() < 5.9)
        } else {
            true
        };
        run.advance(
            course,
            dt,
            Input {
                forward: -moving.2,
                side: moving.0,
                jump,
                yaw: 0.,
            },
        );
        held = jump;
        let event = run.take_event();
        if run.complete {
            return run;
        }
        assert_eq!(
            run.falls, 0,
            "{} fell before {target} at dt={dt} from {:?}",
            course.name, f.feet
        );
        if run.flyer.grounded == Some(target)
            || matches!(event, Event::Gust | Event::Spring | Event::Draft)
        {
            assert!(!pad.ribbon || run.collected[target]);
            target += 1;
        }
    }
    panic!(
        "{} stalled before {target} at dt={dt} at {:?}",
        course.name, run.flyer.feet
    );
}

#[test]
fn routes_survive_roundtrip_and_have_distinct_checkpoints() {
    let mut keys = std::collections::HashSet::new();
    for (id, name) in WIND_NAMES.iter().enumerate() {
        let race = wind_race(id);
        assert_eq!(race.name, *name);
        race.validate().unwrap_or_else(|e| panic!("{name} {e:?}"));
        assert_eq!(race.isolated(), None, "{name}");
        let encoded = race.encode();
        assert!(keys.insert(encoded[encoded.len() - 4..].to_vec()));
        let restored = Course::decode(&encoded).unwrap();
        assert_eq!(restored, race);
        assert_eq!(restored.ribbons(), [3, 4, 4, 8][id]);
        assert_eq!(restored.flags().len(), [2, 2, 2, 3][id]);
        assert!(
            restored
                .pads
                .iter()
                .filter(|p| p.ribbon)
                .all(|p| p.kind == Kind::Hoop)
        );
    }
}

#[test]
fn every_wind_race_is_flyable_through_every_hoop() {
    for id in 0..WIND_NAMES.len() {
        let course = wind_race(id);
        for dt in [1. / 120., 1. / 60., 1. / 30., 0.083, 0.135, 0.2] {
            let run = pilot(&course, dt);
            assert_eq!(run.count, course.ribbons());
            assert_eq!(run.passed, course.flags().len());
            assert_eq!(run.falls, 0);
            println!("{} at dt={dt:.3} took {:.2}s", course.name, run.seconds);
        }
    }
}
