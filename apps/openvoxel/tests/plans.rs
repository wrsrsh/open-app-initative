use duskvale::{
    game::Game,
    material::*,
    math::*,
    plans::*,
    player::{Input, blocked},
    terrain::*,
};
use std::collections::BTreeSet;

fn flat_site() -> Game {
    let mut game = Game::new(7031, true);
    for x in 57..=69 {
        for z in 68..=80 {
            assert!(game.world.top(x, z) < 31);
            game.world.edit(Cell(x, 31, z), SHALE);
        }
    }
    game
}

fn proposal(project: Project) -> Plan {
    Plan {
        project,
        x: 63,
        z: 74,
        turn: 0,
    }
}

#[test]
fn bill_and_undo_include_every_cell_in_every_orientation() {
    let mut game = flat_site();
    let before = game.save();
    for project in PROJECTS {
        let cost = project.cost();
        for turn in 0..4 {
            let plan = Plan {
                turn,
                ..proposal(project)
            };
            let preview = game.preview(plan);
            assert_eq!(preview.status, Status::Ready);
            assert!(preview.cells.len() <= MAX_PIECES);
            let positions: BTreeSet<_> = preview.cells.iter().map(|(p, _)| index(*p)).collect();
            assert_eq!(positions.len(), preview.cells.len());
            assert_eq!(preview.cells.len(), cost.iter().sum::<u16>() as usize);
            let items = game.inventory;
            let receipt = game.construct(plan).unwrap();
            assert_eq!(game.inventory, items);
            assert_eq!(game.built as usize, preview.cells.len());
            for &(p, b) in &preview.cells {
                assert_eq!(game.world.get(p), b);
            }
            let arches = usize::from(matches!(
                project,
                Project::Haven | Project::Cabin | Project::Observatory
            ));
            assert_eq!(game.world.havens().len(), arches);
            assert!(game.undo_plan(&receipt));
            assert!(!game.undo_plan(&receipt));
            assert_eq!(game.save(), before);
            assert!(game.world.havens().is_empty());
        }
    }
}

#[test]
fn starter_materials_and_one_receipt_per_placement() {
    let mut game = Game::new(7031, false);
    for project in [Project::Haven, Project::Walkway, Project::Stairs] {
        let before = game.save();
        let inventory = game.inventory;
        let plan = game.ahead(project);
        let receipt = game.construct(plan).unwrap();
        for (i, n) in project.cost().into_iter().enumerate() {
            assert_eq!(game.inventory[i], inventory[i] - n);
        }
        assert!(game.undo_plan(&receipt));
        assert_eq!(game.save(), before);
    }
    let receipt = game.construct(game.ahead(Project::Haven)).unwrap();
    game.craft(1);
    let after = game.save();
    assert!(!game.undo_plan(&receipt));
    assert_eq!(game.save(), after);
}

#[test]
fn changing_a_lintel_or_blocking_the_door_invalidates_travel() {
    let mut game = Game::new(7031, false);
    assert!(game.world.havens().is_empty());
    let preview = game.preview(game.ahead(Project::Haven));
    // Same geometry, but placed by hand without a plan receipt.
    for (cell, block) in preview.cells {
        game.world.edit(cell, block);
    }
    let lamp = preview.anchor + Cell(0, 3, 0);
    let key = index(lamp);
    assert_eq!(game.world.havens(), vec![key]);
    let bytes = game.save();
    assert_eq!(bytes[4], 2);
    let mut restored = Game::load(&bytes).unwrap();
    assert_eq!(restored.world.havens(), vec![key]);
    assert!(restored.visit_haven(key));
    let landing = preview.anchor.base() + Vec3(0.5, 1., 0.5);
    assert_eq!(restored.player.feet, landing);
    restored.tick(0.08, Input::default());
    assert!(restored.player.grounded);
    assert!(!blocked(&restored.world, restored.player.feet));
    // Ground contact uses a small margin at exact cell boundaries.
    assert!((restored.player.feet - landing).length_sq() < 0.000001);

    for (offset, material) in [
        (Cell(0, 2, 0), AIR),
        (Cell(0, 4, 0), TILES),
        (Cell(0, 3, 0), LANTERN),
    ] {
        game.world.edit(
            preview.anchor + offset,
            if material == AIR { PLANK } else { AIR },
        );
        assert!(game.world.havens().is_empty());
        assert!(!game.visit_haven(key));
        assert_eq!(game.player.feet, HOME);
        game.world.edit(preview.anchor + offset, material);
        assert_eq!(game.world.havens(), vec![key]);
    }
    assert!(!game.visit_haven(usize::MAX));
}

