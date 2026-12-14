use duskvale::{
    game::{Event, Game},
    material::*,
    math::*,
    plans::Project,
    terrain::*,
    weather::{Shelter, Weather},
};

#[test]
fn the_first_sunset_brings_a_front_and_clear_stars_later() {
    let mut starts = std::collections::BTreeSet::new();
    for seed in [0, 1, 44, 7031, 1984, 51015, u32::MAX] {
        let mut game = Game::new(seed, false);
        assert_eq!(game.weather().clouds, 0.);
        assert_eq!(Weather::at(seed, 1, 22.0).clouds, 0.);
        let front = game.forecast()[4];
        assert!((19.1..20.).contains(&front.hour));
        assert_eq!(front.sky.precipitation, 1.);
        starts.insert(front.hour.to_bits());
        for day in 1..=3 {
            game.day = day;
            let mut wet = false;
            for minute in 0..1440 {
                let sky = Weather::at(seed, day, minute as f32 / 60.);
                assert!((0.0..=1.0).contains(&sky.precipitation));
                assert!((sky.precipitation..=1.0).contains(&sky.clouds));
                wet |= sky.precipitation == 1.;
            }
            assert!(wet);
        }
    }
    assert!(starts.len() > 3);
}

#[test]
fn a_real_arch_unlocks_a_watch_and_reloading_keeps_the_forecast() {
    let mut game = Game::new(7031, false);
    assert_eq!(game.shelter(), Shelter::Outdoors);
    let save = game.save();
    assert!(!game.wait_until(4));
    assert_eq!(game.save(), save);
    game.construct(game.ahead(Project::Haven)).unwrap();
    assert!(game.visit_haven(game.world.havens()[0]));
    assert_eq!(game.shelter(), Shelter::Lantern);
    let watches = game.forecast();
    assert!(game.wait_until(4));
    assert_eq!(game.weather(), watches[4].sky);
    assert!(game.weather().snowline > game.player.eye().1);
    assert_eq!(game.event, Event::Wake);
    let mut game = Game::load(&game.save()).unwrap();
    assert_eq!(game.shelter(), Shelter::Lantern);
    let tomorrow = game.forecast()[4];
    assert!(game.wait_until(4));
    assert_eq!(game.day, 2);
    assert_eq!(game.hour, tomorrow.hour);
    assert_eq!(game.weather().precipitation, 1.);
    assert!(game.weather().snowline < SEA as f32);
    assert!(game.wait_until(3));
    assert_eq!(game.hour, 22.);
    assert!(game.wait_until(0));
    assert_eq!((game.day, game.hour), (3, 6.5));
    let save = game.save();
    assert!(!game.wait_until(5));
    assert_eq!(game.save(), save);
}

#[test]
fn a_hand_built_skylight_needs_a_visible_lamp_and_a_span() {
    let mut game = Game::new(777, false);
    let roof = Cell(72, 22, 112);
    for dx in -1..=1 {
        game.world.edit(roof + Cell(dx, 0, 0), GLASS);
    }
    // Remove the existing camp lantern to control visibility.
    game.world.edit(Cell(75, 19, 110), AIR);
    assert_eq!(game.shelter(), Shelter::Covered);
    let lamp = Cell(72, 20, 109);
    game.world.edit(lamp, LANTERN);
    assert_eq!(game.shelter(), Shelter::Lantern);
    for h in 18..22 {
        game.world.edit(Cell(72, h, 111), PLANK);
    }
    assert_eq!(game.shelter(), Shelter::Covered);
    for h in 18..22 {
        game.world.edit(Cell(72, h, 111), AIR);
    }
    game.world.edit(roof + Cell(1, 0, 0), NEEDLES);
    assert_eq!(game.shelter(), Shelter::Covered);
    game.world.edit(roof, AIR);
    assert_eq!(game.shelter(), Shelter::Outdoors);
}

#[test]
fn shelter_follows_each_rotated_house_and_its_skyglass() {
    let mut game = Game::new(7031, true);
    assert!(game.wait_until(0));
    for x in 66..=78 {
        for z in 71..=83 {
            assert!(game.world.top(x, z) < 36);
            game.world.edit(Cell(x, 36, z), SHALE);
        }
    }
    for project in [Project::Cabin, Project::Observatory] {
        for turn in 0..4 {
            let mut plan = game.ahead(project);
            plan.turn = turn;
            plan.x = 72;
            plan.z = 77;
            let preview = game.preview(plan);
            let receipt = game.construct(plan).unwrap();
            let lamp = game.world.havens()[0];
            assert!(game.visit_haven(lamp));
            assert_eq!(game.shelter(), Shelter::Lantern);
            let direction =
                [Cell(0, 0, -1), Cell(1, 0, 0), Cell(0, 0, 1), Cell(-1, 0, 0)][turn as usize];
            game.player
                .move_to((preview.anchor + direction).base() + Vec3(0.5, 1., 0.5));
            assert_eq!(game.shelter(), Shelter::Lantern);
            game.visit(0);
            assert!(game.undo_plan(&receipt));
        }
    }
}
