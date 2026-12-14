use crate::{
    courier,
    edit::Studio,
    flight::{Run, TracePoint},
    math::*,
    mesh::*,
    pads,
    pose::{Pose, Sample},
    scenery,
    yard::*,
};
use std::f32::consts::TAU;

#[derive(Clone, Copy, PartialEq, Eq)]
#[repr(u8)]
pub enum Mode {
    Lobby,
    Flight,
    Build,
}

pub struct View {
    pub mode: Mode,
    pub outfit: usize,
    pub preview: Option<(Pad, bool)>,
    pub ghost: Vec<TracePoint>,
    pub ghost_outfit: Option<usize>,
    pub ghost_poses: Vec<Sample>,
    pub show_ghost: bool,
    pub chart: Option<crate::lab::Chart>,
    pub animate_chart: bool,
}

impl Default for View {
    fn default() -> Self {
        Self {
            mode: Mode::Lobby,
            outfit: 0,
            preview: None,
            ghost: vec![],
            ghost_outfit: None,
            ghost_poses: vec![],
            show_ghost: true,
            chart: None,
            animate_chart: true,
        }
    }
}

fn animated(kind: Kind) -> bool {
    kind.scenic() || matches!(kind, Kind::Shuttle | Kind::Paper | Kind::Draft | Kind::Tide)
}

pub fn background(m: &mut Mesh, course: &Course) {
    m.vertices.clear();
    // Draw the near platforms before the surrounding islands and clouds.
    for &p in &course.pads {
        if !animated(p.kind) {
            pads::platform(m, p, p.anchor(), 0.);
        }
    }
    scenery::draw(m, course);
}

fn winds(m: &mut Mesh, p: V, t: f32, kind: Kind) {
    let power = if kind == Kind::Draft { 3.2 } else { 1.35 };
    for i in 0..9 {
        let a = i as f32 * 2.4 + t;
        let h = (t * 0.62 + i as f32 * 0.17).fract();
        let point = p + V(a.cos(), 0.2 + h * power, a.sin());
        let d = V(-a.sin(), 0.24, a.cos());
        m.pole(point, point + d * 0.29, (1. - h) * 0.026 + 0.01, WHITE);
    }
}

fn burst(m: &mut Mesh, center: V, t: f32) {
    let mut r = Seed(17034);
    for _ in 0..135 {
        let a = r.unit() * TAU;
        let speed = r.unit() * 6.;
        let phase = (t + r.unit() * 0.72) % 2.;
        let y = (8. + r.unit() * 5.) * phase - 7. * phase * phase;
        let offset = V(speed * a.sin() * phase, y, speed * a.cos() * phase);
        m.group(
            Transform::shift(center + offset)
                .roll(phase * 9. + a)
                .yaw(a * 2. + phase * 6.),
            |m| {
                m.cuboid(
                    ZERO,
                    V(0.13, 0.25, 0.03),
                    pads::INKS[(r.roll() % 7) as usize],
                );
            },
        );
    }
}

