use kiteyard::{
    codec::checksum,
    edit::{Edit, Studio},
    flight::{Event, Input, Run},
    lab::{Chart, Leg},
    repairs::Job,
    trails,
    yard::{Course, Error, Kind::*, Pad},
};

fn lane(color: u8) -> Course {
    let p = Pad::new;
    let c = Course::new(
        "Eight bells",
        0,
        vec![
            p(Start, 0, 16, 0, 6, 6, 0),
            p(Bell, 0, 8, 0, 6, 6, color).ribbon(),
            p(Bridge, 0, 0, 0, 6, 6, color).ribbon(),
            p(Flag, 0, -8, 0, 6, 6, 2),
            p(Gate, 0, -16, 0, 6, 6, 3),
        ],
    );
    c.validate().unwrap();
    c
}

// Use ordinary controls, releasing the jump on landing before the next leap.
fn leap(c: &Course, r: &mut Run, id: usize, dt: f32) -> bool {
    let falls = r.falls;
    for _ in 0..360 {
        let distance = r.flyer.feet.2 - c.pads[id].anchor().2;
        let input = Input {
            forward: (distance * 0.72).clamp(-1., 1.),
            jump: true,
            ..Input::default()
        };
        r.advance(c, dt, input);
        if r.flyer.grounded == Some(id) {
            r.advance(c, dt, Input::default());
            return true;
        }
        if r.falls != falls || r.complete {
            break;
        }
    }
    false
}

#[test]
fn all_channels_work_at_six_frame_rates() {
    for color in 0..8 {
        for dt in [1. / 120., 1. / 60., 1. / 30., 0.083, 0.135, 0.2] {
            let c = lane(color);
            let mut r = Run::new(&c);
            let mask = 1 << color;
            assert_eq!(r.bells.switches, mask);
            assert_eq!(r.bells.bridges, mask);
            assert!(!c.pads[2].available(r.bells.active()));
            assert!(leap(&c, &mut r, 1, dt), "{color} {dt} {:?}", r.flyer.feet);
            assert_eq!(r.take_event(), Event::Bell);
            assert_eq!(r.bells.last(), Some(color));
            assert_eq!(r.bells.active(), mask);
            assert!(c.pads[2].available(r.bells.active()));
            assert!(leap(&c, &mut r, 2, dt));
            assert!(leap(&c, &mut r, 3, dt));
            assert_eq!(r.count, 2);
            assert_eq!(r.safe, 3);
            assert_eq!(r.passed, 1);
            assert!(leap(&c, &mut r, 4, dt));
            assert!(r.complete);
            assert_eq!(r.falls, 0);
            assert_eq!(r.take_event(), Event::Finish);
        }
    }
}

#[test]
fn an_unmatched_bridge_has_no_footing_or_ribbon() {
    for color in 0..8 {
        let mut c = lane(color);
        c.pads[2].ink = (color + 1) % 8;
        let mut r = Run::new(&c);
        assert!(leap(&c, &mut r, 1, 0.05));
        assert!(!leap(&c, &mut r, 2, 0.05));
        assert_eq!(r.falls, 1);
        assert_eq!(r.flyer.grounded, Some(0));
        assert!(r.used(1) && r.collected[1]);
        assert!(!r.used(2) && !r.collected[2]);
        assert_eq!(r.count, 1);
        // Ringing the same bell again never closes another route.
        let before = r.bells.age(c.pads[1], r.seconds);
        assert!(leap(&c, &mut r, 1, 0.05));
        assert!(r.bells.age(c.pads[1], r.seconds) > before);
        assert_eq!(r.bells.active(), 1 << color);
    }
}

#[test]
fn a_landing_opens_every_match_but_overflight_does_not() {
    let mut c = lane(4);
    c.pads.push(Pad::new(Bridge, 8, -8, 0, 6, 6, 4));
    c.pads.push(Pad::new(Bridge, -8, -8, 0, 6, 6, 6));
    c.validate().unwrap();
    let mut r = Run::new(&c);
    for _ in 0..135 {
        r.advance(
            &c,
            1. / 120.,
            Input {
                forward: 1.,
                jump: true,
                ..Input::default()
            },
        );
    }
    assert!(r.flyer.grounded.is_none());
    assert!(c.pads[1].spans(r.flyer.feet, c.pads[1].anchor(), 0.));
    assert_eq!(r.bells.active(), 0);
    for _ in 0..65 {
        r.advance(&c, 1. / 120., Input::default());
    }
    assert!(r.used(1));
    assert!(c.pads[2].available(r.bells.active()));
    assert!(c.pads[5].available(r.bells.active()));
    assert!(!c.pads[6].available(r.bells.active()));
}

#[test]
fn a_fall_at_a_flag_preserves_links_but_each_new_pilot_starts_cold() {
    let c = lane(7);
    let mut r = Run::in_meet(&c);
    for id in 1..=3 {
        assert!(leap(&c, &mut r, id, 0.05));
    }
    let side = Input {
        side: 1.,
        ..Input::default()
    };
    for _ in 0..360 {
        r.advance(&c, 1. / 120., side);
        if r.falls > 0 {
            break;
        }
    }
    assert_eq!(r.falls, 1);
    assert_eq!(r.flyer.grounded, Some(3));
    assert_eq!(r.bells.active(), 128);
    assert_eq!(r.count, 2);
    r.recover(&c);
    assert_eq!(r.bells.active(), 128);
    for fresh in [Run::new(&c), Run::in_meet(&c)] {
        assert_eq!(fresh.bells.active(), 0);
        assert_eq!(fresh.bells.last(), None);
        assert_eq!(fresh.count, 0);
    }
}

