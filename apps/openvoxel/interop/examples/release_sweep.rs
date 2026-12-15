//! Standalone offline release sweep. Never link the client implementation here.
#![forbid(unsafe_code)]

#[path = "release_sweep/catalog.rs"]
mod catalog;
#[path = "../tests/fixtures/entries.rs"]
mod entries;
#[path = "release_sweep/framed.rs"]
mod framed;
#[path = "release_sweep/legacy.rs"]
mod legacy;
#[path = "release_sweep/tcp.rs"]
mod tcp;

use catalog::{Release, releases};
use serde_json::{Value, json};
use std::{
    env,
    fs::File,
    io::{self, Read},
    net::{IpAddr, Ipv4Addr, Ipv6Addr},
    path::Path,
    process::{Child, Command, ExitCode, Stdio},
    thread,
    time::{Duration, Instant},
};
use tcp::Listener;

const HOSTS: [IpAddr; 2] = [
    IpAddr::V4(Ipv4Addr::LOCALHOST),
    IpAddr::V6(Ipv6Addr::LOCALHOST),
];
const LIMIT: u64 = 8192;
const TIMEOUT_MS: u64 = 2000;
const USAGE: &str = "release_sweep CLIENT SHA256 (--all | RELEASE) [--json]";

fn invalid(reason: &'static str) -> io::Error {
    io::Error::new(io::ErrorKind::InvalidData, reason)
}

fn check(condition: bool, reason: &'static str) -> io::Result<()> {
    if condition {
        Ok(())
    } else {
        Err(invalid(reason))
    }
}

fn verify(path: &Path, digest: &str) -> io::Result<()> {
    check(
        digest.len() == 64
            && digest
                .bytes()
                .all(|b| b.is_ascii_digit() || matches!(b, b'a'..=b'f')),
        "expected a lowercase SHA-256",
    )?;
    check(path.is_file(), "expected a local executable")?;
    // Hash from stdin. A path can contain whitespace or start with a dash.
    let result = Command::new("/usr/bin/sha256sum")
        .env_clear()
        .stdin(File::open(path)?)
        .output()?;
    check(
        result.status.success() && result.stdout == format!("{digest}  -\n").as_bytes(),
        "client SHA-256 mismatch",
    )
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Action {
    Status,
    Direct,
    Refusal,
    Auto,
}

impl Release {
    fn stage(self) -> &'static str {
        match (self.play, self.number) {
            (Some(_), _) => "play",
            (None, ..=29) => "offline_login",
            _ => "first_reply",
        }
    }

    fn operation(self, action: Action) -> &'static str {
        match (self.play, action) {
            (Some(_), Action::Status) => "status",
            (Some(_), _) => "join",
            (None, Action::Status) => "legacy-status",
            _ if self.number <= 29 => "legacy-login",
            _ => "legacy-greeting",
        }
    }
}

fn script(
    server: &mut Listener,
    child: &mut Child,
    deadline: Instant,
    release: Release,
    action: Action,
) -> io::Result<Vec<Value>> {
    if action == Action::Auto {
        let mut status = server.accept(child, deadline)?;
        framed::status(&mut status, release, true)?;
        status.eof()?;
    }
    let mut link = server.accept(child, deadline)?;
    let rows = if release.play.is_some() {
        framed::exercise(&mut link, release, action)?
    } else {
        vec![legacy::exercise(&mut link, release, action)?]
    };
    link.eof()?;
    Ok(rows)
}

