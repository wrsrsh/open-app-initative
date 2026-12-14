//! Read-only, one-way telemetry from voxel-link. A callback sees one validated
//! projection at a time. There is no transport, command channel or plug-in loader.
#![forbid(unsafe_code)]

mod input;

use serde::{Deserialize, Serialize};
use std::io::{self, BufRead, Read};

/// Includes the newline when present.
pub const MAX_LINE: usize = 64 * 1024;
pub const MAX_BYTES: usize = 8 * 1024 * 1024;
pub const MAX_RECORDS: usize = 4096;
pub const ANALYSIS_VERSION: u8 = 1;

#[derive(Debug, Serialize)]
pub struct Record {
    pub analysis_version: u8,
    pub line: usize,
    #[serde(flatten)]
    pub observation: Observation,
}

#[derive(Debug, Serialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum Observation {
    Versions {
        mappings: Vec<Mapping>,
        release_count: usize,
    },
    Status {
        protocol: i32,
        version: String,
        mapped: bool,
        players: Option<u64>,
        capacity: Option<u64>,
        ping_us: u64,
        ping_ms: f64,
    },
    Join(Box<Session>),
    /// Intentionally omit the original error text. It can contain local information.
    UpstreamError {
        category: String,
    },
}

#[derive(Debug, Deserialize, Serialize)]
pub struct Mapping {
    pub protocol: i32,
    pub releases: Vec<String>,
}

#[derive(Debug, Serialize)]
pub struct Session {
    pub protocol: i32,
    pub sequence: Option<u32>,
    pub event: String,
    #[serde(rename = "final")]
    pub terminal: bool,
    pub joined: bool,
    pub disconnected: bool,
    pub compression_threshold: Option<u32>,
    pub session_us: u64,
    pub totals: Counters,
    pub interval: Interval,
    /// A zero-initialized pose before the first position update is not a measurement.
    pub last_pose: Option<Pose>,
}

#[derive(Debug, Serialize)]
pub struct Pose {
    pub position: [f64; 3],
    pub rotation: [f32; 2],
}

#[derive(Debug, Clone, Copy, Default, Deserialize, Serialize)]
pub struct Counters {
    pub frames_in: u64,
    pub frames_out: u64,
    pub decoded_bytes: u64,
    pub joins: u32,
    pub configurations: u32,
    pub keepalives: u32,
    pub teleports: u32,
}

impl Counters {
    fn difference(self, earlier: Self) -> Option<Self> {
        Some(Self {
            frames_in: self.frames_in.checked_sub(earlier.frames_in)?,
            frames_out: self.frames_out.checked_sub(earlier.frames_out)?,
            decoded_bytes: self.decoded_bytes.checked_sub(earlier.decoded_bytes)?,
            joins: self.joins.checked_sub(earlier.joins)?,
            configurations: self.configurations.checked_sub(earlier.configurations)?,
            keepalives: self.keepalives.checked_sub(earlier.keepalives)?,
            teleports: self.teleports.checked_sub(earlier.teleports)?,
        })
    }
}

#[derive(Debug, Serialize)]
pub struct Interval {
    pub elapsed_us: u64,
    pub delta: Counters,
    pub incoming_frames_per_second: Option<f64>,
    pub outgoing_frames_per_second: Option<f64>,
    /// Counts decoded inbound bodies, not compressed or on-the-wire traffic.
    pub decoded_bytes_per_second: Option<f64>,
    pub decoded_bytes_per_incoming_frame: Option<f64>,
}

impl Interval {
    fn new(elapsed_us: u64, delta: Counters) -> Self {
        let per_second =
            |n: u64| (elapsed_us != 0).then(|| n as f64 * 1_000_000.0 / elapsed_us as f64);
        Self {
            elapsed_us,
            incoming_frames_per_second: per_second(delta.frames_in),
            outgoing_frames_per_second: per_second(delta.frames_out),
            decoded_bytes_per_second: per_second(delta.decoded_bytes),
            decoded_bytes_per_incoming_frame: (delta.frames_in != 0)
                .then(|| delta.decoded_bytes as f64 / delta.frames_in as f64),
            delta,
        }
    }
}

#[derive(Debug, Default)]
pub struct Outcome {
    pub records: usize,
    pub upstream_errors: usize,
}

/// Consume one compact object per line. Independent snapshots can be batched.
/// A sequenced stream must occupy the entire input and end with a final event.
/// Earlier records may already have been delivered when an error occurs.
pub fn consume(
    mut source: impl BufRead,
    mut receive: impl FnMut(&Record) -> io::Result<()>,
) -> io::Result<Outcome> {
    let mut state = input::State::default();
    let mut result = Outcome::default();
    let mut bytes = 0usize;
    let mut line = Vec::new();
    loop {
        line.clear();
        let max = MAX_LINE.min(MAX_BYTES - bytes);
        let n = source
            .by_ref()
            .take(max as u64 + 1)
            .read_until(b'\n', &mut line)?;
        if n == 0 {
            break;
        }
        let number = result.records + 1;
        let invalid = |message: &str| {
            io::Error::new(
                io::ErrorKind::InvalidData,
                format!("line {number}: {message}"),
            )
        };
        if n > max || number > MAX_RECORDS {
            return Err(invalid("input exceeds the line, byte or record limit"));
        }
        bytes += n;
        let observation = state.parse(&line).map_err(invalid)?;
        if matches!(observation, Observation::UpstreamError { .. }) {
            result.upstream_errors += 1;
        }
        receive(&Record {
            analysis_version: ANALYSIS_VERSION,
            line: number,
            observation,
        })?;
        result.records += 1;
    }
    if result.records == 0 {
        return Err(io::Error::new(
            io::ErrorKind::UnexpectedEof,
            "expected voxel-link JSON on stdin",
        ));
    }
    if state.unfinished() {
        return Err(io::Error::new(
            io::ErrorKind::UnexpectedEof,
            "stream ended without a final snapshot",
        ));
    }
    Ok(result)
}
