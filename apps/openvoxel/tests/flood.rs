use duskvale::{material::*, math::Cell, terrain::*};
use std::{collections::VecDeque, time::Instant};

/// Reference search over individual cells. This stays independent of the
/// column masks in the release engine and also checks the mesh dirty flags.
fn check(world: &mut World) {
    let mut queue = VecDeque::new();
    let mut expected: Vec<_> = (0..VOLUME)
        .map(|i| match world.get(coords(i)) {
            WATER => AIR,
            other => other,
        })
        .collect();
    for z in 0..WIDTH {
        for x in 0..WIDTH {
            let p = Cell(x, SEA - 1, z);
            if expected[index(p)] == AIR && world.get(Cell(x, SEA, z)) == AIR {
                expected[index(p)] = WATER;
                queue.push_back(p);
            }
        }
    }
    while let Some(p) = queue.pop_front() {
        for d in NEIGHBORS {
            let q = p + d;
            if q.1 < SEA && inside(q) && expected[index(q)] == AIR {
                expected[index(q)] = WATER;
                queue.push_back(q);
            }
        }
    }
    let mut dirty = [false; CHUNKS];
    for (i, &block) in expected.iter().enumerate() {
        let p = coords(i);
        if block != world.get(p) {
            for x in -1..=1 {
                for z in -1..=1 {
                    let q = p + Cell(x, 0, z);
                    if inside(q) {
                        dirty[chunk(q)] = true;
                    }
                }
            }
        }
    }
    world.dirty.fill(false);
    world.flood();
    assert_eq!(world.dirty, dirty);
    for (i, block) in expected.into_iter().enumerate() {
        assert_eq!(world.get(coords(i)), block, "{:?}", coords(i));
    }
}

#[test]
fn water_climbs_a_bend_across_chunk_boundaries_and_drains_after_a_seal() {
    let mut w = World::new(7031);
    // A covered passage crosses x=16 and x=32. At x=38 it doubles
    // back higher up in the same column, with stone between the two runs.
    for x in 0..=39 {
        for z in 14..=16 {
            for y in 1..=SEA {
                w.edit(Cell(x, y, z), SHALE);
            }
        }
    }
    for x in 0..=38 {
        w.edit(Cell(x, 2, 15), AIR);
        w.edit(Cell(x, 7, 15), AIR);
    }
    for y in 2..=7 {
        w.edit(Cell(38, y, 15), AIR);
    }
    for y in 7..=SEA {
        w.edit(Cell(0, y, 15), AIR);
    }
    check(&mut w);
    assert_eq!(w.get(Cell(0, 2, 15)), WATER);
    w.edit(Cell(38, 4, 15), GLASS);
    check(&mut w);
    assert_eq!(w.get(Cell(0, 2, 15)), AIR);
    assert_eq!(w.get(Cell(38, 5, 15)), WATER);
    w.edit(Cell(0, SEA, 15), PLANK);
    check(&mut w);
    assert_eq!(w.get(Cell(38, 5, 15)), AIR);
    check(&mut w);
    assert!(!w.dirty.contains(&true));
}

#[test]
fn random_shore_edits_match_the_per_cell_reference() {
    for seed in [0, 42, 7031, u32::MAX] {
        let mut w = World::new(seed);
        let mut rnd = seed;
        let mut rand = |n: u32| {
            rnd = rnd.wrapping_mul(1664525).wrapping_add(1013904223);
            ((rnd >> 8) % n) as i32
        };
        for _ in 0..900 {
            let p = Cell(rand(62) + 42, rand(SEA as u32) + 1, rand(62) + 42);
            w.edit(p, if rand(2) == 0 { AIR } else { GLASS });
        }
        check(&mut w);
    }
}

/// Optional native microbenchmark, separate from the whole-page timings.
#[test]
#[ignore = "run in release mode with --ignored --nocapture"]
fn timed_underwater_rebuilds() {
    let mut w = World::new(7031);
    let water: Vec<_> = (0..VOLUME)
        .map(coords)
        .filter(|&p| p.1 < SEA - 1 && w.get(p) == WATER)
        .collect();
    assert!(!water.is_empty());
    let mut samples = vec![];
    for i in 0..252 {
        let p = water[(i / 2 * 173) % water.len()];
        w.edit(p, if i % 2 == 0 { LANTERN } else { AIR });
        let start = Instant::now();
        w.flood();
        let micros = start.elapsed().as_secs_f64() * 1_000_000.;
        assert_eq!(w.get(p), if i % 2 == 0 { LANTERN } else { WATER });
        if i >= 12 {
            samples.push(micros);
        }
    }
    samples.sort_by(f64::total_cmp);
    println!(
        "seed=7031 warmup=12 samples=240 underwater_cells={} median_us={:.2} p95_us={:.2}",
        water.len(),
        (samples[119] + samples[120]) / 2.,
        samples[227]
    );
}
