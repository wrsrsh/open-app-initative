use duskvale::{game::*, guide::*, material::*, player::*, trail::*};

fn complete(seed: u32, dt: f32, reduced: bool, tap: bool) {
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
        if tap {
            trail.toggle_walk();
        }
        let mut remaining = 75.;
        while remaining > 0. {
            let mut input = Input {
                forward: if tap { 0. } else { 1. },
                ..Input::default()
            };
            let steps = trail.completed();
            trail.steer(&mut g, dt, &mut input, reduced);
            assert!(trail.completed() >= steps && trail.completed() <= trail.steps().len());
            assert_eq!(trail.walk() == Walk::Following, tap && !trail.at_end());
            assert!(!input.mine);
            if trail.at_end() {
                assert_eq!((input.forward, input.right), (0., 0.));
            }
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
    complete(7031, 0.135, true, false);
    complete(7031, 0.2, false, false);
    complete(7031, 1. / 60., false, false);
}

#[test]
fn one_tap_per_trail_on_land_and_in_water() {
    for dt in [1. / 60., 0.135, 0.2] {
        complete(7031, dt, dt == 0.135, true);
    }
}

#[test]
fn a_walk_needs_consent_and_stops_when_progress_stalls() {
    let mut g = Game::new(7031, false);
    g.tick(0.06, Input::default());
    let mut trail = Trail::plan(&g).unwrap();
    let mut input = Input::default();
    trail.steer(&mut g, 0.1, &mut input, false);
    assert_eq!((input.forward, input.right), (0., 0.));
    assert_eq!(trail.walk(), Walk::Manual);
    trail.toggle_walk();
    assert_eq!(trail.walk(), Walk::Following);
    trail.toggle_walk();
    assert_eq!(trail.walk(), Walk::Manual);
    // Simulate an obstructed route by keeping the same feet position.
    trail.toggle_walk();
    for _ in 0..22 {
        input = Input::default();
        trail.steer(&mut g, 0.1, &mut input, true);
    }
    assert_eq!(trail.walk(), Walk::Blocked);
    assert_eq!((input.forward, input.right), (0., 0.));
    for command in [
        Input {
            mine: true,
            ..Input::default()
        },
        Input {
            jump: true,
            ..Input::default()
        },
        Input {
            descend: true,
            ..Input::default()
        },
        Input {
            forward: 0.6,
            ..Input::default()
        },
    ] {
        trail.toggle_walk();
        assert_eq!(trail.walk(), Walk::Following);
        let mut input = command;
        trail.steer(&mut g, 0.1, &mut input, true);
        assert_eq!(trail.walk(), Walk::Manual);
        let mut idle = Input::default();
        trail.steer(&mut g, 0.1, &mut idle, true);
        assert_eq!((idle.forward, idle.right), (0., 0.));
    }
}

#[test]
fn generated_trails_preserve_ordinary_collision_rules() {
    // Some deposits in these valleys form the only step out of a hollow.
    for seed in [0, 1, 14, 42, 68, 86, 229, 502, 16661, u32::MAX] {
        complete(seed, 0.135, true, false);
    }
}
