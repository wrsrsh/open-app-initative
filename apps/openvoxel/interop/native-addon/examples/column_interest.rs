//! Maintain a bounded square of candidate chunk columns from a single live session.
//! This observer never opens a socket, reads a world or sends a command.
#![forbid(unsafe_code)]

use serde::Serialize;
use std::io::{self, BufRead, Write};
use voxel_native_addon::{Observation, Session, consume};

fn invalid() -> io::Error {
    io::Error::from(io::ErrorKind::InvalidData)
}

// Half-open integer bounds [x0, z0, x1, z1]. The extra width of i64 leaves
// room for the radius and exclusive endpoint even at an i32 chunk boundary.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
struct Square([i64; 4]);

fn column(coordinate: f64) -> io::Result<i64> {
    // Floor first so even a subnormal just below zero maps to column -1.
    let index = (coordinate.floor() as i64).div_euclid(16);
    if !coordinate.is_finite() || i32::try_from(index).is_err() {
        return Err(invalid());
    }
    Ok(index)
}

impl Square {
    fn around([x, _, z]: [f64; 3], radius: u8) -> io::Result<Self> {
        let (x, z, r) = (column(x)?, column(z)?, i64::from(radius));
        Ok(Self([x - r, z - r, x + r + 1, z + r + 1]))
    }
}

type Rect = [i64; 4];

// Subtract equal-size squares. The x strip spans the full height and the z
// strip only the shared width, so a diagonal move counts corners exactly once.
fn difference(from: Option<Square>, except: Option<Square>) -> Vec<Rect> {
    let Some(Square(bounds @ [x0, z0, x1, z1])) = from else {
        return Vec::new();
    };
    let Some(Square([a, b, c, d])) = except else {
        return vec![bounds];
    };
    let (left, right) = (x0.max(a), x1.min(c));
    if left >= right || z0 >= d || z1 <= b {
        return vec![bounds];
    }
    let mut strips = Vec::with_capacity(2);
    if x0 < a {
        strips.push([x0, z0, left, z1]);
    } else if x1 > c {
        strips.push([right, z0, x1, z1]);
    }
    if z0 < b {
        strips.push([left, z0, right, b]);
    } else if z1 > d {
        strips.push([left, d, right, z1]);
    }
    strips
}

fn area(strips: &[Rect]) -> u64 {
    strips
        .iter()
        .map(|[x, z, end_x, end_z]| ((end_x - x) * (end_z - z)) as u64)
        .sum()
}

#[derive(Serialize)]
struct Change<'a> {
    kind: &'static str,
    sequence: u32,
    remove: &'a [Rect],
    add: &'a [Rect],
}

#[derive(Serialize, Default)]
struct Summary {
    kind: &'static str,
    protocol: i32,
    radius: u8,
    events: usize,
    positions: u32,
    changes: u32,
    added: u64,
    removed: u64,
}

fn emit(out: &mut impl Write, row: &impl Serialize) -> io::Result<()> {
    serde_json::to_writer(&mut *out, row)?;
    writeln!(out)?;
    out.flush()
}

// consume checks stream identity, sequence, clock, cumulative counters and
// the final marker. Require the --until disconnect event contract as well.
fn next_square(
    s: &Session,
    current: Option<Square>,
    in_play: bool,
    radius: u8,
) -> io::Result<Option<Square>> {
    let first = s.sequence == Some(1);
    let ending = s.event == "disconnect";
    if s.sequence.is_none()
        || s.terminal != ending
        || s.disconnected != ending
        || (first && s.event != "join")
    {
        return Err(invalid());
    }
    let d = s.interval.delta;
    match (
        s.event.as_str(),
        s.joined,
        d.joins,
        d.configurations,
        d.teleports,
        d.keepalives,
    ) {
        ("join", true, 1, n, 0, 0) if first || n == 0 => Ok(None),
        ("configuration", false, 0, 1, 0, 0) => Ok(None),
        ("position", true, 0, 0, 1, 0) if in_play => {
            let pose = s.last_pose.as_ref().ok_or_else(invalid)?;
            Square::around(pose.position, radius).map(Some)
        }
        ("keepalive", true, 0, 0, 0, 1) if in_play => Ok(current),
        ("disconnect", true, 0, 0, 0, 0) if in_play => Ok(None),
        _ => Err(invalid()),
    }
}