fn compare(raw: &[u8], expected: &[Value]) -> io::Result<()> {
    check(
        !raw.is_empty() && raw.len() <= LIMIT as usize && raw.ends_with(b"\n"),
        "missing or oversized JSON output",
    )?;
    let mut lines = raw[..raw.len() - 1].split(|&b| b == b'\n');
    let mut previous = 0;
    for wanted in expected {
        let line = lines.next().ok_or_else(|| invalid("missing JSON record"))?;
        let mut doc: Value = serde_json::from_slice(line).map_err(|_| invalid("invalid JSON"))?;
        // Pin compact canonical output too. Parsing alone loses duplicate keys.
        check(
            serde_json::to_vec(&doc)? == line,
            "noncanonical JSON output",
        )?;
        let clock = match wanted["kind"].as_str() {
            Some("status") => Some("ping_us"),
            Some("legacy-status") => Some("status_us"),
            Some("legacy-greeting") => Some("elapsed_us"),
            Some("legacy-login") => Some("login_us"),
            Some("join") => Some("session_us"),
            _ => None,
        };
        if let Some(clock) = clock {
            let value = doc
                .as_object_mut()
                .and_then(|o| o.remove(clock))
                .and_then(|t| t.as_u64())
                .ok_or_else(|| invalid("missing duration"))?;
            check(
                (previous..=TIMEOUT_MS * 1000).contains(&value),
                "invalid elapsed time",
            )?;
            previous = value;
        }
        check(&doc == wanted, "result differs from peer receipt")?;
    }
    check(lines.next().is_none(), "unexpected trailing record")
}

#[derive(Default)]
struct Counts {
    checks: usize,
    connections: usize,
    entries: usize,
    positions: usize,
    echoes: usize,
    early: usize,
    stops: usize,
}

impl Counts {
    // Count only complete exchanges after the wire, EOF, process and JSON checks.
    fn record(&mut self, connections: usize, rows: &[Value]) {
        self.checks += 1;
        self.connections += connections;
        for row in rows {
            match row["kind"].as_str() {
                Some("join") => match row["event"].as_str() {
                    Some("join") => self.entries += 1,
                    Some("position") => self.positions += 1,
                    Some("keepalive") => self.echoes += 1,
                    _ => {}
                },
                Some("legacy-login") if row["keepalives"] == 1 => self.early += 1,
                Some("legacy-greeting") if row["reply"] == "challenge" => self.stops += 1,
                Some("PermissionDenied" | "Unsupported") => self.stops += 1,
                _ => {}
            }
        }
    }
}

fn exercise(
    client: &Path,
    host: IpAddr,
    release: Release,
    action: Action,
    counts: &mut Counts,
) -> io::Result<()> {
    let mut server = Listener::bind(host)?;
    let addr = server.addr;
    let operation = release.operation(action);
    let mut cmd = Command::new(client);
    cmd.env_clear()
        .env("LC_ALL", "C")
        .arg(operation)
        .arg(addr.to_string())
        .arg("--protocol")
        .arg(if action == Action::Auto {
            "auto"
        } else {
            release.label
        })
        .arg("--timeout-ms")
        .arg(TIMEOUT_MS.to_string());
    if operation == "join" && action != Action::Refusal {
        cmd.args(["--until", "disconnect", "--stream"]);
    } else {
        cmd.arg("--json");
    }
    let deadline = Instant::now() + Duration::from_secs(5);
    let mut child = cmd
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()?;
    let result = (|| {
        let rows = script(&mut server, &mut child, deadline, release, action)?;
        let exit = loop {
            tcp::remaining(deadline)?;
            if let Some(exit) = child.try_wait()? {
                break exit;
            }
            thread::sleep(Duration::from_micros(250));
        };
        server.check_done()?;
        check(
            exit.code() == Some(i32::from(rows[0]["ok"] == false)),
            "unexpected exit status",
        )?;
        check(
            child.stderr.take().unwrap().read(&mut [0])? == 0,
            "unexpected client diagnostic",
        )?;
        let mut raw = Vec::new();
        child
            .stdout
            .take()
            .unwrap()
            .take(LIMIT + 1)
            .read_to_end(&mut raw)?;
        compare(&raw, &rows)?;
        counts.record(server.accepted, &rows);
        Ok(())
    })();
    if result.is_err() {
        let _ = child.kill();
        let _ = child.wait();
    }
    result
}

