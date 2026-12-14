//! Browser ABI. Typed arrays are borrowed only until the next Wasm call that
//! allocates. JavaScript copies snapshots and hands mesh bytes straight to GL.
use crate::plans::{PROJECTS, Plan, Receipt, Status};
use crate::trail::Trail;
use crate::wildlife::{Frame, Habitats, habitats};
use crate::{game::*, material::*, math::*, mesh::Mesh, player::*, save::LIMIT, terrain::*};
use std::cell::RefCell;

const LIGHTS: usize = 12;
struct Session {
    game: Game,
    snapshot: [f32; 128],
    mesh: Mesh,
    transfer: Vec<u8>,
    survey: Vec<u8>,
    trail: Option<Trail>,
    planning: Vec<f32>,
    receipt: Option<Receipt>,
    animals: Option<(u32, Habitats)>,
}

thread_local! {
    static SESSION: RefCell<Option<Session>> = const {RefCell::new(None)};
}

fn with<R>(run: impl FnOnce(&mut Session) -> R) -> R {
    SESSION.with_borrow_mut(|s| run(s.as_mut().expect("Start a world first")))
}

#[unsafe(no_mangle)]
pub extern "C" fn start(seed: u32, creative: u32) {
    let game = Game::new(seed, creative != 0);
    SESSION.with_borrow_mut(|s| {
        *s = Some(Session {
            game,
            snapshot: [0.; 128],
            mesh: Mesh::default(),
            transfer: Vec::new(),
            survey: Vec::new(),
            trail: None,
            planning: Vec::new(),
            receipt: None,
            animals: None,
        })
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn tick(dt: f32, forward: f32, right: f32, buttons: u32, yaw: f32, pitch: f32) {
    with(|session| {
        let g = &mut session.game;
        g.player.look(yaw, pitch);
        let mut input = Input {
            forward,
            right,
            jump: buttons & 1 != 0,
            descend: buttons & 2 != 0,
            sprint: buttons & 4 != 0,
            mine: buttons & 8 != 0,
        };
        if buttons & 16 != 0 {
            if let Some(trail) = &mut session.trail
                && trail.goal == g.objective()
            {
                trail.steer(g, dt, &mut input, buttons & 32 != 0);
            }
        } else {
            session.trail = None;
        }
        g.tick(dt, input);
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn command(op: u32, value: u32) {
    with(|session| {
        let g = &mut session.game;
        match op {
            0 => g.cancel(),
            1 => g.place(),
            2 => g.craft(value as usize),
            3 => g.relight(),
            4 => g.visit(value as usize),
            5 => g.rest(),
            6 if g.creative => g.player.flying = !g.player.flying,
            7 if (value as usize) < g.belt.len() => g.selected = g.belt[value as usize],
            9 if value < ROOT as u32 => g.equip(value as u8),
            8 => g.world.dirty.fill(true),
            _ => {}
        }
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn snapshot() -> *const f32 {
    with(|s| {
        let g = &mut s.game;
        let p = &g.player;
        let eye = p.eye();
        let hit = g.focus();
        let at = hit.map_or(Vec3(-1., -1., -1.), |h| h.cell.base());
        let a = &mut s.snapshot;
        a[..28].copy_from_slice(&[
            eye.0,
            eye.1,
            eye.2,
            p.yaw,
            p.pitch,
            g.hour,
            g.day as f32,
            g.creative as u8 as f32,
            p.flying as u8 as f32,
            g.selected as f32,
            g.progress,
            g.nearest_site().map_or(-1., |v| v as f32),
            at.0,
            at.1,
            at.2,
            hit.map_or(0., |h| h.block as f32),
            g.signals as f32,
            g.mined as f32,
            g.built as f32,
            g.revision as f32,
            g.event as u8 as f32,
            g.resource as f32,
            g.changed.0 as f32,
            g.changed.1 as f32,
            g.changed.2 as f32,
            (g.world.get(eye.cell()) == WATER && eye.1 < SEA as f32 - 0.1) as u8 as f32,
            p.grounded as u8 as f32,
            p.swimming as u8 as f32,
        ]);
        a[115] = g.objective() as u8 as f32;
        a[116] = s.trail.as_ref().is_some_and(Trail::at_end) as u8 as f32;
        a[117..120].copy_from_slice(&p.speed.array());
        a[120] = g.observed() as f32;
        a[123] = g.world.get(g.changed) as f32;
        let sky = g.weather();
        a[124..128].copy_from_slice(&[
            sky.precipitation,
            sky.clouds,
            sky.snowline,
            g.shelter() as u8 as f32,
        ]);
        g.event = Event::Quiet;
        for (i, &b) in g.belt.iter().enumerate() {
            a[108 + i] = b as f32;
        }
        for (i, &v) in g.inventory.iter().enumerate() {
            a[28 + i] = v as f32;
        }
        for (i, p) in g.world.sites.iter().enumerate() {
            a[50 + i * 3..53 + i * 3].copy_from_slice(&p.center().array());
        }
        // Insertion into a fixed nearest-light list avoids heap churn and
        // fits within mobile fragment uniform limits even for large builds.
        let mut nearest = [(f32::INFINITY, Vec3::default(), 0.); LIGHTS];
        let mut consider = |c: Cell, energy: f32| {
            let point = c.center();
            let d = (point - eye).length_sq();
            if d >= nearest[LIGHTS - 1].0 {
                return;
            }
            let idx = nearest.partition_point(|v| v.0 <= d);
            nearest.copy_within(idx..LIGHTS - 1, idx + 1);
            nearest[idx] = (d, point, energy);
        };
        for &c in &g.world.lights {
            consider(c, 1.);
        }
        for (i, &c) in g.world.sites.iter().enumerate() {
            if g.signals & (1 << i) != 0 {
                consider(c, 1.65);
            }
        }
        for (i, (_, p, e)) in nearest.into_iter().enumerate() {
            a[60 + i * 4..64 + i * 4].copy_from_slice(&[p.0, p.1, p.2, e]);
        }
        a.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn waypoint() -> *const f32 {
    with(|s| {
        s.trail = Trail::plan(&s.game);
        let Some(trail) = s.trail.as_ref() else {
            return std::ptr::null();
        };
        s.snapshot[120..123].copy_from_slice(&trail.target.array());
        s.snapshot[120..].as_ptr()
    })
}

impl Session {
    fn habitats(&mut self) -> Habitats {
        let revision = self.game.revision;
        if let Some((when, animals)) = self.animals
            && when == revision
        {
            return animals;
        }
        let animals = habitats(&self.game.world);
        self.animals = Some((revision, animals));
        animals
    }
}

/// Packed block instances borrowed until the next engine call.
#[unsafe(no_mangle)]
pub extern "C" fn animals() -> *const f32 {
    with(|s| {
        let sites = s.habitats();
        crate::fauna::draw(&s.game, sites, &mut s.planning);
        s.planning.as_ptr()
    })
}

/// Each row holds current focus coordinates, followed by the first sighting.
#[unsafe(no_mangle)]
pub extern "C" fn wildlife() -> *const f32 {
    with(|s| {
        s.planning.clear();
        for (id, animal) in s.habitats().into_iter().enumerate() {
            let center = animal.map_or(Vec3(-1., -1., -1.), |a| a.center(s.game.hour));
            s.planning.extend(center.array());
            let note = s.game.notes[id];
            s.planning
                .extend(note.map_or([0.; 3], |n| [n.day as f32, n.minute as f32, n.sky as f32]));
        }
        s.planning.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn watch_animal(id: usize, revisit: u32) -> u32 {
    with(|s| {
        let Some(&Some(animal)) = s.habitats().get(id) else {
            return 0;
        };
        if revisit != 0 {
            s.trail = None;
            s.game.revisit(animal) as u32
        } else {
            s.trail = Trail::photograph(&s.game, animal);
            s.trail.is_some() as u32
        }
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn sighting(yaw: f32, pitch: f32, degrees: f32, aspect: f32, record: u32) -> i32 {
    with(|s| {
        let animals = s.habitats();
        s.game
            .sighting(
                animals,
                Frame {
                    yaw,
                    pitch,
                    degrees,
                    aspect,
                },
                record != 0,
            )
            .map_or(-1, |v| v as i32)
    })
}

/// List active planting sites plus the nearest empty frames. The physical
/// center, never the position in this list, identifies an interaction.
#[unsafe(no_mangle)]
pub extern "C" fn garden() -> *const f32 {
    use crate::garden::MAX_PLANTS;
    with(|s| {
        let g = &s.game;
        let beds = &mut s.planning;
        let eye = g.player.eye();
        let mut cells = g.world.beds();
        cells.sort_by_key(|&c| ((c.center() - eye).length_sq() * 10.) as u32);
        beds.clear();
        beds.extend([
            0.,
            g.garden.collected() as f32,
            MAX_PLANTS as f32,
            g.garden.entries().len() as f32,
            cells.len() as f32,
        ]);
        let mut empty = 0;
        for center in cells {
            let plant = g.garden.at(center);
            if plant.is_none() {
                if empty >= MAX_PLANTS {
                    continue;
                }
                empty += 1;
            }
            let (material, count) = plant.map_or((AIR, 0), |p| p.yield_of(g.garden.bees()));
            beds.extend([
                index(center) as f32,
                g.close_to_bed(center) as u8 as f32,
                g.world.open_sky(center) as u8 as f32,
                g.world.clear_stem(center) as u8 as f32,
                plant.map_or(-1., |p| p.kind as u8 as f32),
                plant.map_or(-1., |p| p.stage as u8 as f32),
                material as f32,
                count as f32,
            ]);
            beds[0] += 1.;
        }
        beds.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn tend(key: usize, seed: usize) -> u32 {
    use crate::garden::{Care, FLOWERS};
    with(|s| {
        if s.receipt.is_some() || key >= VOLUME || seed > FLOWERS.len() {
            return Care::Missing as u32;
        }
        s.game.tend(coords(key), FLOWERS.get(seed).copied()) as u32
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn garden_route(key: usize) -> u32 {
    with(|s| {
        if key >= VOLUME {
            return 0;
        }
        s.trail = Trail::to_bed(&s.game, coords(key));
        s.trail.is_some() as u32
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn pin_site(x: i32, z: i32) -> i32 {
    with(|s| {
        let site = if x == -1 && z == -1 {
            Trail::here(&s.game)
        } else {
            Trail::surface(&s.game.world, x, z)
        };
        site.map_or(-1, |p| index(p) as i32)
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn pins() -> usize {
    with(|s| {
        s.transfer.clear();
        s.game.pins.encode(&mut s.transfer);
        s.transfer.len()
    })
}

/// Adding and renaming read UTF-8 text from the normal transfer buffer.
#[unsafe(no_mangle)]
pub extern "C" fn edit_pin(action: u32, id: usize) -> u32 {
    with(|s| {
        let name = std::str::from_utf8(&s.transfer).unwrap_or_default();
        let g = &mut s.game;
        let changed = match action {
            0 if id < VOLUME => g.pins.add(coords(id), name),
            1 => g.pins.rename(id, name),
            2 => g.pins.track(Some(id)),
            3 => g.pins.track(None),
            4 => g.pins.remove(id),
            _ => false,
        };
        if changed {
            g.revision = g.revision.wrapping_add(1);
        }
        changed as u32
    })
}

/// A map preview does not change a live route. A walk request runs the same
/// search again against the latest terrain before taking control of the view.
#[unsafe(no_mangle)]
pub extern "C" fn pin_route(site: usize, walk: u32) -> *const f32 {
    with(|s| {
        if site >= VOLUME {
            return std::ptr::null();
        }
        let Some(trail) = Trail::to_pin(&s.game, coords(site)) else {
            return std::ptr::null();
        };
        s.planning.clear();
        s.planning.push(trail.steps().len() as f32);
        s.planning
            .extend(trail.steps().iter().map(|&c| index(c) as f32));
        if walk != 0 {
            s.trail = Some(trail);
        }
        s.planning.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn seed() -> u32 {
    with(|s| s.game.world.seed)
}

#[unsafe(no_mangle)]
pub extern "C" fn next_chunk() -> i32 {
    with(|s| {
        if let Some(i) = s.game.world.dirty.iter().position(|&v| v) {
            s.mesh.build(&s.game.world, i);
            s.game.world.dirty[i] = false;
            i as i32
        } else {
            -1
        }
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn faces(layer: u32) -> *const u8 {
    with(|s| match layer {
        0 => s.mesh.solid.as_ptr().cast(),
        1 => s.mesh.translucent.as_ptr().cast(),
        _ => s.mesh.plants.as_ptr().cast(),
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn count(layer: u32) -> usize {
    with(|s| match layer {
        0 => s.mesh.solid.len(),
        1 => s.mesh.translucent.len(),
        _ => s.mesh.plants.len(),
    })
}

// Planning data is requested only while reading the journal or moving a plan.
// Each packet begins with the number of following records.
#[unsafe(no_mangle)]
pub extern "C" fn catalogue() -> *const f32 {
    with(|s| {
        let data = &mut s.planning;
        data.clear();
        data.push(PROJECTS.len() as f32);
        for project in PROJECTS {
            let parts = project.parts();
            data.extend([project.towers() as f32, parts.len() as f32]);
            data.extend(project.cost().map(f32::from));
            for (p, b) in parts {
                data.extend(p.base().array());
                data.push(b as f32);
            }
        }
        data.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn proposal(id: usize, x: i32, z: i32, turn: i32) -> *const f32 {
    with(|s| {
        let Some(&project) = PROJECTS.get(id) else {
            return std::ptr::null();
        };
        let plan = if turn < 0 {
            s.game.ahead(project)
        } else {
            Plan {
                project,
                x,
                z,
                turn: turn as u8 % 4,
            }
        };
        let preview = s.game.preview(plan);
        let data = &mut s.planning;
        data.clear();
        data.extend([
            preview.cells.len() as f32,
            preview.status as u8 as f32,
            plan.turn as f32,
        ]);
        data.extend(preview.anchor.base().array());
        for (p, b) in preview.cells {
            data.extend(p.base().array());
            let conflict = !inside(p) || solid(s.game.world.get(p)) || s.game.player.intersects(p);
            data.push(if conflict { -(b as f32) } else { b as f32 });
        }
        data.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn construct(id: usize, x: i32, z: i32, turn: u8) -> u32 {
    with(|s| {
        let Some(&project) = PROJECTS.get(id) else {
            return Status::Outside as u32;
        };
        if s.receipt.is_some() {
            return Status::Occupied as u32;
        }
        match s.game.construct(Plan {
            project,
            x,
            z,
            turn,
        }) {
            Ok(receipt) => {
                s.receipt = Some(receipt);
                Status::Ready as u32
            }
            Err(issue) => issue as u32,
        }
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn review(undo: u32) -> u32 {
    with(|s| {
        let Some(receipt) = s.receipt.take() else {
            return 0;
        };
        (undo == 0 || s.game.undo_plan(&receipt)) as u32
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn havens() -> *const f32 {
    with(|s| {
        let keys = s.game.world.havens();
        s.planning.clear();
        s.planning.push(keys.len() as f32);
        for key in keys {
            s.planning.push(key as f32);
            s.planning.extend(coords(key).center().array());
        }
        s.planning.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn visit_haven(key: usize) -> u32 {
    with(|s| s.game.visit_haven(key) as u32)
}

#[unsafe(no_mangle)]
pub extern "C" fn forecast() -> *const f32 {
    with(|s| {
        s.planning.clear();
        for time in s.game.forecast() {
            let sky = time.sky;
            s.planning.extend([
                time.day as f32,
                time.hour,
                sky.precipitation,
                sky.clouds,
                sky.snowline,
            ]);
        }
        s.planning.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn wake(index: usize) -> u32 {
    with(|s| s.game.wait_until(index) as u32)
}

#[unsafe(no_mangle)]
pub extern "C" fn survey() -> *const u8 {
    with(|s| {
        s.survey.clear();
        let world = &s.game.world;
        for z in 0..WIDTH {
            for x in 0..WIDTH {
                let y = world.top(x, z).max(SEA - 1);
                s.survey.extend([world.get(Cell(x, y, z)), y as u8]);
            }
        }
        s.survey.as_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn save() -> usize {
    with(|s| {
        s.transfer = s.game.save();
        s.transfer.len()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn buffer(size: usize) -> *mut u8 {
    with(|s| {
        if size > LIMIT {
            return std::ptr::null_mut();
        }
        if size > 0 {
            s.transfer.resize(size, 0);
        }
        s.transfer.as_mut_ptr()
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn restore() -> u32 {
    with(|s| {
        if let Some(g) = Game::load(&s.transfer) {
            s.game = g;
            s.trail = None;
            s.receipt = None;
            s.animals = None;
            1
        } else {
            0
        }
    })
}
