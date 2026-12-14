use duskvale::{
    game::Game,
    garden::{Care, Flower, MAX_PLANTS, Stage},
    material::*,
    math::*,
    plans::{Plan, Project, Status},
    terrain::*,
    wildlife::Note,
};

fn start(seed: u32, arch_first: bool) -> (Game, Cell) {
    let mut g = Game::new(seed, false);
    let order = if arch_first {
        [Project::Haven, Project::Garden]
    } else {
        [Project::Garden, Project::Haven]
    };
    for project in order {
        let plan = g.ahead(project);
        let site = g.preview(plan);
        assert_eq!(site.status, Status::Ready, "{seed} {plan:?}");
        g.construct(plan).unwrap();
    }
    let beds = g.world.beds();
    assert_eq!(beds.len(), 1);
    let center = beds[0];
    assert!(g.world.open_sky(center), "{seed} {center:?} {arch_first}");
    assert!(g.close_to_bed(center));
    let lamp = g.world.havens()[0];
    assert!(g.visit_haven(lamp));
    assert!(g.close_to_bed(center), "{seed} {center:?} {arch_first}");
    (g, center)
}

#[test]
fn starter_materials_are_enough_in_both_orders() {
    for seed in [0, 1, 7031, 27, u32::MAX] {
        for first in [false, true] {
            let (g, _) = start(seed, first);
            assert_eq!(g.built, 23);
            assert_eq!(g.inventory[LANTERN as usize], 0);
            assert_eq!(g.inventory[AMBER as usize], 1);
        }
    }
}

#[test]
#[ignore = "play 1024 opening build pairs"]
fn starter_sweep() {
    for n in 0..512u32 {
        let seed = n.wrapping_mul(0x9e3779b1);
        for first in [false, true] {
            start(seed, first);
        }
    }
    println!("512 worlds, arch first and garden first, both within reach");
}

#[test]
fn catch_rain_then_snow_and_harvest_every_kind() {
    let (mut g, p) = start(7031, false);
    for (i, kind, stage, material, n) in [
        (0, Flower::Poppy, Stage::RainBud, AMBER, 2),
        (1, Flower::Bell, Stage::SnowBud, GLASS, 4),
        (2, Flower::Lily, Stage::RainBud, FIR, 3),
        (3, Flower::Poppy, Stage::RainBud, AMBER, 3),
    ] {
        let count = g.inventory[material as usize];
        assert_eq!(g.tend(p, Some(kind)), Care::Done);
        assert_eq!(g.tend(p, None), Care::Immature);
        assert_eq!(g.tend(p, Some(kind)), Care::Taken);
        assert!(g.wait_until(4));
        assert_eq!(g.garden.at(p).unwrap().stage, stage);
        let save = g.save();
        assert_eq!(save[4], 5);
        g = Game::load(&save).unwrap();
        assert_eq!(g.save(), save);
        assert_eq!(g.garden.at(p).unwrap().stage, stage);
        assert!(g.wait_until(0));
        assert!(g.garden.at(p).unwrap().stage.ready());
        assert_eq!(g.tend(p, None), Care::Done);
        assert_eq!(g.tend(p, None), Care::Missing);
        assert_eq!(g.inventory[material as usize], count + n);
        assert_eq!(g.garden.bees(), i >= 2);
        assert_eq!(g.garden.entries().len(), 0);
        let next = Game::load(&g.save()).unwrap();
        assert_eq!(next.garden, g.garden);
        g = next;
    }
}

#[test]
fn a_roof_keeps_out_the_shower_but_preserves_the_seed() {
    let (mut g, p) = start(7031, true);
    let roof = p + Cell(0, 4, 0);
    g.world.edit(roof, GLASS);
    assert_eq!(g.tend(p, Some(Flower::Poppy)), Care::Done);
    assert!(g.wait_until(0));
    assert_eq!(g.garden.at(p).unwrap().stage, Stage::Sprout);
    g.world.edit(roof, AIR);
    assert!(g.wait_until(0));
    assert_eq!(g.garden.at(p).unwrap().stage, Stage::SnowBloom);
    let previous = g.inventory;
    g.world.edit(p + Cell(0, 2, 0), SHALE);
    assert_eq!(g.tend(p, None), Care::Blocked);
    assert_eq!(g.inventory, previous);
    g.world.edit(p + Cell(0, 2, 0), AIR);
    let saved = g.player.feet;
    g.player.feet = Vec3(4., 35., 55.);
    assert_eq!(g.tend(p, None), Care::TooFar);
    g.player.feet = saved;
    g.inventory[AMBER as usize] = MAX_COUNT;
    let full = g.save();
    assert_eq!(g.tend(p, None), Care::NoRoom);
    assert_eq!(full, g.save());
    g.inventory[AMBER as usize] -= 1;
    assert_eq!(g.tend(p, None), Care::Done);
    assert_eq!(g.inventory[AMBER as usize], MAX_COUNT);
}

