use duskvale::{game::*, material::*, math::*, player::*, terrain::*};

#[test]
fn jetty_and_arch_survive_generation_and_save() {
    for seed in [0, 11, 42, 7031, 25016, u32::MAX] {
        let game = Game::new(seed, false);
        let loaded = Game::load(&game.save()).unwrap();
        for g in [&game, &loaded] {
            assert!(!blocked(&g.world, g.player.feet));
            assert_eq!(g.player.feet, HOME);
            assert_eq!(g.world.get(Cell(52, 23, 90)), GRASS);
            assert_eq!(g.world.get(Cell(58, 20, 90)), SHALE);
            assert_eq!(g.world.get(Cell(52, 17, 90)), AIR);
            for z in 92..=108 {
                let y = 13 + (z - 101).max(0) / 2;
                assert_eq!(g.world.get(Cell(72, y, z)), PLANK);
                assert!(!blocked(
                    &g.world,
                    Vec3(72.5, y as f32 + 1., z as f32 + 0.5)
                ));
            }
        }
    }
}

fn track() -> Game {
    let mut g = Game::new(17, false);
    g.player.move_to(Vec3(40.5, 50., 16.5));
    g.player.yaw = 0.;
    for z in 12..=18 {
        g.world.edit(Cell(40, 49, z), PLANK);
    }
    g.tick(1. / 60., Input::default());
    assert!(g.player.grounded);
    g
}

#[test]
fn low_ceiling_allows_walking_but_blocks_jumping_and_stepping() {
    let mut g = track();
    for z in 12..=18 {
        g.world.edit(Cell(40, 52, z), BASALT);
    }
    g.world.edit(Cell(40, 50, 13), BASALT);
    for i in 0..30 {
        g.tick(
            0.05,
            Input {
                forward: 1.,
                jump: i == 1,
                ..Input::default()
            },
        );
        assert!(!blocked(&g.world, g.player.feet));
        assert!(g.player.feet.1 <= 50.181);
    }
    assert!((g.player.feet.2 - 14.3).abs() < 0.001);
}

#[test]
fn a_jump_just_past_the_edge_is_buffered_once() {
    let mut g = track();
    let walk = Input {
        forward: 1.,
        ..Input::default()
    };
    for _ in 0..180 {
        g.tick(1. / 60., walk);
        if !g.player.grounded {
            break;
        }
    }
    assert!(!g.player.grounded && g.player.feet.2 < 11.71);
    g.tick(0.03, Input { jump: true, ..walk });
    assert!(g.player.speed.1 > 6.);
    for _ in 0..10 {
        g.tick(0.06, Input { jump: true, ..walk });
    }
    assert!(g.player.speed.1 < 0.);
}

#[test]
fn long_frames_respect_the_time_cap_and_do_not_tunnel() {
    let mut a = track();
    let mut b = track();
    for g in [&mut a, &mut b] {
        for y in 50..=54 {
            g.world.edit(Cell(40, y, 14), BASALT);
        }
    }
    let sprint = Input {
        forward: 1.,
        sprint: true,
        ..Input::default()
    };
    for _ in 0..4 {
        a.tick(3.5, sprint);
        b.tick(0.2, sprint);
        assert_eq!(a.player.feet, b.player.feet);
        assert_eq!(a.hour, b.hour);
        assert!(!blocked(&a.world, a.player.feet));
    }
    assert!((a.player.feet.2 - 15.3).abs() < 0.001);
}

#[test]
fn walk_down_the_jetty_dive_surface_and_step_onto_the_island() {
    let mut g = Game::new(7031, false);
    g.player.look(-g.player.yaw, 0.);
    let swim = Input {
        forward: 1.,
        sprint: true,
        ..Input::default()
    };
    for _ in 0..70 {
        g.tick(0.1, swim);
        if g.player.swimming {
            break;
        }
    }
    assert!(g.player.swimming);
    let mut submerged = false;
    for _ in 0..12 {
        g.tick(
            0.1,
            Input {
                descend: true,
                ..swim
            },
        );
        submerged |= g.world.get(g.player.eye().cell()) == WATER;
    }
    assert!(submerged);
    let mut rose = false;
    for _ in 0..60 {
        g.tick(0.1, Input { jump: true, ..swim });
        rose |= g.player.eye().1 > SEA as f32 + 1.;
        if g.player.grounded && !g.player.swimming && g.player.feet.1 >= SEA as f32 {
            break;
        }
    }
    assert!(
        rose && !g.player.swimming && g.player.grounded,
        "{:?}",
        g.player.feet
    );
    assert!(!blocked(&g.world, g.player.feet));
}