#[test]
fn returning_a_jetty_lamp_keeps_exactly_one_light_on_reload() {
    let mut game = Game::new(7031, false);
    let lamp = Cell(75, 19, 110);
    assert_eq!(game.world.get(lamp), LANTERN);
    game.world.edit(lamp, AIR);
    game.world.edit(lamp, LANTERN);
    let loaded = Game::load(&game.save()).unwrap();
    assert_eq!(
        loaded.world.lights.iter().filter(|&&p| p == lamp).count(),
        1
    );
}

fn reject(game: &mut Game, plan: Plan, issue: Status) {
    let bytes = game.save();
    let revision = game.revision;
    assert_eq!(game.preview(plan).status, issue);
    assert_eq!(game.construct(plan).err(), Some(issue));
    assert_eq!(game.save(), bytes);
    assert_eq!(game.revision, revision);
}

#[test]
fn stale_preview_and_resource_shortage_are_atomic() {
    let mut game = flat_site();
    let plan = proposal(Project::Haven);
    assert_eq!(game.preview(plan).status, Status::Ready);
    reject(
        &mut game,
        Plan {
            x: i32::MAX,
            ..plan
        },
        Status::Outside,
    );
    reject(&mut game, Plan { x: 0, ..plan }, Status::Outside);
    let post = Cell(62, 33, 74);
    game.world.edit(post, AMBER);
    reject(&mut game, plan, Status::Occupied);
    game.world.edit(post, AIR);
    game.creative = false;
    reject(&mut game, plan, Status::TooFar);
    game.player.move_to(Vec3(63.5, 32., 74.5));
    reject(&mut game, plan, Status::InTheWay);
    game.player.move_to(Vec3(63.5, 32., 77.5));
    game.inventory[LANTERN as usize] = 0;
    reject(&mut game, plan, Status::NotEnough);
    game.inventory[LANTERN as usize] = 1;
    let before = game.save();
    let receipt = game.construct(plan).unwrap();
    assert!(game.undo_plan(&receipt));
    // Preserve the earlier excavation in the edit set.
    assert_eq!(game.save(), before);
}

#[test]
fn restored_towers_open_the_cabin_and_observatory() {
    let mut game = Game::new(7031, false);
    let cabin = Project::Cabin;
    let observatory = Project::Observatory;
    game.inventory.fill(99);
    for signals in [0, 4, 5, 7] {
        game.signals = signals;
        for project in [cabin, observatory] {
            let plan = game.ahead(project);
            if signals.count_ones() < project.towers() {
                reject(&mut game, plan, Status::Locked);
            } else {
                let receipt = game.construct(plan).unwrap();
                assert_eq!(game.world.havens().len(), 1);
                assert!(game.undo_plan(&receipt));
            }
        }
    }
}

#[test]
fn stairs_can_be_walked_in_both_directions() {
    let mut game = flat_site();
    game.construct(proposal(Project::Stairs)).unwrap();
    game.player.move_to(Vec3(63.5, 32., 76.5));
    game.player.look(-game.player.yaw, 0.);
    game.tick(0.05, Input::default());
    for _ in 0..130 {
        game.tick(
            1. / 120.,
            Input {
                forward: 1.,
                ..Input::default()
            },
        );
    }
    assert!(game.player.feet.1 > 35.99, "{:?}", game.player.feet);
    for _ in 0..160 {
        game.tick(
            1. / 120.,
            Input {
                forward: -1.,
                ..Input::default()
            },
        );
    }
    assert!(game.player.feet.1 < 32.01);
}

#[test]
fn a_waterside_plan_and_undo_preserve_lake_connectivity() {
    let mut game = Game::new(7031, true);
    let plan = Plan {
        project: Project::Walkway,
        x: 72,
        z: 86,
        turn: 0,
    };
    let preview = game.preview(plan);
    assert_eq!(preview.anchor.1, SEA);
    let lake = || (68..=76).flat_map(|x| (80..=90).map(move |z| Cell(x, SEA - 1, z)));
    let before: Vec<_> = lake().map(|c| game.world.get(c)).collect();
    assert!(before.contains(&WATER));
    let bytes = game.save();
    let receipt = game.construct(plan).unwrap();
    assert!(game.undo_plan(&receipt));
    assert_eq!(
        lake().map(|c| game.world.get(c)).collect::<Vec<_>>(),
        before
    );
    assert_eq!(bytes, game.save());
}
