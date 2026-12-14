#![forbid(unsafe_code)]

mod capability;
mod input;
mod plan;
mod predicate;
mod text;

use std::ffi::OsString;
use std::fs::OpenOptions;
use std::io::{self, BufWriter, Read, Write};
use std::path::{Path, PathBuf};
use std::process::ExitCode;

const USAGE: &str = "\
Usage: voxel-mod-plan [--json] [--output FILE] [--] [REPORT.json ...]
Read voxel-mod-report v1 JSON. With no file or a single dash, read stdin.
Up to 16 archives in total across all reports, at most 8 MiB of JSON.
No archive is opened. Findings describe supplied declarations only.
A complete plan exits 0 even when ports are blocked. Invalid reports exit 1.
Usage and output errors exit 2. Output files must be new.";

const MAX_BYTES: usize = 8 * 1024 * 1024;

#[derive(Default)]
struct Args {
    reports: Vec<PathBuf>,
    output: Option<PathBuf>,
    json: bool,
}

fn options(mut args: impl Iterator<Item = OsString>) -> Result<Option<Args>, ()> {
    let mut opts = Args::default();
    let mut positional = false;
    let mut stdin = false;
    while let Some(arg) = args.next() {
        if !positional {
            match arg.to_str() {
                Some("--help" | "-h")
                    if opts.reports.is_empty()
                        && !opts.json
                        && opts.output.is_none()
                        && args.next().is_none() =>
                {
                    return Ok(None);
                }
                Some("--") => {
                    positional = true;
                    continue;
                }
                Some("--json") if !opts.json => {
                    opts.json = true;
                    continue;
                }
                Some("--output") if opts.output.is_none() => {
                    let path = args.next().ok_or(())?;
                    if path.is_empty() || path.as_encoded_bytes().starts_with(b"-") {
                        return Err(());
                    }
                    opts.output = Some(path.into());
                    continue;
                }
                _ if arg != "-" && arg.as_encoded_bytes().starts_with(b"-") => return Err(()),
                _ => {}
            }
        }
        if arg.is_empty() || (arg == "-" && stdin) || opts.reports.len() == input::MAX_INPUTS {
            return Err(());
        }
        stdin |= arg == "-";
        opts.reports.push(arg.into());
    }
    if opts.reports.is_empty() {
        opts.reports.push("-".into());
    }
    Ok(Some(opts))
}

fn report_file(path: &Path) -> io::Result<std::fs::File> {
    if !path.symlink_metadata()?.is_file() {
        return Err(io::Error::other("expected a regular report file"));
    }
    let mut open = OpenOptions::new();
    open.read(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::OpenOptionsExt;
        open.custom_flags(libc::O_NOFOLLOW | libc::O_NONBLOCK);
    }
    let file = open.open(path)?;
    if !file.metadata()?.is_file() {
        return Err(io::Error::other("expected a regular report file"));
    }
    Ok(file)
}

fn load(source: &Path, budget: &mut usize) -> Result<Vec<input::Archive>, &'static str> {
    let reader: Box<dyn Read> = if source == Path::new("-") {
        Box::new(io::stdin().lock())
    } else {
        Box::new(report_file(source).map_err(|_| "cannot open a regular JSON report")?)
    };
    let mut bytes = Vec::new();
    reader
        .take((*budget + 1) as u64)
        .read_to_end(&mut bytes)
        .map_err(|_| "cannot read JSON report")?;
    *budget = budget
        .checked_sub(bytes.len())
        .ok_or("8 MiB total input limit exceeded")?;
    input::parse(&bytes)
}

fn emit(plan: &plan::Plan<'_>, args: &Args) -> io::Result<()> {
    let sink: Box<dyn Write> = if let Some(path) = &args.output {
        let mut open = OpenOptions::new();
        open.create_new(true).write(true);
        #[cfg(unix)]
        {
            use std::os::unix::fs::OpenOptionsExt;
            open.mode(0o600);
        }
        Box::new(open.open(path)?)
    } else {
        Box::new(io::stdout().lock())
    };
    let mut out = BufWriter::new(sink);
    if args.json {
        serde_json::to_writer(&mut out, plan)?;
        writeln!(out)?;
    } else {
        text::write(plan, &mut out)?;
    }
    out.flush()
}

fn main() -> ExitCode {
    let options = match options(std::env::args_os().skip(1)) {
        Ok(Some(options)) => options,
        Ok(None) => {
            println!("{USAGE}");
            return ExitCode::SUCCESS;
        }
        Err(()) => {
            eprintln!("{USAGE}");
            return ExitCode::from(2);
        }
    };
    let mut budget = MAX_BYTES;
    let mut inputs = Vec::new();
    for (n, path) in options.reports.iter().enumerate() {
        match load(path, &mut budget) {
            Ok(items) if inputs.len() + items.len() <= input::MAX_INPUTS => {
                for (i, archive) in items.into_iter().enumerate() {
                    inputs.push(input::Record {
                        source: n + 1,
                        archive: i + 1,
                        item: archive,
                    });
                }
            }
            Ok(_) => {
                eprintln!("At most 16 inputs across all reports.");
                return ExitCode::FAILURE;
            }
            Err(message) => {
                eprintln!("Report {} rejected. {message}", n + 1);
                return ExitCode::FAILURE;
            }
        }
    }
    let plan = plan::build(&inputs);
    if emit(&plan, &options).is_err() {
        eprintln!("Cannot write the plan. Use a new output file and check permissions.");
        return ExitCode::from(2);
    }
    ExitCode::SUCCESS
}
