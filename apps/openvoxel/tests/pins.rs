use duskvale::{
    game::Game,
    material::*,
    math::*,
    pins::{MAX_PINS, Pins},
    plans::Project,
    player::{Input, blocked},
    terrain::*,
    trail::Trail,
};

#[test]
fn tracking_survives_rename_and_removing_an_earlier_place() {
    let mut sites = Pins::default();
    for i in 0..MAX_PINS {
        assert!(sites.add(Cell(72, 14, 92 + i as i32), &format!("Pier {}", i + 1)));
        assert_eq!(sites.tracked(), Some(i));
    }
    assert!(!sites.add(Cell(73, 14, 92), "Overflow"));
    assert!(!sites.track(Some(9)));
    assert!(sites.track(Some(4)));
    assert!(sites.rename(4, "風 · Sunset"));
    assert!(sites.remove(2));
    assert_eq!(sites.tracked(), Some(3));
    assert_eq!(sites.entries()[3].name, "風 · Sunset");
    assert!(sites.remove(3));
    assert_eq!(sites.tracked(), None);
    assert!(!sites.remove(10));
    assert!(!sites.rename(0, "Bad\nname"));
    assert!(!sites.add(Cell(-1, 1, 1), "Out of bounds"));
    assert!(!sites.add(Cell(72, 14, 92), "Duplicate location"));
    assert!(!sites.add(Cell(70, 1, 1), "   "));
    assert!(!sites.add(Cell(70, 1, 1), " Leading space"));
    assert!(!sites.add(Cell(70, 1, 1), &"山".repeat(25)));
    assert!(sites.add(Cell(70, 1, 1), &"山".repeat(24)));
    assert!(sites.track(None));
}

fn reseal(bytes: &mut [u8]) {
    let (body, tail) = bytes.split_at_mut(bytes.len() - 4);
    let hash = body.iter().fold(0x811c9dc5_u32, |h, &b| {
        (h ^ b as u32).wrapping_mul(0x01000193)
    });
    tail.copy_from_slice(&hash.to_le_bytes());
}

#[test]
fn saves_are_compatible_and_reject_bad_places_even_if_resealed() {
    let mut game = Game::new(7031, false);
    let before = game.save();
    assert_eq!(before[4], 2);
    let at = before.len() - 4;
    assert!(game.pins.add(HOME.cell(), "山"));
    let full = game.save();
    assert_eq!(full[4], 3);
    assert_eq!(full[at], 1);
    assert_eq!(Game::load(&full).unwrap().save(), full);
    for (field, byte) in [
        (0, 0),
        (0, 9),
        (1, 2),
        (2, 144),
        (3, 0),
        (3, 56),
        (4, 255),
        (5, 1),
        (5, 255),
        (6, 255),
    ] {
        let mut broken = full.clone();
        broken[at + field] = byte;
        reseal(&mut broken);
        assert!(Game::load(&broken).is_none(), "{field} {byte}");
    }
    assert!(game.pins.remove(0));
    assert_eq!(game.save(), before);
    game.construct(game.ahead(Project::Haven)).unwrap();
    assert!(game.pins.add(HOME.cell(), "Cabin"));
    assert!(game.pins.add(Cell(72, 14, 92), "Fish & ferns"));
    assert!(game.pins.track(Some(0)));
    let loaded = Game::load(&game.save()).unwrap();
    assert_eq!(game.pins, loaded.pins);
    assert_eq!(game.world.havens(), loaded.world.havens());
    assert_eq!(game.save(), loaded.save());
}

#[test]
fn interior_pins_remember_their_floor_and_walls_close_a_path() {
    let mut game = Game::new(7031, false);
    game.construct(game.ahead(Project::Haven)).unwrap();
    let key = game.world.havens()[0];
    assert!(game.visit_haven(key));
    let interior = Trail::here(&game).unwrap();
    let rooftop = Trail::surface(&game.world, 72, 108).unwrap();
    assert_eq!(interior, Cell(72, 18, 108));
    assert_eq!(rooftop, Cell(72, 22, 108));
    game.visit(0);
    assert!(Trail::to_pin(&game, interior).is_some());
    assert!(Trail::to_pin(&game, rooftop).is_none());
    game.world.edit(interior, GLASS);
    assert!(Trail::to_pin(&game, interior).is_none());
    game.world.edit(interior, AIR);
    assert!(Trail::to_pin(&game, interior).is_some());
    assert!(Trail::surface(&game.world, -1, 1).is_none());
    assert!(Trail::surface(&game.world, 144, 1).is_none());
}

fn follow(game: &mut Game, destination: Cell, dt: f32) -> bool {
    let mut trail = Trail::to_pin(game, destination).expect("reachable pin");
    assert_eq!(trail.steps().last(), Some(&destination));
    let mut swam = false;
    let before = game.player.feet;
    let mut idle = Input::default();
    trail.steer(game, dt, &mut idle, true);
    assert_eq!(game.player.feet, before);
    assert_eq!((idle.forward, idle.right), (0., 0.));
    game.tick(dt, idle);
    for _ in 0..(70. / dt) as usize {
        let mut input = Input {
            forward: 1.,
            ..Input::default()
        };
        trail.steer(game, dt, &mut input, false);
        game.tick(dt, input);
        assert!(!blocked(&game.world, game.player.feet));
        swam |= game.player.swimming;
        if trail.at_end() {
            break;
        }
    }
    let feet = game.player.feet;
    assert!(
        trail.at_end(),
        "{} {dt}: {feet:?} heading to {destination:?}, next {:?}",
        game.world.seed,
        trail.current()
    );
    let mut held = Input {
        forward: 1.,
        ..Input::default()
    };
    trail.steer(game, dt, &mut held, true);
    assert_eq!((held.forward, held.right), (0., 0.));
    let to = destination.center() - feet;
    assert!(to.0.hypot(to.2) < 0.25, "stopped at {feet:?}");
    swam
}

#[test]
fn routes_reach_their_exact_standing_cell_and_swim_around_the_island() {
    for seed in [0, 42, 7031, u32::MAX] {
        let mut game = Game::new(seed, false);
        for dt in [1. / 60., 0.13, 0.2] {
            let lake = Trail::surface(&game.world, 72, 85).unwrap();
            assert!(follow(&mut game, lake, dt));
            assert!(follow(&mut game, HOME.cell(), dt));
        }
    }
}