pub fn track(input: impl BufRead, mut output: impl Write, radius: u8) -> io::Result<()> {
    if radius > 32 {
        return Err(invalid());
    }
    let mut summary = Summary {
        kind: "column_summary",
        radius,
        ..Summary::default()
    };
    let mut current = None;
    let mut in_play = false;
    let result = consume(input, |record| {
        let Observation::Join(session) = &record.observation else {
            return Err(invalid());
        };
        let next = next_square(session, current, in_play, radius)?;
        in_play = session.joined;
        summary.protocol = session.protocol;
        summary.positions = session.totals.teleports;
        if next != current {
            let remove = difference(current, next);
            let add = difference(next, current);
            summary.changes += 1;
            summary.added += area(&add);
            summary.removed += area(&remove);
            emit(
                &mut output,
                &Change {
                    kind: "column_delta",
                    sequence: session.sequence.ok_or_else(invalid)?,
                    remove: &remove,
                    add: &add,
                },
            )?;
            current = next;
        }
        Ok(())
    })?;
    if current.is_some() || summary.added != summary.removed {
        return Err(invalid());
    }
    summary.events = result.records;
    emit(&mut output, &summary)
}

#[cfg(not(test))]
fn main() -> std::process::ExitCode {
    use std::process::ExitCode;

    let mut args = std::env::args_os().skip(1);
    let radius = args
        .next()
        .filter(|flag| flag == "--radius")
        .and_then(|_| args.next())
        .and_then(|n| n.to_str()?.parse::<u8>().ok())
        .filter(|r| *r <= 32 && args.next().is_none());
    let Some(radius) = radius else {
        eprintln!("Usage: column_interest --radius 0..32");
        return ExitCode::from(2);
    };
    match track(io::stdin().lock(), io::stdout().lock(), radius) {
        Ok(()) => ExitCode::SUCCESS,
        Err(_) => {
            eprintln!("Column tracking failed. Check the disconnect stream and output.");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::{Value, json};
    use std::collections::BTreeSet;

    fn cells(rects: &[Rect]) -> BTreeSet<(i64, i64)> {
        let mut result = BTreeSet::new();
        for &[x0, z0, x1, z1] in rects {
            assert!(x0 < x1 && z0 < z1);
            for x in x0..x1 {
                for z in z0..z1 {
                    assert!(result.insert((x, z)), "duplicate corner");
                }
            }
        }
        assert_eq!(result.len() as u64, area(rects));
        result
    }

    #[test]
    fn strips_equal_naive_set_subtraction_for_all_directions_and_jumps() {
        for r in 0..=4 {
            let a = Square::around([-16.0, 0.0, 16.0], r).unwrap();
            let full = cells(&[a.0]);
            assert_eq!(full.len(), (2 * usize::from(r) + 1).pow(2));
            assert_eq!(cells(&difference(Some(a), None)), full);
            assert!(difference(None, Some(a)).is_empty());
            for dx in -10..=10 {
                for dz in -10..=10 {
                    let b = Square::around(
                        [f64::from(dx - 1) * 16.0, 999.0, f64::from(dz + 1) * 16.0],
                        r,
                    )
                    .unwrap();
                    let rest = difference(Some(a), Some(b));
                    assert!(rest.len() <= 2);
                    let expected = full.difference(&cells(&[b.0])).copied().collect();
                    assert_eq!(cells(&rest), expected);
                }
            }
        }
    }

    #[test]
    fn negative_edges_extremes_and_nonfinite_coordinates() {
        for (x, expected) in [
            (-16.25, -2),
            (-16.0, -1),
            (-0.01, -1),
            (-f64::from_bits(1), -1),
            (-0.0, 0),
            (15.9999, 0),
            (16.0, 1),
        ] {
            assert_eq!(column(x).unwrap(), expected);
        }
        let limit = 16.0 * (1u64 << 31) as f64;
        let far = Square::around([-limit, 0.0, limit - 1.0], 32).unwrap();
        assert_eq!(area(&[far.0]), 4225);
        for x in [-limit - 1.0, limit, f64::MAX, f64::NAN, f64::NEG_INFINITY] {
            assert!(column(x).is_err());
        }
    }

    // Same column, diagonal boundary crossing, reconfiguration, fresh entry.
    fn stream() -> Vec<Value> {
        let mut joins = 0;
        let mut configs = 1;
        let mut teleports = 0;
        let mut keepalives = 0;
        [
            ("join", 0., 0.), ("position", -0.5, 3.), ("position", -11., 14.),
            ("keepalive", -11., 14.), ("position", 0., 16.), ("configuration", 0., 0.),
            ("join", 0., 0.), ("position", 0., 16.), ("disconnect", 0., 16.)
        ].into_iter().enumerate().map(|(i,(event,x,z))| {
            match event {
                "join" => joins += 1,
                "configuration" => configs += 1,
                "position" => teleports += 1,
                "keepalive" => keepalives += 1,
                _ => {}
            }
            json!({
                "ok":true,"schema_version":1,"kind":"join","protocol":778,
                "sequence":i+1,"session_us":i*10,"event":event,"final":event=="disconnect",
                "joined":event!="configuration","disconnected":event=="disconnect",
                "joins":joins,"configurations":configs,"keepalives":keepalives,"teleports":teleports,
                "frames_in":i+5,"frames_out":i+3,"decoded_bytes":i*24+200,
                "position":[x,0,z],"rotation":[0,0]
            })
        }).collect()
    }

    fn render(events: &[Value], radius: u8) -> (bool, Vec<Value>) {
        let text = events
            .iter()
            .map(Value::to_string)
            .collect::<Vec<_>>()
            .join("\n");
        let mut out = Vec::new();
        let ok = track(text.as_bytes(), &mut out, radius).is_ok();
        let rows = String::from_utf8(out)
            .unwrap()
            .lines()
            .map(|line| serde_json::from_str(line).unwrap())
            .collect();
        (ok, rows)
    }

    #[test]
    fn emits_exact_changes_and_forgets_the_previous_entry() {
        let (ok, rows) = render(&stream(), 1);
        assert!(ok);
        assert_eq!(rows.len(), 6);
        assert_eq!(
            rows[0],
            json!({"kind":"column_delta","sequence":2,"add":[[-2,-1,1,2]],"remove":[]})
        );
        assert_eq!(
            rows[1],
            json!({"kind":"column_delta","sequence":5,
            "remove":[[-2,-1,-1,2],[-1,-1,1,0]],"add":[[1,0,2,3],[-1,2,1,3]]})
        );
        assert_eq!(rows[2]["sequence"], 6);
        assert_eq!(rows[2]["remove"], json!([[-1, 0, 2, 3]]));
        assert_eq!(rows[3]["sequence"], 8);
        assert_eq!(rows[3]["add"], rows[2]["remove"]);
        assert_eq!(rows[4]["sequence"], 9);
        assert_eq!(
            rows[5],
            json!({"kind":"column_summary","protocol":778,"radius":1,"events":9,
            "positions":4,"changes":5,"added":23,"removed":23})
        );
        assert_eq!(render(&stream(), 0).1.last().unwrap()["added"], 3);
        assert_eq!(render(&stream(), 32).1.last().unwrap()["added"], 8579);
    }

    #[test]
    fn refuses_failed_incomplete_unsequenced_or_inconsistent_input_without_summary() {
        let source = stream();
        for end in 0..source.len() {
            assert!(!render(&source[..end], 1).0);
        }
        assert!(!render(&source, 33).0);
        assert!(
            !render(
                &[
                    json!({"ok":true,"kind":"status","version":"1.8","protocol":47,
            "mapped":true,"ping_us":500})
                ],
                1
            )
            .0
        );
        for i in 0..10 {
            let mut bad = source.clone();
            match i {
                0 => bad[8] = json!({"kind":"InvalidData","ok":false,"error":"secret"}),
                1 => bad[4]["position"][2] = json!(1e100),
                2 => bad[2]["sequence"] = json!(2),
                3 => bad[7]["teleports"] = json!(3),
                4 => bad[6]["event"] = json!("position"),
                5 => bad[0]["event"] = json!("unknown"),
                6 => bad[8]["disconnected"] = json!(false),
                7 => bad[5]["joined"] = json!(true),
                8 => bad.push(bad[8].clone()),
                _ => {
                    bad.truncate(1);
                    for field in ["sequence", "event", "final"] {
                        bad[0].as_object_mut().unwrap().remove(field);
                    }
                }
            }
            let (ok, rows) = render(&bad, 1);
            assert!(!ok, "accepted mutation {i}");
            assert!(rows.iter().all(|r| r["kind"] == "column_delta"));
            assert!(!format!("{rows:?}").contains("secret"));
        }
    }
}