#[test]
fn every_clock_crosses_the_same_front_and_dawn() {
    let (mut g, p) = start(7031, true);
    assert_eq!(g.tend(p, Some(Flower::Bell)), Care::Done);
    let mut full = Game::load(&g.save()).unwrap();
    assert!(full.wait_until(0));
    let mut rested = Game::load(&g.save()).unwrap();
    for _ in 0..3 {
        rested.rest();
    }
    let mut frames = 0;
    while (g.day, g.hour) < (2, 6.5) {
        g.advance_time(0.16 / 32.);
        frames += 1;
    }
    assert!(frames > 2000);
    assert_eq!(full.garden, g.garden);
    assert_eq!(rested.garden, g.garden);
    assert_eq!(g.garden.at(p).unwrap().stage, Stage::RainBloom);
}

fn raised(g: &mut Game, n: usize) -> Cell {
    let x = 51 + (n % 5) as i32 * 5;
    let z = 70 + (n / 5) as i32 * 5;
    let plan = Plan {
        project: Project::Garden,
        x,
        z,
        turn: (n % 4) as u8,
    };
    g.world.edit(Cell(x, 39, z), BASALT);
    let p = g.preview(plan).anchor;
    let receipt = g.construct(plan).unwrap();
    assert_eq!(g.tend(p, Some(Flower::Lily)), Care::Done);
    assert!(!g.undo_plan(&receipt));
    p
}

#[test]
fn high_beds_catch_snow_and_free_build_keeps_its_items() {
    let mut g = Game::new(7031, true);
    let before = g.inventory;
    let p = raised(&mut g, 0);
    assert!(g.wait_until(4));
    assert_eq!(g.garden.at(p).unwrap().stage, Stage::SnowBud);
    let q = raised(&mut g, 1);
    assert_eq!(g.garden.at(q).unwrap().stage, Stage::SnowBud);
    for i in 2..MAX_PLANTS {
        raised(&mut g, i);
    }
    let site = g.ahead(Project::Garden);
    let center = g.preview(site).anchor;
    g.construct(site).unwrap();
    assert_eq!(g.tend(center, Some(Flower::Bell)), Care::Full);
    assert_eq!(Game::load(&g.save()).unwrap().garden, g.garden);
    assert!(g.wait_until(0));
    assert_eq!(g.tend(p, None), Care::Done);
    assert_eq!(g.tend(center, Some(Flower::Bell)), Care::Done);
    assert_eq!(g.inventory, before);
}

#[test]
fn v2_v3_and_v4_keep_their_bytes_until_planting() {
    let (mut g, p) = start(7031, true);
    for version in [2, 3, 4] {
        if version == 3 {
            assert!(g.pins.add(HOME.cell(), "Meadow 🍃"));
        }
        if version == 4 {
            g.notes[2] = Some(Note {
                day: 1,
                minute: 950,
                sky: 0,
            });
        }
        let old = g.save();
        assert_eq!(old[4], version);
        let mut loaded = Game::load(&old).unwrap();
        assert_eq!(loaded.save(), old);
        assert_eq!(loaded.tend(p, Some(Flower::Poppy)), Care::Done);
        let newer = loaded.save();
        assert_eq!(newer[4], 5);
        let restored = Game::load(&newer).unwrap();
        assert_eq!(restored.save(), newer);
        assert_eq!(restored.notes, g.notes);
        assert_eq!(restored.pins, g.pins);
        assert_eq!(restored.inventory, g.inventory);
        assert_eq!(restored.world.edits, g.world.edits);
    }
}

fn reject(mut data: Vec<u8>) {
    data.truncate(data.len() - 4);
    let sum = data.iter().fold(0x811c9dc5u32, |h, &b| {
        (h ^ b as u32).wrapping_mul(0x01000193)
    });
    data.extend(sum.to_le_bytes());
    assert!(Game::load(&data).is_none());
}

#[test]
fn a_valid_checksum_cannot_hide_damaged_or_orphaned_plants() {
    let mut g = Game::new(7031, true);
    raised(&mut g, 0);
    raised(&mut g, 1);
    let save = g.save();
    // Fixed header, sightings mask, harvest flags, count, two five-byte records.
    assert_eq!(&save[100..103], &[0, 0, 2]);
    for (i, value) in [
        (101, 8),
        (102, 13),
        (103, 255),
        (104, 56),
        (105, 160),
        (106, 3),
        (107, 5),
        (103, 20),
    ] {
        let mut bad = save.clone();
        bad[i] = value;
        reject(bad);
    }
    let mut duplicate = save.clone();
    duplicate.copy_within(103..108, 108);
    reject(duplicate);
    let mut short = save;
    short.truncate(115);
    reject(short);
}
