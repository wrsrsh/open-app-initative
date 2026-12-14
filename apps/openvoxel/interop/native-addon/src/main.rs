#![forbid(unsafe_code)]

use std::{
    env,
    io::{self, Write},
    process::ExitCode,
};
use voxel_native_addon::{Outcome, consume};

const USAGE: &str = "\
voxel-native-addon < report.ndjson
Read compact voxel-link JSON snapshots or one sequenced session from stdin.
Write one analysis v1 object per line to stdout. No sockets or mod loading.
Exit 0 on success, 1 on upstream failure or 2 on invalid data or I/O failure.";

fn project() -> io::Result<Outcome> {
    let mut out = io::stdout().lock();
    consume(io::stdin().lock(), |record| {
        serde_json::to_writer(&mut out, record)?;
        out.write_all(b"\n")?;
        out.flush()
    })
}

fn main() -> ExitCode {
    let mut args = env::args_os().skip(1);
    if let Some(arg) = args.next() {
        if (arg == "--help" || arg == "-h") && args.next().is_none() {
            println!("{USAGE}");
            return ExitCode::SUCCESS;
        }
        eprintln!("{USAGE}");
        return ExitCode::from(2);
    }
    match project() {
        Ok(result) if result.upstream_errors > 0 => ExitCode::FAILURE,
        Ok(_) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("voxel-native-addon: {error}");
            ExitCode::from(2)
        }
    }
}
