use kiteyard::{codec::*, edit::*, math::*, trails::*, yard::*};

#[test]
fn all_supplied_and_generated_worlds_validate_and_round_trip() {
    for course in (0..4).map(trail).chain((0..64).map(generated)) {
        course
            .validate()
            .unwrap_or_else(|e| panic!("{}: {e:?}", course.name));
        let bytes = course.encode();
        assert!(bytes.len() <= MAX_BYTES);
        assert_eq!(Course::decode(&bytes), Ok(course.clone()));
        assert_eq!(course.isolated(), None);
    }
    assert_eq!(generated(32), generated(32));
    assert_ne!(generated(32), generated(33));
}

#[test]
fn malformed_or_overlapping_imports_fail_validation() {
    let mut course = trail(0);
    let mut bytes = course.encode();
    for n in 0..bytes.len() {
        assert!(Course::decode(&bytes[..n]).is_err());
    }
    bytes[11] ^= 0x80;
    assert_eq!(Course::decode(&bytes), Err(Error::Damaged));
    course.pads[1] = Pad {
        kind: Kind::Deck,
        ..course.pads[0]
    };
    assert_eq!(Course::decode(&course.encode()), Err(Error::Crowded));
    course.pads[1].x = i16::MIN;
    assert_eq!(Course::decode(&course.encode()), Err(Error::Outside));
    course.pads.remove(0);
    assert_eq!(Course::decode(&course.encode()), Err(Error::Endpoint));
}

#[test]
fn atomic_edits_keep_history_and_cannot_remove_endpoints() {
    let initial = empty();
    let mut studio = Studio::new(initial.clone());
    let pad = Pad::new(Kind::Deck, 0, 0, 0, 5, 4, 1).ribbon();
    assert!(initial.isolated().is_some());
    studio.select(Some(initial.start()));
    assert_eq!(studio.apply(Edit::Delete), Err(Error::Endpoint));
    assert_eq!(studio.apply(Edit::Replace(pad)), Err(Error::Endpoint));
    assert_eq!(studio.history(), (0, 0));
    studio.apply(Edit::Append(pad)).unwrap();
    assert_eq!(studio.course().isolated(), None);
    studio.apply(Edit::Rotate).unwrap();
    assert_eq!(studio.selected_pad().unwrap().d, 5);
    studio.undo().unwrap();
    assert_eq!(studio.apply(Edit::Append(pad)), Err(Error::Crowded));
    assert_eq!(studio.history(), (1, 1));
    studio.redo().unwrap();
    studio.undo().unwrap();
    studio.apply(Edit::Duplicate).unwrap();
    assert_eq!(studio.history(), (2, 0));
    assert_eq!(studio.course().ribbons(), 2);
    studio.undo().unwrap();
    studio.undo().unwrap();
    assert_eq!(studio.course(), &initial);
}

#[test]
fn reordering_changes_flag_sequence_but_keeps_position_selected() {
    let course = trail(0);
    let mut studio = Studio::new(course.clone());
    let flags = course.flags();
    studio.select(Some(flags[1]));
    studio.apply(Edit::Earlier).unwrap();
    assert_eq!(studio.selected_pad(), Some(course.pads[flags[1]]));
    assert_eq!(studio.selected(), Some(flags[0]));
    studio.apply(Edit::Later).unwrap();
    assert_eq!(studio.course(), &course);
    studio.apply(Edit::Rename("潮の庭".to_string())).unwrap();
    assert_eq!(
        Course::decode(&studio.course().encode()).unwrap().name,
        "潮の庭"
    );
}

#[test]
fn picking_follows_highest_visible_pad() {
    let mut course = empty();
    course.pads.push(Pad::new(Kind::Draft, 0, 8, 10, 5, 4, 1));
    assert_eq!(course.pick(V(0., 25., 8.), -Y), Some(2));
    assert_eq!(course.pick(V(0., 4., 8.), -Y), Some(0));
    assert_eq!(course.pick(V(0., 2., 8.), X), None);
}