fn sweep(client: &Path, pin: &str, selector: &str) -> io::Result<Value> {
    let selected: Vec<_> = releases()
        .filter(|r| selector == "--all" || r.label == selector)
        .collect();
    check(
        !selected.is_empty(),
        "choose an exact release name or --all",
    )?;
    verify(client, pin)?;
    let mut results = vec![];
    let mut counts = Counts::default();
    for release in selected {
        let start = counts.checks;
        for host in HOSTS {
            for action in [
                Action::Status,
                Action::Direct,
                Action::Refusal,
                Action::Auto,
            ] {
                if action == Action::Auto && release.play.is_none() {
                    continue;
                }
                exercise(client, host, release, action, &mut counts).map_err(|e| {
                    io::Error::new(
                        e.kind(),
                        format!(
                            "{} p{} {host} {action:?} failed ({e})",
                            release.label, release.number
                        ),
                    )
                })?;
            }
        }
        let completed = counts.checks - start;
        results.push(json!({"release":release.label,"protocol":release.number,
            "stage":release.stage(),"checks":completed}));
    }
    verify(client, pin)?;
    let count = |stage| results.iter().filter(|row| row["stage"] == stage).count();
    let play = count("play");
    let early = count("offline_login");
    let first = count("first_reply");
    Ok(
        json!({"kind":"voxel-link-sweep","schema_version":1,"client_sha256":pin,"ok":true,
        "synthetic":true,"hosts":HOSTS,"checks":counts.checks,"connections":counts.connections,
        "names":results.len(),"stages":{"play":play,"offline_login":early,"first_reply":first},
        "play_entries":counts.entries,"position_replies":counts.positions,"play_echoes":counts.echoes,
        "early_echoes":counts.early,"authentication_stops":counts.stops,"releases":results}),
    )
}

fn run() -> io::Result<()> {
    let args: Vec<_> = env::args_os().skip(1).collect();
    if args.len() == 1 && args[0] == "--help" {
        println!("{USAGE}");
        return Ok(());
    }
    check(
        args.len() == 3 || (args.len() == 4 && args[3] == "--json"),
        USAGE,
    )?;
    let pin = args[1].to_str().ok_or_else(|| invalid(USAGE))?;
    let selector = args[2].to_str().ok_or_else(|| invalid(USAGE))?;
    let result = sweep(Path::new(&args[0]).canonicalize()?.as_path(), pin, selector)?;
    if args.len() == 4 {
        println!("{result}");
    } else {
        if result["names"] == 1 {
            let row = &result["releases"][0];
            let stage = match row["stage"].as_str() {
                Some("play") => "Play entry",
                Some("offline_login") => "offline login",
                _ => "first reply only",
            };
            println!(
                "PASS   {selector} (protocol {}) reached {stage} in {} checks on IPv4 and IPv6 loopback.",
                row["protocol"], result["checks"]
            );
        } else {
            let stages = &result["stages"];
            println!(
                "PASS   {} checks across {} release names on IPv4 and IPv6 loopback",
                result["checks"], result["names"]
            );
            println!(
                "{} names reached Play entry, {} reached offline login, {} stopped at the first reply.",
                stages["play"], stages["offline_login"], stages["first_reply"]
            );
        }
        println!(
            "Matched {} position replies, {} Play echoes and {} early echoes.",
            result["position_replies"], result["play_echoes"], result["early_echoes"]
        );
        println!(
            "{} authentication stops, zero responses. All peers were synthetic.",
            result["authentication_stops"]
        );
        println!("Client SHA-256   {pin}");
    }
    Ok(())
}

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(e) => {
            eprintln!("Release sweep stopped. {e}");
            ExitCode::FAILURE
        }
    }
}

