//! Display-only postures. Live couriers use the 120 Hz simulation.
//! Local matches also sample six bytes beside each 20 Hz replay point.

use crate::{
    flight::{Flyer, TRACE_STEP, TracePoint, trace_at},
    math::{V, lerp},
};

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Pose {
    pub feet: V,
    pub facing: f32,
    pub ground: bool,
    pub speed: f32,
    pub stride: f32,
    pub wings: f32,
    pub bank: f32,
    pub squash: f32,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Sample {
    speed: u8,
    stride: i8,
    wings: u8,
    bank: i8,
    squash: u8,
    ground: bool,
}

impl Sample {
    pub fn capture(f: &Flyer) -> Self {
        let pose = Pose::live(f);
        Self {
            speed: (pose.speed * 255.).round() as u8,
            stride: (pose.stride * 127.).round() as i8,
            wings: (pose.wings * 255.).round() as u8,
            bank: (pose.bank * 127.).round() as i8,
            squash: (pose.squash * 255.).round() as u8,
            ground: pose.ground,
        }
    }
}

impl Pose {
    pub fn live(f: &Flyer) -> Self {
        let ground = f.grounded.is_some();
        let speed = (f.velocity.flat().length() / 8.).min(1.);
        Self {
            feet: f.feet,
            facing: f.facing,
            ground,
            speed,
            stride: if ground { f.stride.sin() * speed } else { 0. },
            wings: f.wings,
            bank: f.bank,
            squash: f.squish,
        }
    }

    pub fn replay(path: &[TracePoint], poses: &[Sample], seconds: f32) -> Option<Self> {
        let TracePoint { feet, facing } = trace_at(path, seconds)?;
        let at = seconds / TRACE_STEP;
        let index = at as usize;
        let t = at.fract();
        if let Some(a) = poses.get(index) {
            let b = poses.get(index + 1).unwrap_or(a);
            let blend = |x: u8, y: u8| lerp(x as f32, y as f32, t) / 255.;
            let signed = |x: i8, y: i8| lerp(x as f32, y as f32, t) / 127.;
            return Some(Self {
                feet,
                facing,
                ground: if t < 0.5 { a.ground } else { b.ground },
                speed: blend(a.speed, b.speed),
                stride: signed(a.stride, b.stride),
                wings: blend(a.wings, b.wings),
                bank: signed(a.bank, b.bank),
                squash: blend(a.squash, b.squash),
            });
        }
        // Persistent solo records carry only position and heading. Use
        // adjacent samples to estimate the gait and a shallow gliding descent.
        let a = path[index];
        let b = *path.get(index + 1).unwrap_or(&a);
        let velocity = (b.feet - a.feet) * (1. / TRACE_STEP);
        let speed = (velocity.flat().length() / 8.).min(1.);
        let ground = velocity.1.abs() < 0.12;
        Some(Self {
            feet,
            facing,
            ground,
            speed,
            stride: if ground {
                (seconds * 19.5).sin() * speed
            } else {
                0.
            },
            wings: if (-4.7..-0.2).contains(&velocity.1) {
                1.
            } else {
                0.
            },
            bank: ((b.facing - a.facing).sin() * 3.).clamp(-1., 1.),
            squash: 0.,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{
        flight::{Input, Run},
        trails,
    };

    #[test]
    fn match_ghost_tracks_the_recorded_takeoff_glide_and_landing() {
        assert_eq!(size_of::<Sample>(), 6);
        let course = trails::empty();
        let mut run = Run::in_meet(&course);
        let mut seen = [false; 4];
        for i in 0..210 {
            let input = Input {
                forward: if i < 18 { 0.53 } else { 0. },
                jump: (18..146).contains(&i),
                ..Input::default()
            };
            run.advance(&course, 1. / 120., input);
            if run.ticks.is_multiple_of(6) {
                let live = Pose::live(&run.flyer);
                let replay = Pose::replay(&run.trace, &run.poses, run.seconds).unwrap();
                assert_eq!(replay.ground, live.ground);
                assert!((live.feet - replay.feet).length() < 0.001);
                for (a, b) in [
                    (live.wings, replay.wings),
                    (live.stride, replay.stride),
                    (live.speed, replay.speed),
                    (live.bank, replay.bank),
                    (live.squash, replay.squash),
                ] {
                    assert!((a - b).abs() < 0.005, "live {a} replay {b}");
                }
                seen[0] |= live.stride.abs() > 0.1;
                seen[1] |= !live.ground && live.wings < 0.1;
                seen[2] |= live.wings > 0.85;
                seen[3] |= live.ground && live.squash > 0.1;
            }
        }
        assert!(seen.into_iter().all(|ok| ok), "{seen:?}");
        assert_eq!(run.trace.len(), run.poses.len());
    }

    #[test]
    fn solo_flights_allocate_no_pose_track_and_both_formats_stop_together() {
        let course = trails::empty();
        for mut run in [Run::new(&course), Run::in_meet(&course)] {
            let solo = run.poses.is_empty();
            let input = Input {
                jump: true,
                ..Input::default()
            };
            for _ in 0..1510 {
                run.advance(&course, 0.2, input);
            }
            assert_eq!(run.trace.len(), 6000);
            assert_eq!(run.poses.len(), if solo { 0 } else { 6000 });
            assert!(Pose::replay(&run.trace, &run.poses, 299.96).is_some());
            assert!(Pose::replay(&run.trace, &run.poses, 300.).is_none());
        }
    }
}
