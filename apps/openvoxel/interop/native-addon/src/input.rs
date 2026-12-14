use crate::{Counters, Interval, Mapping, Observation, Pose, Session};
use serde::{Deserialize, Deserializer, de::DeserializeOwned};
use std::collections::BTreeSet;

type Check<T> = Result<T, &'static str>;

// Missing fields identify a legacy snapshot. An explicitly null stream marker
// must never silently downgrade a sequenced record to that format.
fn supplied<'de, D: Deserializer<'de>, T: Deserialize<'de>>(d: D) -> Result<Option<T>, D::Error> {
    T::deserialize(d).map(Some)
}

#[derive(Deserialize)]
struct Header {
    ok: bool,
    kind: String,
    #[serde(default, deserialize_with = "supplied")]
    schema_version: Option<u8>,
    #[serde(default, deserialize_with = "supplied")]
    sequence: Option<u32>,
    #[serde(default, deserialize_with = "supplied")]
    event: Option<String>,
    #[serde(rename = "final", default, deserialize_with = "supplied")]
    terminal: Option<bool>,
}

#[derive(Deserialize)]
struct Join {
    protocol: i32,
    joined: bool,
    disconnected: bool,
    session_us: u64,
    compression: Option<u32>,
    position: [f64; 3],
    rotation: [f32; 2],
}

#[derive(Deserialize)]
struct Status {
    protocol: i32,
    version: String,
    mapped: bool,
    players: Option<u64>,
    capacity: Option<u64>,
    ping_us: u64,
}

#[derive(Deserialize)]
struct Versions {
    versions: Vec<Mapping>,
}

#[derive(Deserialize)]
struct Failure {
    error: String,
}

fn decode<T: DeserializeOwned>(line: &[u8]) -> Check<T> {
    // Do not leak malformed strings, addresses or upstream diagnostics to stderr.
    serde_json::from_slice(line).map_err(|_| "invalid JSON or missing, repeated or mistyped fields")
}

fn token(name: &str) -> bool {
    (1..=64).contains(&name.len())
        && name
            .bytes()
            .all(|c| c.is_ascii_alphanumeric() || matches!(c, b'_' | b'-' | b'.'))
}

fn label(text: &str) -> bool {
    text.chars().count() <= 96 && !text.chars().any(|c| {
        c.is_control() || matches!(c, '\u{061c}' | '\u{200e}'..='\u{200f}' | '\u{2028}'..='\u{202e}' | '\u{2066}'..='\u{2069}')
    })
}

fn versions(line: &[u8]) -> Check<Observation> {
    let mappings = decode::<Versions>(line)?.versions;
    if !(1..=512).contains(&mappings.len()) {
        return Err("expected 1–512 protocol mappings");
    }
    let mut ids = BTreeSet::new();
    let mut names = BTreeSet::new();
    for mapping in &mappings {
        if mapping.protocol < 0
            || !ids.insert(mapping.protocol)
            || !(1..=64).contains(&mapping.releases.len())
        {
            return Err("invalid protocol mapping or repeated wire ID");
        }
        for release in &mapping.releases {
            if !token(release) || !names.insert(release) {
                return Err("invalid or repeated release label");
            }
        }
    }
    let release_count = names.len();
    Ok(Observation::Versions {
        mappings,
        release_count,
    })
}

#[derive(Default)]
pub(super) enum State {
    #[default]
    Empty,
    Batch,
    Live {
        protocol: i32,
        sequence: u32,
        elapsed: u64,
        counters: Counters,
        positioned: bool,
    },
    Ended,
}

impl State {
    pub(super) fn is_stream(&self) -> bool {
        matches!(self, Self::Live { .. } | Self::Ended)
    }

    pub(super) fn unfinished(&self) -> bool {
        matches!(self, Self::Live { .. })
    }

    pub(super) fn parse(&mut self, line: &[u8]) -> Check<Observation> {
        if matches!(self, Self::Ended) {
            return Err("data after stream end, use a new pipe for a new connection");
        }
        let header: Header = decode(line)?;
        if header.schema_version.is_some_and(|v| v != 1) {
            return Err("unsupported input schema version");
        }
        let sequenced =
            header.sequence.is_some() || header.event.is_some() || header.terminal.is_some();
        if sequenced {
            if !header.ok
                || header.kind != "join"
                || header.schema_version != Some(1)
                || matches!(self, Self::Batch)
            {
                return Err("a live stream requires only schema 1 join events");
            }
            return self.join(line, header, true);
        }
        if !header.ok {
            if !token(&header.kind) || decode::<Failure>(line)?.error.is_empty() {
                return Err("invalid upstream failure record");
            }
            // voxel-link writes a single unsequenced error after any successful
            // interim records. It ends observation without claiming a checkpoint.
            *self = if self.unfinished() {
                Self::Ended
            } else {
                Self::Batch
            };
            return Ok(Observation::UpstreamError {
                category: header.kind,
            });
        }
        if self.unfinished() {
            return Err("missing stream markers in a live session");
        }
        *self = Self::Batch;
        match header.kind.as_str() {
            "join" => self.join(line, header, false),
            "status" => {
                let s: Status = decode(line)?;
                if !label(&s.version) {
                    return Err("invalid version label");
                }
                Ok(Observation::Status {
                    protocol: s.protocol,
                    version: s.version,
                    mapped: s.mapped,
                    players: s.players,
                    capacity: s.capacity,
                    ping_us: s.ping_us,
                    ping_ms: s.ping_us as f64 / 1000.0,
                })
            }
            "versions" => versions(line),
            _ => Err("unknown voxel-link record type"),
        }
    }

