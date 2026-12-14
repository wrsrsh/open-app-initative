#![forbid(unsafe_code)]

use serde_json::{Value, json};
use std::{env, io, net::SocketAddr, process::ExitCode, time::Duration};
use voxel_link::{
    legacy,
    session::{Report, Until, join, observe},
    transport::{DEFAULT_TIMEOUT, Endpoint, status},
    versions::{PROTOCOLS, by_number, by_version},
};

const USAGE: &str = "\
voxel-link versions [--json]
voxel-link legacy-status HOST:PORT --protocol NUMBER|RELEASE [--timeout-ms N] [--json]
voxel-link legacy-login HOST:PORT --protocol 22|23|28|29|RELEASE [--name PROFILE] [--timeout-ms N] [--json]
voxel-link status HOST:PORT [--protocol auto|NUMBER|RELEASE] [--timeout-ms N] [--json]
voxel-link join HOST:PORT [--name PROFILE] [--protocol auto|NUMBER|RELEASE]
                [--until join|keepalive|disconnect] [--timeout-ms N] [--json|--stream]

Use a numeric loopback address, e.g. 127.0.0.1:25565 or [::1]:25565.
The default join detects the protocol by status, waits for a play entry and
answers a keepalive. Authentication, transfers and game rendering are out
of scope for this isolated test client. The legacy commands have a separate
number space. Legacy login stops at the login response or the first immediate
keepalive. It never claims Play entry.
With --stream, join sends cumulative newline-delimited JSON snapshots to
stdout. Only the last successful record has final=true. Check the exit code.";

fn invalid(message: &'static str) -> io::Error {
    io::Error::new(io::ErrorKind::InvalidInput, message)
}

fn snapshot(id: i32, r: &Report) -> Value {
    json!({"ok":true,"kind":"join","protocol":id,"joined":r.joined,"entity":r.entity,
              "game_mode":r.entry.as_ref().map(|e|e.game_mode),
              "hardcore":r.entry.as_ref().map(|e|e.hardcore),
              "dimension":r.entry.as_ref().and_then(|e|e.dimension),
              "view_distance":r.entry.as_ref().and_then(|e|e.view_distance),
              "simulation_distance":r.entry.as_ref().and_then(|e|e.simulation_distance),
              "joins":r.joins,"keepalives":r.keepalives,"teleports":r.teleports,
              "position":r.position.xyz,"rotation":r.position.angles,
              "configurations":r.configurations,"disconnected":r.disconnected,"compression":r.compression,
              "frames_in":r.frames_in,"frames_out":r.frames_out,"decoded_bytes":r.decoded_bytes,
              "session_us":r.elapsed.as_micros() as u64})
}

fn line(doc: &Value) -> io::Result<()> {
    use std::io::Write;
    let mut out = io::stdout().lock();
    writeln!(out, "{doc}")?;
    out.flush()
}

