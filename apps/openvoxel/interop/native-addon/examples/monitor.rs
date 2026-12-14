//! Read-only terminal view over validated voxel-link observations.
#![forbid(unsafe_code)]

use std::collections::VecDeque;
use std::io::{self, BufRead, Write};
use voxel_native_addon::{Observation, Outcome, Session, consume};

const HISTORY: usize = 24;

#[derive(Clone, Copy)]
pub struct Display {
    terminal: bool,
    ansi: bool,
    width: usize,
}

impl Display {
    pub fn new(terminal: bool, no_color: bool, columns: Option<usize>) -> Self {
        Self {
            terminal,
            ansi: terminal && !no_color,
            // Leave the final column unused to prevent an automatic line wrap.
            width: columns.unwrap_or(48).clamp(8, 160) - 1,
        }
    }
}

fn token(value: &str) -> &str {
    if !value.is_empty()
        && value.len() <= 32
        && value
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'.' | b'_' | b'-'))
    {
        value
    } else {
        "unlisted"
    }
}

fn count(n: Option<u64>) -> String {
    n.map_or_else(|| "?".to_owned(), |v| v.to_string())
}

fn rate(value: Option<f64>) -> String {
    match value {
        None => "n/a".into(),
        Some(x) if x >= 1_000_000_000.0 || (x > 0.0 && x < 0.05) => format!("{x:.2e}"),
        Some(x) => format!("{x:.1}"),
    }
}

fn activity(rate: Option<f64>) -> char {
    match rate {
        None => '?',
        Some(0.0) => '.',
        Some(x) if x < 5.0 => ':',
        Some(x) if x < 25.0 => '-',
        Some(x) if x < 100.0 => '=',
        Some(x) if x < 500.0 => '+',
        Some(x) if x < 2_000.0 => '*',
        Some(x) if x < 8_000.0 => '#',
        Some(_) => '@',
    }
}

fn session_lines(snapshot: &Session) -> Vec<String> {
    let phase = if snapshot.disconnected {
        "disconnected"
    } else if !snapshot.joined {
        "configuration"
    } else {
        "play"
    };
    let input = &snapshot.totals;
    let window = &snapshot.interval;
    let seconds = snapshot.session_us / 1_000_000;
    let micros = snapshot.session_us % 1_000_000;
    let source = snapshot
        .sequence
        .map_or_else(|| "snapshot".to_owned(), |n| format!("#{n}"));
    let mut lines = vec![
        format!(
            "LINK p={} entry={} {source} phase={phase}",
            snapshot.protocol, input.joins
        ),
        format!(
            "t={seconds}.{micros:06}s event={} final={} dt={}us",
            token(&snapshot.event),
            snapshot.terminal,
            window.elapsed_us
        ),
        format!(
            "frames={}/{} keepalives={} positions={} configs={}",
            input.frames_in,
            input.frames_out,
            input.keepalives,
            input.teleports,
            input.configurations
        ),
        format!(
            "RX/s={} TX/s={} decoded_B/s={}",
            rate(window.incoming_frames_per_second),
            rate(window.outgoing_frames_per_second),
            rate(window.decoded_bytes_per_second)
        ),
    ];
    if let Some(value) = snapshot.compression_threshold {
        lines[1].push_str(&format!(" compression={value}B"));
    }
    lines
}

// Only fixed labels, validated ASCII tokens and Rust-formatted numbers reach
// this function. A long counter can wrap without losing significant digits.
fn wrap(line: &str, width: usize, rows: &mut Vec<String>) {
    let mut row = String::new();
    for mut word in line.split_ascii_whitespace() {
        if !row.is_empty() && row.len() + 1 + word.len() > width {
            rows.push(std::mem::take(&mut row));
        }
        while word.len() > width {
            rows.push(word[..width].to_owned());
            word = &word[width..];
        }
        if !row.is_empty() {
            row.push(' ');
        }
        row.push_str(word);
    }
    if !row.is_empty() {
        rows.push(row);
    }
}

struct View {
    display: Display,
    previous_rows: usize,
    last_live: Option<u32>,
    history: VecDeque<char>,
}