pub fn foreground(m: &mut Mesh, studio: &Studio, run: &Run, view: &View, clock: f32) -> usize {
    m.vertices.clear();
    let course = studio.course();
    let edit = view.mode == Mode::Build;
    let flight = view.mode == Mode::Flight;
    let phase = if edit {
        view.chart
            .as_ref()
            .map_or(0., |line| line.time(clock, view.animate_chart))
    } else if flight {
        run.seconds
    } else {
        clock
    };
    scenery::drifting(m, course, clock, edit);
    let channels = if flight {
        run.bells.active()
    } else {
        view.chart
            .as_ref()
            .map_or(u8::MAX, |chart| chart.leg.active())
    };
    let mut flag_order = 0;
    let mut landing = None;
    let mut floor = f32::NEG_INFINITY;
    for (i, &pad) in course.pads.iter().enumerate() {
        let p = if edit && view.chart.is_none() {
            pad.anchor()
        } else {
            pad.center(phase)
        };
        let on_screen = (edit || !run.missing(i)) && pad.available(channels);
        if matches!(pad.kind, Kind::Bell | Kind::Bridge) {
            crate::bells::art::moving(m, pad, channels, run.bells.age(pad, run.seconds));
        }
        if animated(pad.kind) && on_screen {
            let wobble = if run.tearing(i) && flight {
                (clock * 38.).sin() * 0.081
            } else {
                0.
            };
            pads::platform(m, pad, p + Y * wobble, clock);
        }
        if matches!(pad.kind, Kind::Draft | Kind::Spring) {
            winds(m, p, clock, pad.kind);
        }
        if pad.kind == Kind::Flag {
            pads::pennant(m, pad, clock, flag_order < run.passed);
            flag_order += 1;
        }
        if pad.kind == Kind::Hoop {
            crate::hoops::wind(m, pad, clock, run.hoop_age(i));
        }
        if pad.ribbon && pad.available(channels) && (edit || !run.collected[i]) {
            let base = if pad.kind == Kind::Hoop {
                p - Y * 1.37
            } else {
                p
            };
            pads::collectible(m, base, clock + i as f32 * 0.71);
        }
        if edit && view.chart.is_none() && studio.selected() == Some(i) {
            pads::outline(m, pad, 0x113570);
            if matches!(pad.kind, Kind::Shuttle | Kind::Tide) {
                for side in [-1., 1.] {
                    let q = p + pad.travel() * side;
                    m.pole(p + Y * 0.32, q + Y * 0.32, 0.059, INK);
                    m.ball(q + Y * 0.32, V(0.16, 0.16, 0.16), BUTTER, 8);
                }
            }
        }
        if on_screen
            && !pad.kind.airborne()
            && p.1 <= run.flyer.feet.1 + 0.01
            && p.1 > floor
            && pad.spans(run.flyer.feet, p, 0.)
        {
            floor = p.1;
            landing = Some(p);
        }
    }
    if edit
        && view.chart.is_none()
        && let Some(source) = view
            .preview
            .map(|(p, _)| p)
            .or_else(|| studio.selected_pad())
        && source.valid()
    {
        crate::bells::art::links(m, course, source);
    }
    if let Some(chart) = &view.chart {
        chart.draw(m, course, phase, edit);
        if edit && let Some(guide) = Pose::replay(&chart.path, &chart.poses, phase) {
            courier::draw(m, guide, phase, view.outfit, false, false);
        }
    }
    if !edit {
        courier::draw(
            m,
            Pose::live(&run.flyer),
            clock,
            view.outfit,
            !flight || run.complete,
            run.complete,
        );
    }
    if flight && run.complete {
        burst(m, run.flyer.feet, run.celebration);
    }
    // One vertex upload. Only the final range needs blending or discarded pixels.
    let overlay = m.vertices.len();
    if let Some((pad, valid)) = view.preview.filter(|_| edit) {
        m.style = 4;
        let color = if valid { 0x53e5a7 } else { RED };
        if pad.kind == Kind::Hoop && pad.valid() {
            crate::hoops::frame(m, pad, color);
        } else if pad.kind.scenic() && pad.valid() {
            scenery::ornament(m, pad, color, clock);
        } else {
            let q = pad.anchor() - Y * 0.18;
            m.soft_box(q, pad.half() * 2. + Y * 0.48, 0.21, color);
        }
        m.style = 1;
        pads::outline(m, pad, color);
        m.style = 0;
    }
    if !edit && let Some(p) = landing {
        let distance = (run.flyer.feet.1 - p.1).max(0.);
        let radius = 0.32 + (distance * 0.048).min(0.32);
        let shadow = run.flyer.feet.flat() + Y * (p.1 + 0.04);
        m.style = 5;
        m.taper(shadow, shadow + Y * 0.003, radius, radius, INK, 20);
        m.style = 0;
    }
    if flight
        && view.show_ghost
        && !run.complete
        && let Some(ghost) = Pose::replay(&view.ghost, &view.ghost_poses, run.seconds)
        && (ghost.feet - run.flyer.feet).length() > 0.8
    {
        m.style = 4;
        courier::draw(
            m,
            ghost,
            clock,
            view.ghost_outfit.unwrap_or(view.outfit),
            false,
            false,
        );
        m.style = 0;
    }
    overlay
}
