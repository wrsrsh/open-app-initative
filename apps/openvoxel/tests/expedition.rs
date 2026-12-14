use duskvale::{game::*, material::*, math::*, player::*, terrain::*};

fn settle(game: &mut Game, frames: u32, input: Input) {
    for _ in 0..frames {
        game.tick(1. / 60., input);
    }
}

#[test]
fn multiple_seeds_have_clear_landings_and_all_needed_resources() {
    for seed in [0, 1, 42, 7031, u32::MAX, 16661] {
        let w = World::new(seed);
        assert!(!blocked(&w, HOME));
        assert_eq!(w.get(Cell(72, 17, 112)), ROOT);
        for p in w.sites {
            assert_eq!(w.get(p), NEST);
            assert_eq!(w.get(p + Cell(0, 5, 0)), RUIN);
            assert!(!blocked(&w, p.base() + Vec3(0.5, -1., 2.5)));
        }
        let mut shores = 0;
        let mut amber = 0;
        for x in 55..90 {
            for z in 82..112 {
                let top = w.top(x, z);
                if w.get(Cell(x, top, z)) == AMBER {
                    amber += 1;
                }
                if w.get(Cell(x, top, z)) == SAND {
                    shores += 1;
                }
            }
        }
        assert!(
            shores > 8 && amber >= 6,
            "seed {seed} has {shores} sand and {amber} amber"
        );
    }
}

#[test]
fn same_seed_reconstructs_every_cell() {
    let a = World::new(441);
    let b = World::new(441);
    let mut has_water = false;
    for i in 0..VOLUME {
        let p = coords(i);
        assert_eq!(index(p), i);
        assert_eq!(a.get(p), b.get(p));
        has_water |= a.get(p) == WATER;
    }
    assert!(has_water);
}

#[test]
fn flood_requires_a_path_to_the_waterline() {
    let mut w = World::new(12);
    let c = Cell(67, 8, 82);
    for x in -1..=1 {
        for z in -1..=1 {
            for y in -1..=SEA - c.1 {
                w.edit(
                    c + Cell(x, y, z),
                    if (x == 0 && z == 0) && y >= 0 {
                        AIR
                    } else {
                        SHALE
                    },
                );
            }
        }
    }
    w.flood();
    assert_eq!(w.get(c), WATER);
    w.edit(c + Cell(0, 1, 0), GLASS);
    w.flood();
    assert_eq!(w.get(c), AIR);
    assert_eq!(w.get(c + Cell(0, 2, 0)), WATER);
}

#[test]
fn precise_axis_casts_reach_the_correct_side_at_a_boundary() {
    let mut world = World::new(0);
    world.edit(Cell(11, 49, 2), SHALE);
    let p = Vec3(12., 49.2, 2.4);
    let hit = cast(&world, p, Vec3(-1., 0., 0.), 0.001).unwrap();
    assert_eq!(hit.face, Cell(1, 0, 0));
    assert_eq!(hit.cell, Cell(11, 49, 2));
    assert_eq!(cast(&world, p, Vec3(1., 0., 0.), 1.), None);
}

#[test]
fn gathering_and_placement_change_inventory_once_and_cannot_bury_player() {
    let mut game = Game::new(24, false);
    let p = Cell(72, 19, 110);
    game.world.edit(p, AMBER);
    game.player.yaw = 0.;
    game.player.pitch = 0.;
    let mine = Input {
        mine: true,
        ..Input::default()
    };
    settle(&mut game, 12, mine);
    assert!(game.progress > 0. && game.progress < 1.);
    game.cancel();
    assert_eq!(game.progress, 0.);
    settle(&mut game, 34, mine);
    assert_eq!(game.event, Event::Gather);
    assert_eq!(game.inventory[AMBER as usize], 2);
    assert_eq!(game.world.get(p), AIR);
    game.world.edit(p + Cell(0, 0, -1), SHALE);
    game.place();
    assert_eq!(game.event, Event::Place);
    assert_eq!(game.world.get(p), PLANK);
    game.place();
    assert_eq!(game.event, Event::Place);
    game.place();
    assert_eq!(game.event, Event::Occupied);
    assert_eq!(game.inventory[PLANK as usize], 14);
    assert_eq!(game.built, 2);
}