fn run(args: &[String]) -> io::Result<Value> {
    let operation = args
        .first()
        .map(String::as_str)
        .ok_or_else(|| invalid("missing operation"))?;
    if operation == "versions" {
        if args[1..].iter().any(|arg| arg != "--json") {
            return Err(invalid("unexpected versions option"));
        }
        let rows: Vec<Value> = PROTOCOLS
            .iter()
            .map(|p| json!({"protocol":p.number, "releases":p.releases}))
            .collect();
        let earlier: Vec<Value> = legacy::PROTOCOLS
            .iter()
            .map(|p| {
                json!({
                "protocol":p.number,"releases":p.releases,"offline_login":matches!(p.number,22|23|28|29)
                })
            })
            .collect();
        return Ok(json!({"ok":true, "kind":"versions", "versions": rows, "legacy":earlier}));
    }
    let old = matches!(operation, "legacy-login" | "legacy-status");
    let joining = match operation {
        "status" | "legacy-status" => false,
        "join" | "legacy-login" => true,
        _ => return Err(invalid("unknown operation")),
    };
    let addr: SocketAddr = args
        .get(1)
        .ok_or_else(|| invalid("missing endpoint"))?
        .parse()
        .map_err(|_| invalid("expected a numeric loopback address and port"))?;
    let mut stream = false;
    let mut protocol = None;
    let mut name = "LabVisitor";
    let mut until = Until::KeepAlive;
    let mut timeout = DEFAULT_TIMEOUT;
    let mut options = args[2..].iter();
    let mut seen = std::collections::BTreeSet::new();
    while let Some(option) = options.next() {
        if !seen.insert(option) {
            return Err(invalid("duplicate option"));
        }
        if option == "--json" {
            continue;
        }
        if option == "--stream" && operation == "join" {
            stream = true;
            continue;
        }
        let value = options
            .next()
            .ok_or_else(|| invalid("missing option value"))?
            .as_str();
        match option.as_str() {
            "--protocol" if old => {
                let version = legacy::by_version(value)
                    .or_else(|| value.parse::<i32>().ok().and_then(legacy::by_number))
                    .ok_or_else(|| invalid("expected a mapped legacy protocol or release"))?;
                protocol = Some(version.number);
            }
            "--protocol" if value == "auto" => {}
            "--protocol" => {
                protocol = Some(if let Some(p) = by_version(value) {
                    p.number
                } else {
                    value
                        .parse::<i32>()
                        .ok()
                        .filter(|n| *n >= 0)
                        .ok_or_else(|| invalid("unknown release or protocol number"))?
                });
            }
            "--name" if joining => name = value,
            "--until" if joining && !old => {
                until = match value {
                    "join" => Until::Join,
                    "keepalive" => Until::KeepAlive,
                    "disconnect" => Until::Disconnect,
                    _ => return Err(invalid("unknown session checkpoint")),
                }
            }
            "--timeout-ms" => {
                timeout =
                    Duration::from_millis(value.parse().map_err(|_| invalid("invalid deadline"))?)
            }
            _ => return Err(invalid("unknown or misplaced option")),
        }
    }
    if stream && args.iter().any(|a| a == "--json") {
        return Err(invalid("choose either --stream or --json"));
    }
    let mut endpoint = Endpoint::local(addr, timeout)?;
    if old {
        let number =
            protocol.ok_or_else(|| invalid("choose a legacy release or protocol explicitly"))?;
        if joining {
            let result = legacy::login(addr, number, name, timeout)?;
            return Ok(
                json!({"ok":true,"kind":"legacy-login","protocol":number,"login":true,
                "entity":result.entity_id,"keepalives":u32::from(result.keep_alive.is_some()),
                "login_us":result.elapsed.as_micros() as u64}),
            );
        }
        let result = legacy::status(addr, number, timeout)?;
        return Ok(
            json!({"ok":true,"kind":"legacy-status","requested_protocol":number,
            "protocol":result.protocol,"version":result.version,"players":result.online,"capacity":result.capacity,
            "status_us":result.elapsed.as_micros() as u64}),
        );
    }
    if !joining {
        let info = status(endpoint, protocol.unwrap_or(-1))?;
        return Ok(
            json!({"ok":true, "kind":"status", "protocol":info.protocol, "version":info.version,
            "players":info.online,"capacity":info.capacity,"ping_us":info.ping.as_micros() as u64,
            "mapped":by_number(info.protocol).is_some()}),
        );
    }
    let detection = std::time::Instant::now();
    let id = if let Some(id) = protocol {
        id
    } else {
        let id = status(endpoint, -1)?.protocol;
        endpoint.timeout = timeout.saturating_sub(detection.elapsed());
        id
    };
    let version =
        by_number(id).ok_or_else(|| invalid("no verified play mapping for this protocol"))?;
    if !stream {
        return Ok(snapshot(id, &join(endpoint, version, name, until)?));
    }
    let mut sequence = 0_u32;
    let mut final_snapshot = None;
    observe(endpoint, version, name, until, |event, r, finished| {
        sequence += 1;
        let mut doc = snapshot(id, r);
        doc["schema_version"] = 1.into();
        doc["sequence"] = sequence.into();
        doc["event"] = event.label().into();
        doc["final"] = finished.into();
        if finished {
            final_snapshot = Some(doc);
            Ok(())
        } else {
            line(&doc)
        }
    })?;
    final_snapshot.ok_or_else(|| io::Error::other("session ended without the requested checkpoint"))
}

fn main() -> ExitCode {
    let argv: Vec<String> = env::args().skip(1).collect();
    if argv.is_empty() || matches!(argv[0].as_str(), "help" | "-h" | "--help") {
        println!("{USAGE}");
        return ExitCode::SUCCESS;
    }
    let compact = argv
        .iter()
        .any(|a| matches!(a.as_str(), "--stream" | "--json"));
    match run(&argv) {
        Ok(doc) => {
            if compact {
                if line(&doc).is_err() {
                    return ExitCode::FAILURE;
                }
            } else if argv[0] == "versions" {
                for p in PROTOCOLS {
                    println!("{:4}  {}", p.number, p.releases.join(", "));
                }
                println!("\nLegacy status (separate numbers, * supports offline login)");
                for p in legacy::PROTOCOLS {
                    let marker = if matches!(p.number, 22 | 23 | 28 | 29) {
                        "*"
                    } else {
                        " "
                    };
                    println!("{:4}{marker} {}", p.number, p.releases.join(", "));
                }
            } else {
                println!("{doc:#}");
            }
            ExitCode::SUCCESS
        }
        Err(e) => {
            if compact {
                let _ = line(
                    &json!({"ok":false,"kind":format!("{:?}",e.kind()),"error":e.to_string()}),
                );
            } else {
                eprintln!("voxel-link: {e}");
            }
            ExitCode::FAILURE
        }
    }
}
