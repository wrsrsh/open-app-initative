use duskvale::{game::*, guide::*, material::*, player::*, trail::*};

fn complete(seed: u32, dt: f32, reduced: bool) {
    let mut g = Game::new(seed, false);
    g.tick(0.06, Input::default());
    let mut wet = false;
    let mut elapsed = 0.;
    let mut collected = 0;
    let mut made = 0;
    // Input only. No position, inventory, or world changes from the controller.
    for _ in 0..20 {
        let goal = g.objective();
        if goal == Objective::Complete {
            break;
        }
        if goal == Objective::Workshop {
            g.craft(0);
            made += 1;
            continue;
        }
        let mut trail = Trail::plan(&g).unwrap_or_else(|| {
            panic!(
                "No route for {goal:?} from {:?}, seed {seed}, dt {dt}, marker {:?}",
                g.player.feet,
                g.waypoint()
            )
        });
        let resource = match goal {
            Objective::Amber => AMBER,
            Objective::Sand => SAND,
            _ => AIR,
        };
        let mut remaining = 75.;
        while remaining > 0. {
            let mut input = Input {
                forward: 1.,
                ..Input::default()
            };
            trail.steer(&mut g, dt, &mut input, reduced);
            if resource != AIR
                && trail.at_end()
                && (g.player.grounded || g.player.swimming)
                && g.focus().is_some_and(|h| h.block == resource)
            {
                input.mine = true;
            }
            let prior = g.mined;
            g.tick(dt, input);
            assert!(!blocked(&g.world, g.player.feet));
            elapsed += dt;
            remaining -= dt;
            wet |= g.player.swimming;
            if goal == Objective::Tower
                && trail.at_end()
                && g.focus().is_some_and(|h| h.block == NEST)
                && g.nearest_site().is_some_and(|n| g.signals & (1 << n) == 0)
            {
                g.relight();
                break;
            }
            if g.mined != prior {
                assert_eq!(g.resource, resource);
                collected += 1;
                break;
            }
        }
        assert!(
            remaining > 0.,
            "stuck seed {seed} dt {dt} goal {goal:?} {:?} from {:?}, at {:?}, wet {}, hit {:?}",
            trail.target,
            g.player.feet,
            trail.current(),
            g.player.swimming,
            g.focus()
        );
        for _ in 0..4 {
            g.tick(0.06, Input::default());
        }
    }
    assert_eq!(g.signals, 7);
    assert_eq!(collected, 11);
    assert_eq!(made, 3);
    assert_eq!(g.inventory[LENS as usize], 0);
    if seed == 7031 {
        assert!(wet);
    }
    println!("All signals, seed {seed} step {dt:0.3}, {elapsed:0.1}s");
    let mut loaded = Game::load(&g.save()).unwrap();
    for i in 1..=3 {
        loaded.visit(i);
        assert_eq!(loaded.nearest_site(), Some(i - 1));
        assert!(!blocked(&loaded.world, loaded.player.feet));
    }
}

#[test]
fn all_towers_with_ground_and_swimming_inputs_only() {
    complete(7031, 0.135, true);
    complete(7031, 0.2, false);
    complete(7031, 1. / 60., false);
}

#[test]
fn generated_trails_preserve_ordinary_collision_rules() {
    // Some deposits in these valleys form the only step out of a hollow.
    for seed in [0, 1, 14, 42, 68, 86, 229, 502, 16661, u32::MAX] {
        complete(seed, 0.135, true);
    }
}
