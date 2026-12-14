//! Portable drawings, bounded brush history and snapshots of hand-built blocks.
use duskvale::{
    bench::{Desk, Drawing, MAX_BYTES, Problem, SIDE, SIZE, SLICE, Stroke},
    game::Game,
    material::*,
    math::Cell,
    plans::{MAX_PIECES, PROJECTS, Project, Status},
    terrain::World,
};

fn mask(cells: &[usize]) -> u64 {
    cells.iter().fold(0, |m, &i| m | (1 << i))
}

#[test]
fn templates_keep_every_material_and_have_a_ground_pivot() {
    for project in PROJECTS {
        let model = Drawing::template(project);
        assert_eq!(model.bill(), project.cost());
        assert_eq!(model.count(), project.parts().len());
        let parts = model.pieces().unwrap();
        assert!(parts.iter().any(|&(p, _)| p == Cell(0, 0, 0)));
        assert_eq!(parts.len(), model.count());
        assert_eq!(Drawing::decode(&model.encode()), Ok(model));
    }
}

#[test]
fn unfinished_drafts_survive_without_an_invisible_purchase() {
    let mut desk = Desk::default();
    assert_eq!(desk.drawing().pieces(), Err(Problem::Empty));
    desk.paint(2, GLASS, Stroke::Brush(mask(&[23, 24, 25])))
        .unwrap();
    assert_eq!(desk.drawing().pieces(), Err(Problem::NoFooting));
    let copy = Drawing::decode(&desk.drawing().encode()).unwrap();
    assert_eq!(copy, *desk.drawing());
    desk.paint(0, FIR, Stroke::Brush(mask(&[16, 41]))).unwrap();
    assert_eq!(desk.drawing().pivot(), Some(16));
    assert_eq!(desk.drawing().bill()[GLASS as usize], 3);
}

#[test]
fn brush_fill_and_repeat_each_cost_one_undo() {
    let mut d = Desk::default();
    let wall = mask(&[3, 10, 17, 24, 31, 38, 45]);
    d.paint(0, PLANK, Stroke::Brush(wall)).unwrap();
    d.paint(0, SHALE, Stroke::Bucket(0)).unwrap();
    assert_eq!(d.drawing().bill()[SHALE as usize], 21);
    assert_eq!(d.drawing().grid()[4], AIR);
    let floor = d.drawing().clone();
    d.paint(1, AIR, Stroke::Repeat).unwrap();
    assert_eq!(d.drawing().count(), 56);
    assert_eq!(d.undo_count(), 3);
    d.step(false).unwrap();
    assert_eq!(d.drawing(), &floor);
    d.paint(0, SHALE, Stroke::Bucket(0)).unwrap();
    assert_eq!(d.redo_count(), 1);
    d.step(true).unwrap();
    d.paint(1, AIR, Stroke::Clear).unwrap();
    assert_eq!(d.drawing(), &floor);
    d.step(false).unwrap();
    d.paint(1, AIR, Stroke::Brush(wall)).unwrap();
    assert_eq!(d.step(true), Err(Problem::NoHistory));
    assert_eq!(d.drawing().count(), 49);
}

#[test]
fn brush_transforms_recover_an_asymmetric_layer() {
    let mut d = Desk::default();
    d.paint(3, AMBER, Stroke::Brush(mask(&[0, 3, 15, 17])))
        .unwrap();
    let original = d.drawing().clone();
    for _ in 0..4 {
        d.paint(3, AIR, Stroke::Turn).unwrap();
    }
    assert_eq!(d.drawing(), &original);
    d.paint(3, AIR, Stroke::Mirror).unwrap();
    assert_ne!(d.drawing(), &original);
    d.paint(3, AIR, Stroke::Mirror).unwrap();
    assert_eq!(d.drawing(), &original);
}