    fn join(&mut self, line: &[u8], header: Header, live: bool) -> Check<Observation> {
        let input: Join = decode(line)?;
        let totals: Counters = decode(line)?;
        if input.protocol < 0 || totals.joins == 0 {
            return Err("a session requires a protocol and at least one Play entry");
        }
        if !input.position.iter().all(|v| v.is_finite())
            || !input.rotation.iter().all(|v| v.is_finite())
        {
            return Err("non-finite position or orientation");
        }
        let (previous_us, previous, expected, prior_pose) = match self {
            Self::Live {
                protocol,
                sequence,
                elapsed,
                counters,
                positioned,
            } => {
                if *protocol != input.protocol {
                    return Err("session protocol changed");
                }
                if *sequence >= crate::MAX_LIVE_EVENTS {
                    return Err("live stream exceeds the event limit");
                }
                (*elapsed, *counters, *sequence + 1, *positioned)
            }
            _ => (0, Counters::default(), 1, false),
        };
        let (event, terminal) = if live {
            let event = header
                .event
                .filter(|value| token(value))
                .ok_or("invalid event name")?;
            let terminal = header.terminal.ok_or("missing final flag")?;
            if header.sequence != Some(expected) {
                return Err("sequence must start at one and advance by one");
            }
            (event, terminal)
        } else {
            ("snapshot".to_owned(), true)
        };
        let elapsed = input
            .session_us
            .checked_sub(previous_us)
            .ok_or("session clock decreased")?;
        let delta = totals
            .difference(previous)
            .ok_or("cumulative session counter decreased")?;
        // Teleports are cumulative across entries, but the pose is reset on
        // reconfiguration. An actual position at the origin is still valid.
        let positioned = input.joined
            && (delta.teleports > 0
                || (prior_pose && delta.joins == 0 && delta.configurations == 0));
        if live {
            *self = if terminal {
                Self::Ended
            } else {
                Self::Live {
                    protocol: input.protocol,
                    sequence: expected,
                    elapsed: input.session_us,
                    counters: totals,
                    positioned,
                }
            };
        }
        let last_pose = positioned.then_some(Pose {
            position: input.position,
            rotation: input.rotation,
        });
        Ok(Observation::Join(Box::new(Session {
            protocol: input.protocol,
            sequence: header.sequence,
            event,
            terminal,
            joined: input.joined,
            disconnected: input.disconnected,
            compression_threshold: input.compression,
            session_us: input.session_us,
            totals,
            interval: Interval::new(elapsed, delta),
            last_pose,
        })))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::MAX_LIVE_EVENTS;

    #[test]
    fn last_live_slot_and_separate_source_failure_are_bounded() {
        // Set the prior event count explicitly to keep the debug test fast.
        let mut state = State::Live {
            protocol: 775,
            sequence: MAX_LIVE_EVENTS - 1,
            elapsed: 0,
            counters: Counters::default(),
            positioned: false,
        };
        let mut sample = serde_json::json!({
            "ok":true, "schema_version":1, "sequence":MAX_LIVE_EVENTS,
            "kind":"join", "event":"keepalive", "final":false, "protocol":775,
            "joined":true, "disconnected":false, "session_us":30, "joins":1,
            "configurations":1, "keepalives":1, "teleports":0, "frames_in":5,
            "frames_out":7, "decoded_bytes":80, "position":[0,0,0], "rotation":[0,0]
        });
        assert!(state.parse(sample.to_string().as_bytes()).is_ok());
        sample["sequence"] = serde_json::json!(MAX_LIVE_EVENTS + 1);
        assert_eq!(
            state.parse(sample.to_string().as_bytes()).unwrap_err(),
            "live stream exceeds the event limit"
        );
        let failure = br#"{"ok":false,"kind":"InvalidData","error":"source budget"}"#;
        assert!(matches!(
            state.parse(failure),
            Ok(Observation::UpstreamError { .. })
        ));
        assert!(state.parse(failure).is_err());
    }
}
