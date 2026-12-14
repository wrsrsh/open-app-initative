#![forbid(unsafe_code)]

mod archive;
mod fabric;
mod jar;
mod json;
mod report;

use std::env;
use std::ffi::OsString;
use std::fs::OpenOptions;
use std::io::{self, BufWriter, Write};
use std::path::PathBuf;
use std::process::ExitCode;

const USAGE: &str = "\
Usage: voxel-mod-report [--json] [--output FILE] [--] ARCHIVE...
Inspect up to 16 local JAR or ZIP files using bounded metadata only.
Reports go to stdout unless a new output file is requested.
No archive is extracted, no code is run and no server is contacted.
Exit 0 means inspected, 1 means some input was rejected, 2 means usage or output error.
A successful inspection does not imply that the mod can run.";

const MAX_INPUTS: usize = 16;

type Check<T> = Result<T, Problem>;

#[derive(Debug)]
struct Problem {
    code: &'static str,
    message: String,
}

impl Problem {
    fn invalid(message: impl Into<String>) -> Self {
        Self {
            code: "invalid",
            message: message.into(),
        }
    }

    fn ambiguous(message: impl Into<String>) -> Self {
        Self {
            code: "ambiguous",
            message: message.into(),
        }
    }

    fn limit(message: impl Into<String>) -> Self {
        Self {
            code: "limit_exceeded",
            message: message.into(),
        }
    }

    fn unsupported(message: impl Into<String>) -> Self {
        Self {
            code: "unsupported_format",
            message: message.into(),
        }
    }
}

impl From<io::Error> for Problem {
    fn from(error: io::Error) -> Self {
        Self {
            code: "read_error",
            message: error.to_string(),
        }
    }
}

struct Options {
    paths: Vec<PathBuf>,
    json: bool,
    output: Option<PathBuf>,
}

fn parse(args: impl Iterator<Item = OsString>) -> Result<Option<Options>, &'static str> {
    let mut opts = Options {
        paths: Vec::new(),
        json: false,
        output: None,
    };
    let mut files_only = false;
    let mut args = args;
    while let Some(arg) = args.next() {
        if !files_only {
            match arg.to_str() {
                Some("-h" | "--help") => return Ok(None),
                Some("--") => {
                    files_only = true;
                    continue;
                }
                Some("--json") => {
                    opts.json = true;
                    continue;
                }
                Some("-o" | "--output") => {
                    if opts.output.is_some() {
                        return Err("Supply only one output path.");
                    }
                    let name = args.next().ok_or("Missing output path.")?;
                    if name.is_empty() || name.as_encoded_bytes().starts_with(b"-") {
                        return Err(
                            "Use a file path after --output. Prefix a leading dash with ./",
                        );
                    }
                    opts.output = Some(PathBuf::from(name));
                    continue;
                }
                _ if arg.as_encoded_bytes().starts_with(b"-") => {
                    return Err("Unknown option. Place -- before filenames beginning with a dash.");
                }
                _ => {}
            }
        }
        if opts.paths.len() == MAX_INPUTS {
            return Err("Too many inputs. Supply at most 16 at a time.");
        }
        opts.paths.push(PathBuf::from(arg));
    }
    if opts.paths.is_empty() {
        return Err("Supply at least one local archive.");
    }
    Ok(Some(opts))
}

fn emit(opts: &Options, batch: &report::Batch) -> io::Result<()> {
    let sink: Box<dyn Write> = if let Some(path) = &opts.output {
        let mut options = OpenOptions::new();
        options.write(true).create_new(true);
        #[cfg(unix)]
        {
            use std::os::unix::fs::OpenOptionsExt;
            options.mode(0o600);
        }
        Box::new(options.open(path)?)
    } else {
        Box::new(io::stdout().lock())
    };
    let mut out = BufWriter::new(sink);
    if opts.json {
        serde_json::to_writer_pretty(&mut out, batch)?;
        writeln!(out)?;
    } else {
        batch.write_text(&mut out)?;
    }
    out.flush()
}

fn main() -> ExitCode {
    let opts = match parse(env::args_os().skip(1)) {
        Ok(Some(opts)) => opts,
        Ok(None) => {
            println!("{USAGE}");
            return ExitCode::SUCCESS;
        }
        Err(reason) => {
            eprintln!("{reason}\n{USAGE}");
            return ExitCode::from(2);
        }
    };
    let batch = report::Batch::inspect(&opts.paths);
    if let Err(error) = emit(&opts, &batch) {
        eprintln!("Could not write the report. Existing files are never overwritten. {error}");
        return ExitCode::from(2);
    }
    if batch.has_rejections() {
        ExitCode::FAILURE
    } else {
        ExitCode::SUCCESS
    }
}
