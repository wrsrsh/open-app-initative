//! A separate Rust analyzer using just the read-only callback API.
#![forbid(unsafe_code)]

use std::io::{self, Write};
use voxel_native_addon::{Observation, consume};

fn main() -> io::Result<()> {
    let mut out = io::stdout().lock();
    let result = consume(io::stdin().lock(), |record| {
        if let Observation::Join(sample) = &record.observation {
            let window = &sample.interval;
            writeln!(
                out,
                "protocol {} | {} us | {} in / {} out | {} decoded bytes | {} keepalives | disconnected={}",
                sample.protocol,
                window.elapsed_us,
                window.delta.frames_in,
                window.delta.frames_out,
                window.delta.decoded_bytes,
                window.delta.keepalives,
                sample.disconnected
            )?;
            out.flush()?;
        }
        Ok(())
    })?;
    if result.upstream_errors > 0 {
        return Err(io::Error::other("voxel-link reported an error"));
    }
    Ok(())
}
