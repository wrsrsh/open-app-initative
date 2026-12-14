use duskvale::{game::*, guide::*, material::*, math::*, player::*};

fn face(game: &mut Game, target: Vec3) {
    let Vec3(x, y, z) = target - game.player.eye();
    let yaw = x.atan2(-z);
    let pitch = y.atan2(x.hypot(z));
    game.player
        .look(yaw - game.player.yaw, pitch - game.player.pitch);
}

#[test]
fn the_first_marker_can_be_gathered_at_camp() {
    for seed in [0, 1, 42, 7031, u32::MAX, 16661] {
        let mut g = Game::new(seed, false);
        assert_eq!(g.objective(), Objective::Amber);
        let point = g.waypoint().unwrap();
        face(&mut g, point);
        assert_eq!(
            g.focus().map(|h| h.block),
            Some(AMBER),
            "seed {seed}, point {point:?}"
        );
        for _ in 0..3 {
            g.tick(
                0.19,
                Input {
                    mine: true,
                    ..Input::default()
                },
            );
        }
        assert_eq!(g.inventory[AMBER as usize], 2);
        assert_eq!(g.objective(), Objective::Sand);
    }
}

#[test]
fn guidance_can_reach_the_workshop_without_teleporting() {
    let mut g = Game::new(7031, false);
    for _ in 0..120 {
        let resource = match g.objective() {
            Objective::Amber => AMBER,
            Objective::Sand => SAND,
            Objective::Workshop => break,
            other => panic!("Unexpected objective {other:?}"),
        };
        let point = g.waypoint().expect("Resource should remain available");
        face(&mut g, point);
        let ready = g.focus().is_some_and(|hit| hit.block == resource);
        g.tick(
            0.1,
            Input {
                mine: ready,
                forward: if ready { 0. } else { 1. },
                ..Input::default()
            },
        );
    }
    assert_eq!(g.objective(), Objective::Workshop, "{:?}", g.player.feet);
    assert_eq!(g.mined, 3);
    assert!(g.waypoint().is_none());
    g.craft(0);
    assert_eq!(g.objective(), Objective::Tower);
    let marker = g.waypoint().expect("An unlit tower remains");
    let first = g
        .world
        .sites
        .iter()
        .position(|c| c.center() == marker)
        .unwrap();
    g.player.move_to(marker + Vec3(0., -1., 2.));
    g.relight();
    assert_eq!(g.signals, 1 << first);
    assert_eq!(g.objective(), Objective::Amber);
    g.inventory[LENS as usize] = 1;
    assert_ne!(g.waypoint(), Some(marker));
}

#[test]
fn objectives_are_optional_and_do_not_reveal_buried_ore() {
    let mut g = Game::new(732, true);
    assert_eq!(g.objective(), Objective::FreeBuild);
    assert!(g.waypoint().is_none());
    g.creative = false;
    for _ in 0..8 {
        let Some(mark) = g.waypoint() else {
            break;
        };
        g.world.edit(mark.cell() + Cell(0, 1, 0), PLANK);
        assert_ne!(g.waypoint(), Some(mark));
    }
    g.signals = 7;
    assert_eq!(g.objective(), Objective::Complete);
    assert!(g.waypoint().is_none());
}