#[test]
fn bad_edits_leave_cells_and_history_intact() {
    let mut d = Desk::default();
    d.paint(0, FIR, Stroke::Bucket(0)).unwrap();
    d.paint(1, AIR, Stroke::Repeat).unwrap();
    assert_eq!(d.paint(2, AIR, Stroke::Repeat), Err(Problem::TooBig));
    let bits = (1_u64 << (MAX_PIECES - 2 * SLICE)) - 1;
    d.paint(2, FIR, Stroke::Brush(bits)).unwrap();
    let model = d.drawing().clone();
    assert_eq!(model.count(), MAX_PIECES);
    for ink in ROOT..=u8::MAX {
        assert_eq!(d.paint(2, ink, Stroke::Brush(1)), Err(Problem::Material));
    }
    for invalid in [
        Stroke::Brush(1 << SLICE),
        Stroke::Bucket(SLICE),
        Stroke::Repeat,
    ] {
        assert_eq!(d.paint(0, FIR, invalid), Err(Problem::Outside));
    }
    assert_eq!(d.paint(SIDE, FIR, Stroke::Turn), Err(Problem::Outside));
    assert_eq!(d.paint(3, PLANK, Stroke::Brush(1)), Err(Problem::TooBig));
    assert_eq!(d.undo_count(), 3);
    assert_eq!(d.drawing(), &model);
    for i in 0..90 {
        d.paint(1, if i % 2 == 0 { GLASS } else { FIR }, Stroke::Brush(1))
            .unwrap();
    }
    assert_eq!(d.undo_count(), 64);
    for _ in 0..64 {
        d.step(false).unwrap();
    }
    assert_eq!(d.step(false), Err(Problem::NoHistory));
    for _ in 0..64 {
        d.step(true).unwrap();
    }
    assert_eq!(d.drawing(), &model);
}

#[test]
fn only_player_blocks_connected_by_faces_are_traced() {
    let mut w = World::new(7031);
    let p = Cell(72, 40, 110);
    assert_eq!(Drawing::trace(&w, p), Err(Problem::MissingBuild));
    w.edit(p, PLANK);
    w.edit(p + Cell(0, 1, 0), FIR);
    w.edit(p + Cell(1, 2, 0), GLASS);
    w.edit(p + Cell(1, 1, 0), AIR);
    assert_eq!(Drawing::trace(&w, p).unwrap().count(), 2);
    w.edit(p + Cell(1, 1, 0), PLANK);
    let joined = Drawing::trace(&w, p).unwrap();
    assert_eq!(joined.count(), 4);
    assert_eq!(joined, Drawing::trace(&w, p + Cell(1, 2, 0)).unwrap());
    for x in 2..=7 {
        w.edit(p + Cell(x, 1, 0), GLASS);
    }
    assert_eq!(Drawing::trace(&w, p), Err(Problem::TooWide));
}

#[test]
fn names_and_binary_records_are_bounded_and_validated() {
    let mut d = Drawing::template(Project::Haven);
    for name in ["", " ", "red\nbarn", "two ", "1234567890123456789012345"] {
        assert_eq!(d.rename(name), Err(Problem::UnknownName));
    }
    d.rename(&"🪴".repeat(24)).unwrap();
    let valid = d.encode();
    assert_eq!(valid.len(), MAX_BYTES);
    assert_eq!(Drawing::decode(&valid), Ok(d));
    for i in 0..valid.len() {
        assert!(Drawing::decode(&valid[..i]).is_err());
        let mut bad = valid.clone();
        bad[i] ^= 1;
        assert!(Drawing::decode(&bad).is_err());
    }
    // A checksum is not a substitute for validating the contents.
    let change = |range: std::ops::Range<usize>, byte| {
        let mut bad = valid.clone();
        bad[range].fill(byte);
        let end = bad.len() - 4;
        let tag = bad[..end].iter().fold(0x811c9dc5u32, |h, &b| {
            (h ^ b as u32).wrapping_mul(0x01000193)
        });
        bad[end..].copy_from_slice(&tag.to_le_bytes());
        Drawing::decode(&bad)
    };
    let start = valid.len() - SIZE - 4;
    assert_eq!(change(start..start + 1, SIGNAL), Err(Problem::Material));
    assert_eq!(change(start..start + SIZE, GLASS), Err(Problem::TooBig));
    assert_eq!(change(6..7, 0xff), Err(Problem::UnknownName));
}

