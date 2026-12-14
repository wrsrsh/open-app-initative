//! Deterministic CPU benchmark. Loopback timing is measured by the separate
//! server harness. This example never opens a socket.
#![forbid(unsafe_code)]
use serde_json::{Value, json};
use std::{hint::black_box, io, time::Instant};
use voxel_link::wire::{Decoder, Encoder};

struct Trial {
    name: &'static str,
    bytes: usize,
    frames: usize,
    threshold: Option<usize>,
    compressible: bool,
}

const CASES: &[Trial] = &[
    Trial {
        name: "control",
        bytes: 8,
        frames: 1_000_000,
        threshold: None,
        compressible: false,
    },
    Trial {
        name: "position",
        bytes: 33,
        frames: 1_000_000,
        threshold: Some(256),
        compressible: false,
    },
    Trial {
        name: "plain_4k",
        bytes: 4096,
        frames: 100_000,
        threshold: None,
        compressible: false,
    },
    Trial {
        name: "zlib_4k_pattern",
        bytes: 4096,
        frames: 10_000,
        threshold: Some(256),
        compressible: true,
    },
    Trial {
        name: "zlib_4k_entropy",
        bytes: 4096,
        frames: 3000,
        threshold: Some(256),
        compressible: false,
    },
    Trial {
        name: "zlib_64k_pattern",
        bytes: 65_536,
        frames: 1600,
        threshold: Some(256),
        compressible: true,
    },
];

fn bodies(size: usize, compressible: bool) -> Vec<Vec<u8>> {
    let mut state = 0x75a92e13_u32;
    (0..32)
        .map(|i| {
            (0..size)
                .map(|index| {
                    state ^= state << 13;
                    state ^= state >> 17;
                    state ^= state << 5;
                    if compressible && index % 64 != 0 {
                        ((index / 64 + i) % 11) as u8
                    } else {
                        state as u8
                    }
                })
                .collect()
        })
        .collect()
}

fn measure(op: &str, n: usize, mut f: impl FnMut(usize) -> usize) -> Value {
    let mut sum = 0_usize;
    for i in 0..1024 {
        sum = sum.wrapping_add(f(i));
    }
    black_box(sum);
    let start = Instant::now();
    let mut amount = 0_usize;
    for i in 0..n {
        amount = amount.wrapping_add(f(i));
    }
    let ns = start.elapsed().as_nanos().max(1) as u64;
    black_box(amount);
    // Timed singly in a *separate* sample so the two clock calls do not
    // distort the bulk rate. Do not subtract clock overhead from the tails.
    let mut latency = Vec::with_capacity(2048);
    for i in 0..2048 {
        let t = Instant::now();
        black_box(f(i));
        latency.push(t.elapsed().as_nanos() as u64);
    }
    latency.sort_unstable();
    json!({"op":op,"count":n,"elapsed_ns":ns,"frames_per_second":n as u64*1_000_000_000/ns,
           "timed_individually":latency.len(),"p50_ns":latency[1023],"p95_ns":latency[1945],"p99_ns":latency[2027]})
}

fn trial(case: &Trial) -> io::Result<Value> {
    let corpus = bodies(case.bytes, case.compressible);
    let mut tx = Encoder::default();
    let mut rx = Decoder::default();
    let mut frames = vec![];
    for b in &corpus {
        let packet = tx.encode(0x12, b, case.threshold)?;
        let mut input = packet;
        let frame = rx.read(&mut input, case.threshold)?;
        assert_eq!(frame.id, 0x12);
        assert_eq!(frame.data, b);
        assert!(input.is_empty());
        frames.push(packet.to_vec());
    }
    let encode = measure("encode", case.frames, |i| {
        let buf = tx
            .encode(0x12, black_box(&corpus[i % 32]), case.threshold)
            .expect("valid outbound packet");
        black_box(buf).len()
    });
    let decode = measure("decode", case.frames, |i| {
        let mut buf = black_box(&frames[i % 32][..]);
        let result = rx
            .read(&mut buf, case.threshold)
            .expect("valid inbound frame");
        black_box(result.data).len()
    });
    let total: usize = frames.iter().map(Vec::len).sum();
    Ok(
        json!({"case":case.name,"payload_bytes":case.bytes,"corpus_frames":frames.len(),"wire_bytes":total,
              "compression_threshold":case.threshold,"results":[encode,decode]}),
    )
}

fn main() -> io::Result<()> {
    if cfg!(debug_assertions) {
        return Err(io::Error::other("compile with --release"));
    }
    let measurements = CASES.iter().map(trial).collect::<io::Result<Vec<_>>>()?;
    println!(
        "{}",
        json!({"scope":"in-memory codec only","samples":measurements})
    );
    Ok(())
}