#[test]
fn the_lab_cannot_power_an_orphan_and_rewinds_the_chosen_scenario() {
    let mut c = lane(5);
    c.pads[1].kind = Deck;
    c.pads.push(Pad::new(Bell, 8, 8, 0, 6, 6, 5));
    let closed = Chart::preview(&c, 1, 2, 0).unwrap();
    assert!(!closed.arrived);
    let open = Chart::with_bells(&c, 1, 2, 0, true).unwrap();
    assert!(open.arrived);
    assert_eq!(open.leg.active(), 32);
    assert!(Chart::preview(&c, 2, 3, 0).unwrap().arrived);
    let mut test = open.leg.launch(&c).unwrap();
    test.recover(&c);
    assert_eq!(test.seconds, 0.);
    assert_eq!(test.bells.active(), 32);
    assert!(leap(&c, &mut test, 2, 0.05));
    assert!(test.complete);
    c.pads.pop();
    assert!(!Chart::with_bells(&c, 1, 2, 0, true).unwrap().arrived);
    assert!(Leg::new(&c, 2, 3).is_none());
    assert_eq!(open.leg.launch(&c).unwrap().bells.active(), 0);
    c.pads[1].kind = Bell;
    assert!(Chart::preview(&c, 1, 2, 0).unwrap().arrived);
}

#[test]
fn reachability_revisits_a_waiting_span_without_allowing_a_cycle() {
    let p = Pad::new;
    let mut c = Course::new(
        "Detour",
        0,
        vec![
            p(Start, 0, 12, 0, 6, 6, 0),
            p(Bridge, 0, 0, 0, 6, 6, 3),
            p(Gate, 0, -12, 0, 6, 6, 2),
            // Only the start has a straight jump to the bridge. The bell
            // sits off the route, just inside the jump back to the start.
            p(Bell, 12, 12, 0, 6, 6, 3),
        ],
    );
    c.validate().unwrap();
    assert_eq!(c.isolated(), None);
    c.pads.swap(1, 3);
    assert_eq!(c.isolated(), None);
    c.pads[1].ink = 5;
    assert_eq!(c.isolated(), Some(2));
    c.pads[1] = p(Bell, 0, -24, 0, 6, 6, 3);
    assert_eq!(c.isolated(), Some(2));
}

#[test]
fn repaint_duplicate_and_undo_keep_the_shared_file_exact() {
    let c = lane(7);
    let mut s = Studio::new(c.clone());
    s.select(Some(2));
    let before = c.encode();
    s.apply(Edit::Duplicate).unwrap();
    assert_eq!(s.selected_pad().unwrap().kind, Bridge);
    assert_eq!(s.selected_pad().unwrap().ink, 7);
    let mut changed = s.selected_pad().unwrap();
    changed.ink = 3;
    s.apply(Edit::Replace(changed)).unwrap();
    let info = s.course().encode();
    let other = Course::decode(&info).unwrap();
    assert_eq!(other.channels(Bridge), 136);
    assert_eq!(other.channels(Bell), 128);
    assert_eq!(other.encode(), info);
    s.undo().unwrap();
    s.undo().unwrap();
    assert_eq!(s.course().encode(), before);
    s.redo().unwrap();
    s.redo().unwrap();
    assert_eq!(s.course().encode(), info);
    changed.ink = 8;
    assert_eq!(s.apply(Edit::Replace(changed)), Err(Error::Outside));
    assert_eq!(s.course().encode(), info);
    let mut job = Studio::repair(Job::open(0).unwrap(), None).unwrap();
    for kind in [Bell, Bridge] {
        assert_eq!(
            job.apply(Edit::Append(Pad::new(kind, 0, 5, 0, 6, 6, 0))),
            Err(Error::WrongPart)
        );
    }
}

#[test]
fn earlier_courses_are_byte_stable_and_unknown_roles_stay_invalid() {
    let legacy = [
        75, 73, 84, 69, 1, 0, 2, 9, 77, 121, 32, 115, 107, 121, 119, 97, 121, 0, 0, 8, 0, 0, 0, 7,
        6, 6, 0, 0, 0, 0, 0, 248, 255, 0, 0, 8, 6, 6, 2, 0, 0, 84, 192, 56, 109,
    ];
    assert_eq!(trails::empty().encode(), legacy);
    assert_eq!(Course::decode(&legacy).unwrap(), trails::empty());
    let c = lane(2);
    let bytes = c.encode();
    let first_kind = 8 + c.name.len() + 6;
    assert_eq!(bytes[first_kind + 12], 14);
    assert_eq!(bytes[first_kind + 24], 15);
    for i in 0..bytes.len() {
        let mut damaged = bytes.clone();
        damaged[i] ^= 1;
        assert_eq!(Course::decode(&damaged), Err(Error::Damaged));
    }
    let mut invalid = bytes;
    invalid[first_kind + 12] = 16;
    let end = invalid.len() - 4;
    let hash = checksum(&invalid[..end]);
    invalid[end..].copy_from_slice(&hash.to_le_bytes());
    assert_eq!(Course::decode(&invalid), Err(Error::Invalid));
}
