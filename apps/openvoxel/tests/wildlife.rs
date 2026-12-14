//! Every recorded animal is reached using the ordinary movement inputs.
//! A center point behind terrain cannot become an observation.
use duskvale::{game::*, material::*, math::*, player::*, trail::Trail, wildlife::*};

fn face(g: &Game, animal: Habitat) -> Frame {
    let d = animal.center(g.hour) - g.player.eye();
    Frame {
        yaw: d.0.atan2(-d.2),
        pitch: d.1.atan2(d.0.hypot(d.2)),
        degrees: 40.,
        aspect: 0.8,
    }
}

fn approach(g: &mut Game, animal: Habitat, dt: f32) -> usize {
    let seed = g.world.seed;
    let mut path = Trail::photograph(g, animal).unwrap_or_else(|| {
        panic!(
            "no trail to {animal:?}, seed {seed}, from {:?}",
            g.player.feet
        )
    });
    let count = path.steps().len();
    for _ in 0..(70. / dt).ceil() as usize {
        let mut input = Input {
            forward: 1.,
            ..Input::default()
        };
        path.steer(g, dt, &mut input, true);
        g.tick(dt, input);
        if path.at_end() {
            assert!(!blocked(&g.world, g.player.feet));
            return count;
        }
    }
    panic!(
        "seed {seed} dt {dt} stalled on {animal:?} from {:?} to {:?}",
        g.player.feet,
        path.current()
    );
}

fn excursion(seed: u32, dt: f32) -> usize {
    let mut g = Game::new(seed, false);
    let spots = habitats(&g.world);
    let mut length = 0;
    assert_eq!(g.observed(), 0);
    for (i, animal) in spots.into_iter().enumerate() {
        let animal = animal.unwrap_or_else(|| panic!("missing species {i}, seed {seed}"));
        assert!(!g.revisit(animal));
        length += approach(&mut g, animal, dt);
        let frame = face(&g, animal);
        let original = g.save();
        assert_eq!(
            g.sighting(spots, frame, false),
            Some(animal.species),
            "{seed} {animal:?} {:?}",
            g.player.eye()
        );
        assert_eq!(g.save(), original);
        assert_eq!(g.sighting(spots, frame, true), Some(animal.species));
        assert_eq!(g.observed(), (1 << (i + 1)) - 1);
    }
    assert_eq!(g.observed(), 15);
    let save = g.save();
    assert_eq!(save[4], 4);
    let mut restored = Game::load(&save).unwrap();
    assert_eq!(restored.save(), save);
    restored.day += 1;
    for animal in habitats(&restored.world).into_iter().flatten() {
        assert!(
            restored.revisit(animal),
            "{seed} cannot return to {animal:?}"
        );
        assert!(!blocked(&restored.world, restored.player.feet));
        let frame = face(&restored, animal);
        assert_eq!(restored.sighting(spots, frame, true), Some(animal.species));
        assert_eq!(restored.notes, g.notes);
    }
    length
}

#[test]
#[ignore = "extended world generation sweep"]
fn broad_wildlife_survey() {
    let mut trouble = [0; SPECIES];
    for seed in (0..512u32).map(|i| i.wrapping_mul(131_071)) {
        let g = Game::new(seed, false);
        for (i, spot) in habitats(&g.world).into_iter().enumerate() {
            if spot.is_none_or(|a| Trail::photograph(&g, a).is_none()) {
                if trouble[i] < 4 {
                    println!("No lookout for species {i} {spot:?} on {seed}");
                }
                trouble[i] += 1;
            }
        }
    }
    assert_eq!(trouble, [0; SPECIES]);
}

#[test]
fn four_observations_and_return_visits_survive_a_restart() {
    for seed in [0, 1, 42, 618, 7031, 10331, 123456789, u32::MAX] {
        for dt in [1. / 60., 0.13, 0.2] {
            let n = excursion(seed, dt);
            assert!(n > 20);
        }
    }
}

#[test]
fn turned_away_distant_and_occluded_photos_are_rejected() {
    let mut g = Game::new(7031, false);
    let spots = habitats(&g.world);
    let owl = spots[3].unwrap();
    let far = face(&g, owl);
    assert_eq!(g.sighting(spots, far, true), None);
    let moth = spots[0].unwrap();
    approach(&mut g, moth, 0.1);
    let frame = face(&g, moth);
    for bad in [
        Frame {
            yaw: frame.yaw + 3.,
            ..frame
        },
        Frame {
            pitch: f32::NAN,
            ..frame
        },
        Frame {
            aspect: 0.,
            ..frame
        },
        Frame {
            degrees: 175.,
            ..frame
        },
    ] {
        assert_eq!(g.sighting(spots, bad, true), None);
    }
    assert_eq!(g.sighting(spots, frame, false), Some(Species::Moth));
    let blocker = (g.player.eye() + (moth.center(g.hour) - g.player.eye()) * 0.5).cell();
    g.world.edit(blocker, SHALE);
    assert_eq!(g.sighting(spots, frame, true), None);
    assert_eq!(g.observed(), 0);
    assert_eq!(g.save()[4], 2);
}

#[test]
fn building_over_a_habitat_moves_its_resident() {
    let mut g = Game::new(7031, true);
    let spots = habitats(&g.world);
    for animal in spots.into_iter().flatten() {
        g.world
            .edit((animal.base + Vec3(0., 0.6, 0.)).cell(), PLANK);
        assert_ne!(habitats(&g.world)[animal.species as usize], Some(animal));
    }
    for cell in g.world.lights.clone() {
        g.world.edit(cell, AIR);
    }
    assert!(habitats(&g.world)[0].is_none());
    g.world.edit(Cell(72, 37, 112), LANTERN);
    assert_eq!(habitats(&g.world)[0].unwrap().base, Vec3(72.5, 38., 112.5));
}

fn checksum(bytes: &mut [u8]) {
    let n = bytes.len() - 4;
    let hash = bytes[..n].iter().fold(0x811c9dc5u32, |h, b| {
        (h ^ *b as u32).wrapping_mul(0x01000193)
    });
    bytes[n..].copy_from_slice(&hash.to_le_bytes());
}

#[test]
fn mixed_notes_and_pins_keep_old_formats_and_reject_invalid_records() {
    let mut g = Game::new(7031, true);
    let first = g.save();
    assert_eq!(first[4], 2);
    let start = first.len() - 4;
    assert!(g.pins.add(Trail::here(&g).unwrap(), "Moth light"));
    let second = g.save();
    assert_eq!(second[4], 3);
    let spots = habitats(&g.world);
    let moth = spots[0].unwrap();
    approach(&mut g, moth, 0.12);
    assert!(g.wait_until(4));
    assert!(g.wait_until(4));
    let frame = face(&g, moth);
    assert!(g.sighting(spots, frame, true).is_some());
    let note = g.notes[0].unwrap();
    assert_eq!((note.day, note.sky), (2, 2));
    let third = g.save();
    assert_eq!(third[4], 4);
    for bytes in [first, second, third.clone()] {
        assert_eq!(Game::load(&bytes).unwrap().save(), bytes);
    }
    for (offset, bad) in [(0, 0), (0, 0x91), (1, 3), (6, 6), (7, 3)] {
        let mut bytes = third.clone();
        bytes[start + offset] = bad;
        checksum(&mut bytes);
        assert!(Game::load(&bytes).is_none(), "invalid byte {offset}");
    }
}
