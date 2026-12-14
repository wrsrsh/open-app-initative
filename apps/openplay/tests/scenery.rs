use kiteyard::{edit::*, flight::*, math::*, mesh::*, scene, scenery, trails::empty, yard::*};

#[test]
fn a_floating_prop_is_neither_a_bridge_nor_a_landing_surface() {
    let base = empty();
    let mut decorated = base.clone();
    let balloon = Pad::new(Kind::Balloon, 0, 0, 0, 4, 4, 4);
    let low = Pad::new(Kind::Koi, 9, 4, -12, 6, 3, 1);
    decorated.pads.extend([balloon, low]);
    decorated.validate().unwrap();
    assert_eq!(base.isolated(), decorated.isolated());
    assert_eq!(decorated.isolated(), Some(base.goal()));
    assert_eq!(
        decorated.check_pad(balloon.ribbon(), Some(2)),
        Err(Error::Invalid)
    );
    let mut a = Run::new(&base);
    let mut b = Run::new(&decorated);
    let forward = Input {
        forward: 1.,
        ..Input::default()
    };
    for _ in 0..120 {
        a.advance(&base, 1. / 60., forward);
        b.advance(&decorated, 1. / 60., forward);
        assert_eq!(a.flyer.feet, b.flyer.feet);
        assert_eq!(a.flyer.grounded, b.flyer.grounded);
        assert_eq!(a.falls, b.falls);
    }
    assert!(b.falls > 0);
}

#[test]
fn resize_rotate_duplicate_remove_and_restore_scenery() {
    let mut studio = Studio::new(empty());
    for (i, kind) in [Kind::Balloon, Kind::Koi, Kind::Mill]
        .into_iter()
        .enumerate()
    {
        let item = Pad::new(kind, 12, -15 + 15 * i as i16, 2, 6, 4, (i + 2) as u8);
        studio.apply(Edit::Append(item)).unwrap();
        let taller = Pad { w: 7, h: 4, ..item };
        studio.apply(Edit::Replace(taller)).unwrap();
        studio.apply(Edit::Rotate).unwrap();
        assert_eq!(
            studio.selected_pad().unwrap(),
            Pad {
                turn: 1,
                w: 4,
                d: 7,
                ..taller
            }
        );
        let single = studio.course().clone();
        studio.apply(Edit::Duplicate).unwrap();
        let pair = studio.course().clone();
        assert_eq!(pair.pads.len(), single.pads.len() + 1);
        studio.apply(Edit::Delete).unwrap();
        assert_eq!(studio.course(), &single);
        studio.undo().unwrap();
        assert_eq!(studio.course(), &pair);
        studio.redo().unwrap();
        assert_eq!(studio.course(), &single);
        let bytes = studio.course().encode();
        assert_eq!(Course::decode(&bytes).unwrap(), single);
    }
}

#[test]
fn scenery_can_be_picked_above_the_grid_and_animates_in_both_modes() {
    let mut course = empty();
    let prop = Pad::new(Kind::Balloon, 0, 0, 0, 5, 5, 1);
    course.pads.push(prop);
    let at = V(0., 4., 10.);
    // This ray crosses the balloon but intersects the grid far beyond it.
    assert_eq!(course.pick(at, V(0., -0.1, -1.)), Some(2));
    let mut mesh = Mesh::default();
    for kind in [Kind::Balloon, Kind::Koi, Kind::Mill] {
        mesh.vertices.clear();
        let item = Pad { kind, ..prop };
        scenery::ornament(&mut mesh, item, RED, 0.7);
        assert!(!mesh.vertices.is_empty());
        let count = mesh.vertices.len();
        mesh.vertices.clear();
        scenery::ornament(&mut mesh, item, RED, 1.4);
        assert_eq!(mesh.vertices.len(), count);
    }
    let studio = Studio::new(course);
    let run = Run::new(studio.course());
    for mode in [scene::Mode::Flight, scene::Mode::Build] {
        let view = scene::View {
            mode,
            ..scene::View::default()
        };
        let overlay = scene::foreground(&mut mesh, &studio, &run, &view, 0.6);
        assert!(overlay > 0 && overlay <= mesh.vertices.len());
        assert_eq!(overlay % 3, 0);
        assert_eq!(overlay < mesh.vertices.len(), mode == scene::Mode::Flight);
    }
}