#[test]
fn a_drawn_haven_has_the_same_cost_and_destination() {
    let model = Drawing::template(Project::Haven);
    let mut g = Game::new(7031, false);
    let before = g.save();
    let previous = g.inventory;
    let (turn, preview) = g.drawing_site(&model, None).unwrap();
    let anchor = preview.anchor;
    assert_eq!(preview.status, Status::Ready);
    let receipt = g.build_drawing(&model, anchor.0, anchor.2, turn).unwrap();
    let cost = model.bill();
    assert_eq!(g.inventory, std::array::from_fn(|i| previous[i] - cost[i]));
    assert_eq!(g.built, 13);
    let havens = g.world.havens();
    assert_eq!(havens.len(), 1);
    let after = g.save();
    assert_eq!(&after[..5], b"DUSK\x02");
    let restored = Game::load(&after).unwrap();
    assert_eq!(restored.world.havens(), havens);
    assert_eq!(
        Drawing::trace(&restored.world, anchor).unwrap().grid(),
        model.grid()
    );
    assert!(g.undo_plan(&receipt));
    assert_eq!(g.save(), before);
    assert!(g.world.havens().is_empty());
    assert!(!g.undo_plan(&receipt));
}

#[test]
fn every_failure_is_atomic_and_rotations_use_the_same_bill() {
    let mut g = Game::new(7031, false);
    let mut desk = Desk::default();
    desk.paint(0, FIR, Stroke::Brush(mask(&[17, 24, 25])))
        .unwrap();
    desk.paint(1, GLASS, Stroke::Brush(mask(&[25]))).unwrap();
    let model = desk.drawing();
    let (_, preview) = g.drawing_site(model, None).unwrap();
    let p = preview.anchor;
    let before = g.save();
    assert_eq!(
        g.build_drawing(model, -1, 10, 0).err(),
        Some(Status::Outside)
    );
    assert_eq!(g.build_drawing(model, 5, 7, 0).err(), Some(Status::TooFar));
    assert_eq!(
        g.build_drawing(&Drawing::default(), 5, 7, 0).err(),
        Some(Status::NoFooting)
    );
    assert_eq!(g.save(), before);
    let (turn, ready) = g.drawing_site(model, Some((p.0, p.2, 0))).unwrap();
    let hit = ready
        .cells
        .iter()
        .map(|&(q, _)| q)
        .find(|&q| q != p)
        .unwrap();
    g.world.edit(hit, BASALT);
    let terrain = g.save();
    assert_eq!(
        g.build_drawing(model, p.0, p.2, turn).err(),
        Some(Status::Occupied)
    );
    assert_eq!(g.save(), terrain);
    g.world.edit(hit, AIR);
    g.inventory[FIR as usize] = 0;
    let lacking = g.save();
    assert_eq!(
        g.build_drawing(model, p.0, p.2, turn).err(),
        Some(Status::NotEnough)
    );
    assert_eq!(g.save(), lacking);
    for turn in 0..4 {
        let mut g = Game::new(7031, false);
        let (_, site) = g.drawing_site(model, Some((p.0, p.2, turn))).unwrap();
        let corner = [Cell(1, 1, 0), Cell(0, 1, 1), Cell(-1, 1, 0), Cell(0, 1, -1)][turn as usize];
        assert!(site.cells.contains(&(site.anchor + corner, GLASS)));
        assert_eq!(site.status, Status::Ready);
        let receipt = g.build_drawing(model, p.0, p.2, turn).unwrap();
        assert_eq!(g.inventory[FIR as usize], 2);
        assert_eq!(g.world.get(p + corner), GLASS);
        assert!(g.undo_plan(&receipt));
        assert_eq!(g.save(), before);
    }
}

#[test]
fn trial_sites_do_not_mutate_any_valley() {
    for seed in [20, 701, 7031, 120008] {
        let mut g = Game::new(seed, true);
        let old = g.save();
        for project in PROJECTS {
            let model = Drawing::template(project);
            let (turn, preview) = g.drawing_site(&model, None).unwrap();
            assert_eq!(preview.status, Status::Ready, "{project:?} {seed}");
            let anchor = preview.anchor;
            let receipt = g.build_drawing(&model, anchor.0, anchor.2, turn).unwrap();
            assert_eq!(g.built as usize, model.count());
            assert!(g.undo_plan(&receipt));
            assert_eq!(g.save(), old);
        }
    }
}