impl View {
    fn render(&mut self, input: &Observation, out: &mut impl Write) -> io::Result<()> {
        let mut updating = false;
        let lines = match input {
            Observation::Status {
                protocol,
                version,
                mapped,
                players,
                capacity,
                ping_us,
                ..
            } => vec![
                format!(
                    "STATUS p={protocol} version={} mapped={mapped}",
                    token(version)
                ),
                format!(
                    "players={}/{} ping={}.{:03}ms",
                    count(*players),
                    count(*capacity),
                    ping_us / 1000,
                    ping_us % 1000
                ),
            ],
            Observation::Versions {
                mappings,
                release_count,
            } => vec![format!(
                "VERSIONS protocols={} releases={release_count}",
                mappings.len()
            )],
            Observation::UpstreamError { category } => {
                // Keep the last measured block on screen. The failure itself
                // has no counters and is never a successful final event.
                self.previous_rows = 0;
                let after = self
                    .last_live
                    .take()
                    .map_or_else(String::new, |n| format!(" after=#{n}"));
                vec![format!("SOURCE ERROR category={}{after}", token(category))]
            }
            Observation::Join(session) => {
                if matches!(session.sequence, None | Some(1)) {
                    self.history.clear();
                }
                if self.history.len() == HISTORY {
                    self.history.pop_front();
                }
                self.history
                    .push_back(activity(session.interval.incoming_frames_per_second));
                updating = session.sequence.is_some() && !session.terminal;
                self.last_live = session.sequence;
                session_lines(session)
            }
        };
        if !self.display.terminal {
            writeln!(out, "{}", lines.join(" | "))?;
            return out.flush();
        }

        let width = self.display.width;
        let mut rows = Vec::new();
        for line in lines {
            wrap(&line, width, &mut rows);
        }
        if matches!(input, Observation::Join(_)) {
            let capacity = HISTORY.min(width - 5);
            let graph: String = self
                .history
                .iter()
                .skip(self.history.len().saturating_sub(capacity))
                .collect();
            rows.push(format!("RX [{graph:>capacity$}]"));
        }

        if self.display.ansi {
            // Only redraw our previous live block. No screen reset, alternate
            // buffer or hidden cursor can be left behind on an interruption.
            if self.previous_rows > 0 {
                write!(out, "\x1b[{}A", self.previous_rows)?;
            }
            for (index, row) in rows.iter().enumerate() {
                write!(out, "\r\x1b[2K")?;
                if index == 0 {
                    writeln!(out, "\x1b[1;36m{row}\x1b[0m")?;
                } else {
                    writeln!(out, "{row}")?;
                }
            }
            let stale = self.previous_rows.saturating_sub(rows.len());
            for _ in 0..stale {
                writeln!(out, "\r\x1b[2K")?;
            }
            if stale != 0 {
                write!(out, "\x1b[{stale}A")?;
            }
            self.previous_rows = if updating { rows.len() } else { 0 };
        } else {
            for row in rows {
                writeln!(out, "{row}")?;
            }
        }
        out.flush()
    }
}

pub fn monitor(
    input: impl BufRead,
    mut output: impl Write,
    display: Display,
) -> io::Result<Outcome> {
    let mut view = View {
        display,
        previous_rows: 0,
        last_live: None,
        history: VecDeque::with_capacity(HISTORY),
    };
    consume(input, |line| view.render(&line.observation, &mut output))
}

pub fn diagnostic(error: &io::Error) -> String {
    // Only the observer can construct this type. Arbitrary I/O errors might
    // contain local paths, control characters or input bytes.
    match error
        .get_ref()
        .and_then(|cause| cause.downcast_ref::<voxel_native_addon::InputError>())
    {
        Some(detail) => detail.to_string(),
        None => "input or output failure".to_owned(),
    }
}

#[cfg(not(test))]
fn main() -> std::process::ExitCode {
    use std::env;
    use std::io::IsTerminal;
    use std::process::ExitCode;
    const USAGE: &str = "Usage: monitor [--plain] [--columns 8..160] < session.ndjson";
    let mut plain = false;
    let mut columns = env::var("COLUMNS")
        .ok()
        .and_then(|s| s.parse::<usize>().ok());
    let mut args = env::args_os().skip(1);
    while let Some(arg) = args.next() {
        if arg == "--help" || arg == "-h" {
            println!("{USAGE}");
            println!(
                "Show voxel-link JSON activity. Pipes always receive one plain line per record."
            );
            return ExitCode::SUCCESS;
        }
        if arg == "--plain" {
            plain = true;
            continue;
        }
        if arg == "--columns" {
            columns = args.next().and_then(|v| v.to_str()?.parse().ok());
            if matches!(columns, Some(8..=160)) {
                continue;
            }
        }
        eprintln!("{USAGE}");
        return ExitCode::from(2);
    }
    let stdout = io::stdout();
    let terminal = stdout.is_terminal() && !plain;
    let no_color = env::var_os("NO_COLOR").is_some() || env::var("TERM").is_ok_and(|s| s == "dumb");
    let display = Display::new(terminal, no_color, columns);
    match monitor(io::stdin().lock(), stdout.lock(), display) {
        Ok(report) if report.upstream_errors > 0 => ExitCode::FAILURE,
        Ok(_) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("monitor: {}", diagnostic(&error));
            ExitCode::from(2)
        }
    }
}