// Only the tests compare the independent roster to the implementation.
#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::BTreeSet;
    use voxel_link::{legacy as client_legacy, versions};

    #[test]
    fn independent_roster_matches_every_named_release_and_direction() {
        let mut names = BTreeSet::new();
        let mut seen = [0; 3];
        for release in releases() {
            assert!(names.insert(release.label));
            if let Some(ids) = release.play {
                let p = versions::by_version(release.label).unwrap();
                assert_eq!(release.number, p.number);
                assert_eq!(
                    ids.map(i32::from),
                    [
                        p.join,
                        p.position,
                        p.keep_alive,
                        p.disconnect,
                        p.teleport_confirm.unwrap_or(p.move_position_look),
                        p.send_keep_alive,
                        // Newer peers receive preferences in Configuration.
                        if p.number < 764 { p.settings } else { 255 },
                        p.player_loaded.unwrap_or(255)
                    ]
                );
                seen[2] += 1;
            } else {
                let p = client_legacy::by_version(release.label).unwrap();
                assert_eq!(release.number, p.number);
                seen[usize::from(p.number <= 29)] += 1;
            }
        }
        assert_eq!(seen, [13, 7, 84]);
        let all: BTreeSet<_> = versions::PROTOCOLS
            .iter()
            .flat_map(|p| p.releases.iter())
            .chain(
                client_legacy::PROTOCOLS
                    .iter()
                    .flat_map(|p| p.releases.iter()),
            )
            .copied()
            .collect();
        assert_eq!(names, all);
    }

    #[test]
    fn rejects_modified_or_ambiguous_json() {
        let rows = [json!({"kind":"join","ok":true})];
        let good = "{\"kind\":\"join\",\"ok\":true,\"session_us\":10}\n";
        compare(good.as_bytes(), &rows).unwrap();
        let later = [rows[0].clone(), rows[0].clone()];
        compare(good.repeat(2).as_bytes(), &later).unwrap();
        assert!(
            compare(
                format!("{good}{}", good.replace("10", "9")).as_bytes(),
                &later
            )
            .is_err()
        );
        for bad in [
            String::new(),
            good.trim().to_string(),
            good.repeat(2),
            good.replace("10", "2000001"),
            good.replace("10", "-1"),
            good.replace("10", "true"),
            good.replace("true", "1"),
            good.replace("true", "false"),
            good.replace("true", "false,\"ok\":true"),
            good.replace("session_us", "other"),
            good.replace("true", "true,\"other\":0"),
            "x".repeat(LIMIT as usize) + "\n",
        ] {
            assert!(compare(bad.as_bytes(), &rows).is_err());
        }
    }

    #[test]
    fn no_ambiguous_selector_or_non_loopback_listener() {
        for name in ["47", "39", "auto", "1.8.x", "1.3.1 ", "--help", ""] {
            let error = sweep(Path::new("."), "", name).unwrap_err();
            assert_eq!(error.to_string(), "choose an exact release name or --all");
        }
        for ip in ["0.0.0.0", "::", "127.0.0.2", "::ffff:127.0.0.1"] {
            assert!(Listener::bind(ip.parse().unwrap()).is_err());
        }
        assert_eq!(
            tcp::remaining(Instant::now()).unwrap_err().kind(),
            io::ErrorKind::TimedOut
        );
    }

    #[test]
    fn only_complete_verified_receipts_contribute_counts() {
        let mut counts = Counts::default();
        counts.record(1, &[json!({"kind":"legacy-greeting","reply":"disconnect"})]);
        assert_eq!(counts.stops, 0);
        counts.record(1, &[json!({"kind":"legacy-greeting","reply":"challenge"})]);
        counts.record(
            2,
            &[
                json!({"kind":"join","event":"join"}),
                json!({"kind":"join","event":"position"}),
                json!({"kind":"join","event":"keepalive"}),
                json!({"kind":"join","event":"disconnect"}),
            ],
        );
        assert_eq!((counts.checks, counts.connections, counts.stops), (3, 4, 1));
        assert_eq!(
            (
                counts.entries,
                counts.positions,
                counts.echoes,
                counts.early
            ),
            (1, 1, 1, 0)
        );
    }
}