#[test]
fn stepping_jumping_flight_and_collision_do_not_tunnel() {
    let mut g = Game::new(21, true);
    g.player.move_to(Vec3(24.5, 45., 36.5));
    g.player.yaw = 0.;
    for z in 26..=37 {
        g.world.edit(Cell(24, 44, z), FIR);
        if z <= 34 {
            g.world.edit(Cell(24, 45, z), FIR);
        }
    }
    for y in 46..=50 {
        g.world.edit(Cell(24, y, 30), FIR);
    }
    let walk = Input {
        forward: 1.,
        ..Input::default()
    };
    settle(&mut g, 1, Input::default());
    settle(&mut g, 120, walk);
    let at = g.player.feet;
    assert!(
        (at.1 - 46.).abs() < 0.01 && at.2 > 31.29 && at.2 < 31.32,
        "{at:?}"
    );
    settle(&mut g, 20, Input { jump: true, ..walk });
    assert!(g.player.feet.1 > 47.2);
    settle(&mut g, 40, walk);
    assert!(g.player.grounded);
    g.player.flying = true;
    settle(
        &mut g,
        60,
        Input {
            jump: true,
            ..Input::default()
        },
    );
    settle(&mut g, 20, walk);
    assert!(g.player.feet.2 < 31.);
}

#[test]
fn signal_trip_has_a_real_material_cost_unlocks_returns_and_survives_reload() {
    let mut g = Game::new(7231, false);
    g.visit(2);
    assert_eq!(g.event, Event::NeedSignal);
    for i in 0..3 {
        let p = g.world.sites[i];
        g.player.move_to(p.base() + Vec3(0.5, -1., 1.5));
        g.relight();
        assert_eq!(g.event, Event::NeedLens);
        g.inventory[AMBER as usize] = 2;
        g.inventory[SAND as usize] = 2;
        g.craft(0);
        assert_eq!(g.inventory[AMBER as usize], 0);
        g.relight();
        assert_eq!(g.inventory[LENS as usize], 0);
        assert_eq!(g.world.get(p), SIGNAL);
    }
    assert_eq!(g.event, Event::Complete);
    g.visit(0);
    g.visit(2);
    assert_eq!(g.event, Event::Travel);
    assert_eq!(g.nearest_site(), Some(1));
    let tile = g.player.feet.cell();
    g.world.edit(tile, FIR);
    g.visit(2);
    assert!(!blocked(&g.world, g.player.feet));
    assert!(g.player.feet.1 > tile.1 as f32);
    g.visit(0);
    let mut saved = g.save();
    let after = Game::load(&saved).unwrap();
    assert_eq!(after.signals, 7);
    assert_eq!(after.save(), saved);
    assert!(Game::load(&saved[..saved.len() - 1]).is_none());
    saved[22] ^= 1;
    assert!(Game::load(&saved).is_none());
}

#[test]
fn protected_landmarks_and_invalid_values_cannot_be_imported() {
    let mut game = Game::new(0, true);
    game.world.edit(Cell(72, 17, 112), SHALE);
    assert!(Game::load(&game.save()).is_none());
    game.world.edits.clear();
    game.player.feet = Vec3(f32::NAN, 19., 37.);
    assert!(Game::load(&game.save()).is_none());
    game.player.feet = Vec3(0., 2., 0.);
    assert!(Game::load(&game.save()).is_none());
}

#[test]
fn backups_keep_tool_order_and_reject_invalid_equipment() {
    let mut g = Game::new(7031, false);
    g.equip(SHALE);
    assert_eq!(g.belt[..2], [SHALE, PLANK]);
    g.selected = GRASS;
    g.equip(AMBER);
    assert_eq!(g.belt[6], AMBER);
    let restored = Game::load(&g.save()).unwrap();
    assert_eq!(restored.belt, g.belt);
    assert_eq!(restored.selected, AMBER);
    g.belt[5] = AMBER;
    assert!(Game::load(&g.save()).is_none());
}

#[test]
fn recipes_are_atomic_and_time_wraps_at_midnight() {
    let mut g = Game::new(987, false);
    let initial = g.inventory;
    g.craft(0);
    assert_eq!(g.event, Event::NeedParts);
    assert_eq!(initial, g.inventory);
    g.inventory[PLANK as usize] = MAX_COUNT - 2;
    let before = g.inventory;
    g.craft(1);
    assert_eq!(before, g.inventory);
    let expected = (g.hour + 12.) % 24.;
    g.rest();
    g.rest();
    assert_eq!(g.day, 2);
    assert!((g.hour - expected).abs() < 0.01);
}
