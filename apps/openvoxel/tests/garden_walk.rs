use duskvale::{
    game::Game,
    garden::{Care, Flower},
    math::*,
    plans::Project,
    player::{Input, blocked, cast},
    trail::Trail,
};

fn walk(g: &mut Game, center: Cell, dt: f32) {
    let mut path = Trail::to_bed(g, center).unwrap();
    for _ in 0..(40. / dt).ceil() as usize {
        let mut input = Input {
            forward: 1.,
            ..Input::default()
        };
        path.steer(g, dt, &mut input, true);
        g.tick(dt, input);
        if path.at_end() {
            assert!(g.close_to_bed(center));
            assert!(!blocked(&g.world, g.player.feet));
            let eye = g.player.eye();
            assert!(cast(&g.world, eye, path.target - eye, 1.).is_none());
            let d = path.target - eye;
            assert!(d.0.hypot(d.2) > 2.);
            return;
        }
    }
    panic!(
        "{} {center:?} stalled at {:?} heading toward {:?}",
        g.world.seed,
        g.player.feet,
        path.current()
    )
}

#[test]
fn the_lantern_does_not_obscure_the_flower_on_arrival() {
    for seed in [0, 1, 42, 7031, 1999921, u32::MAX] {
        for dt in [1. / 60., 0.11, 0.20] {
            let mut g = Game::new(seed, false);
            for project in [Project::Haven, Project::Garden] {
                g.construct(g.ahead(project)).unwrap();
            }
            let bed = g.world.beds()[0];
            let haven = g.world.havens()[0];
            assert!(g.visit_haven(haven));
            walk(&mut g, bed, dt);
            assert_eq!(g.tend(bed, Some(Flower::Bell)), Care::Done);
            assert!(g.visit_haven(haven));
            assert!(g.wait_until(0));
            walk(&mut g, bed, dt);
            assert_eq!(g.tend(bed, None), Care::Done);
        }
    }
}

#[test]
fn starter_looks_toward_the_bloom_from_the_front() {
    for garden_first in [true, false] {
        let mut g = Game::new(7031, false);
        let mut projects = [Project::Garden, Project::Haven];
        if !garden_first {
            projects.reverse();
        }
        for project in projects {
            g.construct(g.ahead(project)).unwrap();
        }
        let center = g.world.beds()[0];
        let lamp = g.world.havens()[0];
        assert!(g.visit_haven(lamp));
        walk(&mut g, center, 0.14);
        let view = g.player.eye() - center.center();
        assert!(view.2 >= 0.80 * view.2.hypot(view.0));
        assert!(view.1 > 1.2);
    }
}

#[test]
fn several_suggested_beds_keep_their_own_footprints() {
    for seed in [0, 42, 7031, 99122] {
        let mut g = Game::new(seed, true);
        for n in 0..3 {
            let plan = g.ahead(Project::Garden);
            let center = g.preview(plan).anchor;
            g.construct(plan).unwrap();
            for old in g.garden.entries() {
                assert!(
                    (center.0 - old.center.0).abs() >= 3 || (center.2 - old.center.2).abs() >= 3
                );
            }
            assert_eq!(
                g.tend(center, Some(duskvale::garden::FLOWERS[n])),
                Care::Done
            );
            assert_eq!(g.world.bed_turn(center), Some(plan.turn));
        }
        assert!(g.wait_until(0));
        assert!(g.garden.entries().iter().all(|p| p.stage.ready()));
    }
}

#[test]
fn breaking_the_lantern_uproots_its_crop_without_granting_a_harvest() {
    let mut g = Game::new(7031, true);
    let site = g.ahead(Project::Garden);
    let bed = g.preview(site).anchor;
    g.construct(site).unwrap();
    assert_eq!(g.tend(bed, Some(Flower::Lily)), Care::Done);
    let lamp = bed + Cell(1, 1, 0);
    let d = lamp.center() - g.player.eye();
    g.player.look(
        d.0.atan2(-d.2) - g.player.yaw,
        d.1.atan2(d.0.hypot(d.2)) - g.player.pitch,
    );
    assert_eq!(g.focus().unwrap().cell, lamp);
    g.tick(
        0.2,
        Input {
            mine: true,
            ..Input::default()
        },
    );
    assert!(!g.world.bed(bed));
    assert!(!g.garden.record());
    assert!(Trail::to_bed(&g, bed).is_none());
    assert_eq!(g.save()[4], 2);
}
