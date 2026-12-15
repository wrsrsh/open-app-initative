#!/usr/bin/env python3
"""Offline release, schema and evidence reconciliation. No client or network activity."""
import argparse
from hashlib import sha1, sha256
import json
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
CRATE = HERE.parents[1]
SOURCE_LOCK = "760f8e06dd980a27b57093e59c242f267885eb7621ae54eefd022f6cfedd2eff"
LIVE_08 = "2f5dc9000c25262de7ed263f439ec140830f93738bb9ced995b1333f7f130da1"
KIT_04 = "ccd01e76044ad128e9722e907238f0320771e5452a1c8df3e4a5b2150dc81fa8"
LOOPBACK = ("127.0.0.1", "::1")
SOURCE_FILES = ("src/versions.rs", "src/legacy.rs", "docs/protocols.md", "docs/legacy.md",
                "docs/play-entry.md", "harness/schema-sources.json")
EARLY_LOGIN = {22, 23, 28, 29}
SUPPLEMENTS = {4, 108, 485, 776, 777, 778}
# Keys match the Rust structures. Values are packet names in each Play direction.
DIRECTIONS = {
    "toClient": {
        "join": "login", "keep_alive": "keep_alive", "disconnect": "kick_disconnect",
        "position": "position", "ping": "ping", "start_configuration": "start_configuration",
        "chunk_batch_finished": "chunk_batch_finished", "transfer": "transfer",
        "cookie_request": "cookie_request",
    },
    "toServer": {
        "send_keep_alive": "keep_alive", "move_position_look": "position_look",
        "settings": "settings", "teleport_confirm": "teleport_confirm", "pong": "pong",
        "acknowledge_configuration": "configuration_acknowledged",
        "chunk_batch_received": "chunk_batch_received", "player_loaded": "player_loaded",
        "cookie_response": "cookie_response",
    },
}
EXTRA = ("transfer", "cookie_request", "cookie_response")


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def digest(raw):
    return sha256(raw).hexdigest()


def pack(obj):
    return json.dumps(obj, sort_keys=True, separators=(",", ":")).encode()


def git_blob(raw):
    return sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()


def unique(items, title):
    out = {}
    for key, data in items:
        require(key not in out, f"duplicate {title}: {key}")
        out[key] = data
    return out


def read(path, expected=None):
    raw = path.read_bytes()
    if expected is not None:
        require(digest(raw) == expected, f"wrong digest for {path.name}")
    return json.loads(raw, object_pairs_hook=lambda pairs: unique(pairs, "JSON key"))


def controls(source, name, optional):
    """Replay numeric facts only, optionally checking the full supplied index bytes."""
    doc = dict(source)
    expected = doc.pop("fieldsSHA256")
    require(digest(pack(doc)) == expected, f"{name} projection changed")
    if optional is None:
        return doc
    raw = optional.read_bytes()
    require(git_blob(raw) == doc["gitBlob"], f"unexpected {name} Git blob")
    index = json.loads(raw)
    if name == "launcher":
        rows = index["versions"][::-1]
        require(doc["labels"] == [r["version"] for r in rows if r["type"] == "release"],
                "launcher release set changed")
        tags = {"1.5", "1.6.3", "26.4.1-rc-1"}
        selected = [r["version"] for r in rows if r["type"] == "snapshot" and r["version"] in tags]
        require(doc["selectedSnapshots"] == selected, "launcher snapshot exceptions changed")
    else:
        rows = {r["id"]: r["protocol_version"] for r in index if r["type"] == "release"}
        exceptions = [[r["id"], r["type"], r["stable"]] for r in index
                      if r["stable"] != (r["type"] == "release")]
        require(rows == doc["protocols"] and exceptions == doc["stabilityExceptions"],
                "mcmeta release records changed")
    return doc


def release_index(entries, launcher, meta):
    # Launcher availability and release classification disagree in three places.
    names = set(launcher["labels"])
    require(len(names) == len(launcher["labels"]) == 104, "launcher count")
    require({"1.0", "1.7.3"} <= names and "1.5" in launcher["selectedSnapshots"],
            "revisit launcher exceptions")
    canonical = names.difference({"1.0", "1.7.3"}) | {"1.0.0", "1.5"}
    pinned = unique(((e["minecraftVersion"], e) for e in entries
                     if re.fullmatch(r"\d+\.\d+(?:\.\d+)?", e["minecraftVersion"])), "version")
    require(set(pinned) == canonical, f"release set changed: {sorted(set(pinned) ^ canonical)}")
    require(all(e.get("releaseType", "release") == "release" for e in pinned.values()),
            "development entry in release list")
    require(len(meta["protocols"]) == 49, "independent protocol count")
    for name, number in meta["protocols"].items():
        require(pinned[name]["version"] == number, f"mcmeta protocol differs for {name}")
    return {name: ("modern" if row["usesNetty"] else "legacy", row["version"])
            for name, row in pinned.items()}


def table(text):
    return text.split("pub static PROTOCOLS:", 1)[1].split("= &[", 1)[1].split("];", 1)[0]


def labels(raw):
    return json.loads(re.sub(r",\s*]", "]", raw.removeprefix("&")))


def parse_rust(legacy, modern):
    """Read this crate's constant-table syntax. Reject unfamiliar rows rather than skip."""
    old = []
    oldrow = r"LegacyProtocol\s*{\s*number:\s*(\d+),\s*releases:\s*&(\[[^]]*]),\s*},"
    for num, names in re.findall(oldrow, table(legacy)):
        old.append({"protocol": int(num), "releases": labels(names),
                    "offline_login": int(num) in EARLY_LOGIN})
    require(not re.sub(oldrow, "", table(legacy)).strip(), "unparsed legacy table row")

    constants = {}
    for base, body in re.findall(r"const (P\d+): Protocol = Protocol \{([^}]+)};", modern):
        fields = unique(re.findall(r"^\s*(\w+): (.+),$", body, re.M), base)
        number = int(fields.pop("number"))
        require(base == f"P{number}" and base not in constants, f"ambiguous {base}")
        names = labels(fields.pop("releases"))
        ids = {key: None if value == "None" else int(value.removeprefix("Some(").removesuffix(")"), 0)
               for key, value in fields.items()}
        require(len(ids) == 15, f"unexpected Play fields in {base}")
        constants[base] = (number, names, ids)

    extra = {}
    for low, high, values in re.findall(r"(\d+)(?:\.\.=(\d+))? => \((0x[\da-f]+, 0x[\da-f]+, 0x[\da-f]+)\),", modern):
        for num in range(int(low), int(high or low) + 1):
            require(num not in extra, "overlapping control ranges")
            extra[num] = dict(zip(EXTRA, (int(s, 16) for s in values.split(", "))))
    require(set(extra) == set(range(766, 779)), "unexpected extra control set")
    rows, layout = [], {}
    pattern = r"(P\d+)(?:\.with_releases\(\s*(\d+),\s*&(\[[^]]*]),?\s*\))?,"
    for base, override, raw in re.findall(pattern, table(modern)):
        number, names, ids = constants[base]
        if override:
            number, names = int(override), labels(raw)
        rows.append({"protocol": number, "releases": names})
        require(number not in layout, f"duplicate protocol {number}")
        layout[number] = {**ids, **extra.get(number, dict.fromkeys(EXTRA))}
    require(not re.sub(pattern, "", table(modern)).strip(), "unparsed modern table row")
    return old, rows, layout


def status_style(number):
    return "Short" if number <= 39 else "Extended" if number <= 61 else "Host"


def check_tables(index, listing, legacy, modern, docs):
    require(listing == {"ok": True, "kind": "versions", "legacy": legacy, "versions": modern},
            "client listing and Rust constants disagree")
    all_labels = []
    for key, group in (("legacy", legacy), ("modern", modern)):
        lines = []
        for row in group:
            n = row["protocol"]
            line = f"| {n} | {', '.join(row['releases'])} |"
            if key == "legacy":
                login = "Yes" if row["offline_login"] else "—"
                line += f" {status_style(n)} | {login} |"
            lines.append(line)
            all_labels.extend((name, (key, n)) for name in row["releases"])
        observed = [s for s in docs[key].splitlines() if re.match(r"^\| \d+ \| \d+\.", s)]
        require(lines == observed, f"{key} release table in docs differs")
    require(unique(all_labels, "release label") == index, "canonical release mapping differs")
    require((len(legacy), len(modern)) == (13, 53), "unexpected family count")



def packet_ids(schema):
    result = {}
    for direction, fields in DIRECTIONS.items():
        lookup = schema["play"][direction]["types"]["packet"][1][0]["type"][1]["mappings"]
        mapping = unique(((name, int(number, 0)) for number, name in lookup.items()), direction)
        result.update({field: mapping.get(name) for field, name in fields.items()})
    return result


def field_types(schema, phase, direction, name):
    types = schema[phase][direction]["types"]
    shared = schema["types"]
    value = types.get(name, shared.get(name))
    if value is None and name.startswith("packet_"):
        value = shared.get(name.replace("packet_", "packet_common_", 1))
    if value is None:
        return {}
    require(value[0] == "container", f"unexpected {phase}/{direction}/{name} encoding")
    return unique(((f["name"], f["type"] if isinstance(f["type"], str) else f["type"][0])
                   for f in value[1]), name)


def inspect_layout(schema, number):
    """Verify diagnostic field boundaries where layouts change despite shared IDs."""
    def client(key):
        return field_types(schema, "play", "toClient", "packet_" + key)

    def server(key):
        return field_types(schema, "play", "toServer", "packet_" + key)

    def check(actual, expected, label):
        require(actual == expected, f"{number}: {label} expected {expected!r}, got {actual!r}")

    keep = "i32" if number < 47 else "varint" if number < 340 else "i64"
    for echo in (server("keep_alive"), client("keep_alive")):
        check(echo, {"keepAliveId": keep}, "keepalive width")
    reason = "string" if number < 765 else "anonymousNbt"
    check(client("kick_disconnect"), {"reason": reason}, "disconnect")
    pose = "x y z yaw pitch"
    if number < 47:
        pose += " onGround"
    elif number < 768:
        pose += " flags"
        if number >= 107:
            pose += " teleportId"
        if 755 <= number <= 761:
            pose += " dismountVehicle"
    else:
        pose = "teleportId x y z dx dy dz yaw pitch flags"
    check(list(client("position")), pose.split(), "position order")
    ack = "" if number < 107 else "teleportId"
    if number >= 777:
        ack += " x y z yRot xRot"
    check(list(server("teleport_confirm")), ack.split(), "confirmation fields")
    if number < 107:
        check("stance" in server("position_look"), number < 47, "pre-confirmation stance")
    success = field_types(schema, "login", "toClient", "packet_success")
    check(success.get("uuid"), "string" if number < 735 else "UUID", "login UUID")
    check("properties" in success, number >= 759, "property list")
    check("strictErrorHandling" in success, 766 <= number <= 767, "strict mode")
    check("sessionId" in success, number >= 776, "session ID")
    check("options" in success, number == 778, "options")
    settings = server("settings")
    check("showCape" in settings, number < 47, "early settings")
    check("skinParts" in settings, number >= 47, "skin flags")
    check("particleStatus" in settings, number >= 768, "particle preference")
    if number >= 764:
        config = field_types(schema, "configuration", "toServer", "packet_settings")
        check(list(config.items()), list(settings.items()), "configuration settings")
    join = client("login")
    check(join["entityId"], "i32", "entity ID")
    if number <= 578:
        check(join["dimension"], "i8" if number < 108 else "i32", "dimension")
    check("viewDistance" in join, number >= 477, "view distance")
    check("simulationDistance" in join, number >= 757, "simulation distance")
    check("dimensionCodec" in join, 735 <= number <= 763, "inline registry")
    check("worldState" in join, number >= 766, "spawn information")
    check("onlineMode" in join, number >= 776, "online mode flag")
    spawn = field_types(schema, "play", "toClient", "SpawnInfo") if number >= 766 else {}
    if spawn:
        check("seaLevel" in spawn, number >= 768, "sea level")
        check("isDebug" in spawn, number < 778, "debug flag")
        check("hashedSeed" in spawn, number < 778, "seed field")
        check(spawn["previousGamemode"], "u8" if number < 778 else "nullableVarInt", "previous mode")
    else:
        require(number < 766, f"{number}: missing SpawnInfo")
    parts = [join, spawn, success, settings, client("position"), server("teleport_confirm")]
    return {"keep": keep, "reason": reason, "ack": ack or "position_look",
            "fieldOrderSHA256": digest(pack([list(obj.items()) for obj in parts]))}


def schema_evidence(data, schemas, lock, rows, layout, reports):
    paths = read(data / "dataPaths.json", lock["index"]["dataPaths.json"]["sha256"])["pc"]
    supplements = read(HERE.parent / "schema-sources.json", lock["suppliedSchemasSHA256"])
    extras = unique(((r["protocol"], r) for r in supplements), "supplement")
    require(set(extras) == SUPPLEMENTS, "supplement set")
    primary = by_number(reports["peer"]["protocols"])
    secondary = by_number(reports["supplement"]["protocols"])
    aliases = by_number(reports["aliases"]["codecs"])
    stress = by_number(reports["stress"]["protocols"])
    require(set(primary) == set(layout) - (SUPPLEMENTS - {108}), "unexpected peer coverage")
    require(set(secondary) == SUPPLEMENTS, "supplement coverage")
    require(set(aliases) == set(stress) == set(layout), "incomplete alias/stress evidence")
    results, pinned, differences = {}, set(), {}
    for row in rows:
        n = row["protocol"]
        primary_file = None
        if n in primary:
            peer = primary[n]
            name = {5: "1.7", 47: "1.8"}.get(n, peer["version"])
            primary_file = paths[name]["protocol"] + "/protocol.json"
            pinned.add(primary_file)
            raw_hash = lock["peerSchemaSHA256"][primary_file]
            primary_schema = read(data / primary_file, raw_hash)
            require(peer["codecIsRelease"] == (n != 108), f"{n}: peer label evidence")
            require(peer["version"] in row["releases"] or
                    (n == 108 and peer["version"] == "1.9.1-pre2"), f"{n}: peer codec")
            require(packet_ids(primary_schema) == layout[n], f"{n}: peer Play IDs disagree")
            shape = inspect_layout(primary_schema, n)
            schema_version = primary_file.split("/")[1]
            source = "https://cdn.jsdelivr.net/npm/minecraft-data@3.120.0/minecraft-data/data/" + primary_file
        if n in extras:
            extra = extras[n]
            raw_hash = extra["sha256"]
            source = extra["source"]
            schema_version = source.split("/")[-2]
            schema = read(schemas / f"{n}.json", raw_hash)
            for evidence in (aliases[n], secondary[n]):
                require(evidence["sha256"] == raw_hash and evidence["version"] == extra["version"],
                        f"{n}: wrong supplemental proof")
            require(secondary[n]["source"] == source, f"{n}: wrong supplement URL")
            require(packet_ids(schema) == layout[n], f"{n}: supplemental Play IDs disagree")
            release_shape = inspect_layout(schema, n)
            if n == 108:
                require(release_shape == shape, "1.9.1 peer layout disagreement")
                for direction in DIRECTIONS:
                    a = primary_schema["play"][direction]["types"]
                    b = schema["play"][direction]["types"]
                    differences[direction] = sorted(k for k in a.keys() | b.keys() if a.get(k) != b.get(k))
                require(differences == {"toClient": ["packet_difficulty", "packet_game_state_change"],
                                        "toServer": ["packet_client_command", "packet_entity_action"]},
                        "revisit protocol 108 schema delta")
            shape = release_shape
        require(aliases[n]["releases"] == row["releases"], f"{n}: alias list")
        representative = (extras.get(n) or primary[n])["version"]
        require(aliases[n]["version"] == representative, f"{n}: alias encoder")
        require(stress[n]["version"] == (primary.get(n) or extras[n])["version"], f"{n}: stress encoder")
        results[n] = {
            "schema": schema_version, "source": source, "sha256": raw_hash, "fields": shape,
            "aliasCodec": representative, "stressCodec": stress[n]["version"],
            "peerFile": primary_file, "play": layout[n],
        }
    require(pinned == set(lock["peerSchemaSHA256"]), "unused or missing peer file")
    return results, differences


def by_number(records):
    return unique(((r["protocol"], r) for r in records), "wire protocol")



def alias_evidence(report, modern):
    require(report["listingMatched"] and report["serverDistributions"] == 0, "alias scope")
    base = HERE.parent / "aliases"
    names = {"./run.cjs", "./check.cjs", "./exercise.cjs", "./plans.cjs",
             "../stress/link.cjs", "../stress/flow.cjs", "../peer.cjs", "../session.cjs",
             "../schema-wire.cjs", "../schema-sources.json"}
    require(set(report["sources"]) == names, "alias generator source set")
    for name in names:
        require(digest((base / name).read_bytes()) == report["sources"][name], f"changed runner: {name}")
    rows = report["cases"]
    require(report["summary"]["total"] == len(rows) == report["summary"]["passed"]
            and all(r["ok"] is True for r in rows), "failed or omitted alias case")
    evidence = unique((((r["mode"], r["release"]), r) for r in rows
                       if r["mode"] in ("explicit", "automatic")), "alias case")
    require(len(evidence) == 2 * len(modern), "alias case count")
    require(report["summary"]["explicit"] == report["summary"]["automatic"] == len(modern),
            "alias summary counts")
    for name, n in modern.items():
        for mode in ("explicit", "automatic"):
            case = evidence[mode, name]
            seen = case["observed"]
            automatic = mode == "automatic"
            require(case["scenario"] == "join" and case["protocol"] == n
                    and seen["loginProtocol"] == seen["reportedId"] == n and seen["exit"] == 0
                    and seen["sockets"] == 1 + automatic and seen["disconnected"]
                    and seen["positions"] == seen["keepalives"] == 1, f"{name}: {mode} session")
            if automatic:
                require(seen["distinctSockets"] and seen["statusProtocol"] == -1 and seen["statusRequest"]
                        and seen["matchingPong"] and seen["advertisedId"] == n, f"{name}: negotiation")
    rejected = []
    for case in rows:
        if case["scenario"] == "unknown-label":
            seen = case["observed"]
            require(seen["exit"] == 1 and seen["sockets"] == 0 and seen["kind"] == "InvalidInput",
                    "invalid label did not fail locally")
            rejected.append(case["release"])
    require("1.7.3" in rejected and not set(rejected).intersection(modern), "negative labels")
    return sorted(rejected)


def legacy_evidence(report, legacy):
    require(report["catalogue"] == legacy, "early catalogue mismatch")
    tests = report["tests"]
    require(report["total"] == report["passed"] == len(tests)
            and all(x["ok"] is True for x in tests), "legacy tests failed")
    positive = unique((((t["host"], t["token"], t["case"]), t) for t in tests
                       if t["case"] in ("status", "login", "refuse")), "legacy proof")
    required = set()
    for group in legacy:
        n = group["protocol"]
        for label in group["releases"]:
            for host in LOOPBACK:
                key = (host, label, "status")
                required.add(key)
                row = positive[key]
                seen = row["cli"]
                require(row["exit"] == 0 and seen["ok"] and seen["kind"] == "legacy-status"
                        and row["protocol"] == seen["requested_protocol"] == n, f"{label} status")
                request = bytes.fromhex(row["wire"][0]["hex"])
                if n < 73:
                    expected = b"\xfe" if n <= 39 else b"\xfe\x01"
                else:
                    channel = "MC|PingHost".encode("utf-16-be")
                    encoded = host.encode("utf-16-be")
                    content = bytes([n]) + len(host).to_bytes(2, "big") + encoded + row["port"].to_bytes(4, "big")
                    expected = b"\xfe\x01\xfa\x00\x0b" + channel + len(content).to_bytes(2, "big") + content
                require(request == expected, f"{label} status request bytes")
                if not group["offline_login"]:
                    continue
                required.update({(host, label, "login"), (host, label, "refuse")})
                login, refusal = positive[host, label, "login"], positive[host, label, "refuse"]
                cli = login["cli"]
                wire = login["wire"]
                require(login["exit"] == 0 and cli["login"] and cli["protocol"] == n
                        and cli["keepalives"] == 1 and wire[-1]["client"] == "echo"
                        and wire[-1]["hex"] == wire[-2]["hex"], f"{label} login receipt")
                require(refusal["exit"] == 1 and refusal["clientEOF"] and not refusal["extraClientByteObserved"]
                        and len(refusal["wire"]) == 2, f"{label} refusal")
    require(set(positive) == required, "unexpected legacy alias case")


def session_evidence(reports, layout):
    for group in ("peer", "supplement", "stress"):
        report = reports[group]
        for row in report["protocols"]:
            n = row["protocol"]
            tests = unique(((r["mode"], r) for r in row["tests"]), f"{group} mode")
            require(all(v["ok"] is True for v in tests.values()), f"{group} failure for {n}")
            if group == "stress":
                test = tests["soak"]
                cli, peer = test["client"], test["peer"]
                require(cli["protocol"] == n and cli["joined"] and cli["disconnected"]
                        and cli["teleports"] == peer["positions"] == report["rounds"]
                        and cli["keepalives"] == peer["echoes"] == report["rounds"]
                        and cli["frames_in"] == peer["sent"] and cli["frames_out"] == peer["received"],
                        f"incomplete soak {n}")
            else:
                for mode in ("status", "keepalive", "disconnect"):
                    cli = tests[mode]["client"]
                    require(cli["ok"] and cli["protocol"] == n, f"{group} {mode} number {n}")
                    if mode != "status":
                        require(cli["joined"] and cli["disconnected"] == (mode == "disconnect")
                                and cli["keepalives"] and cli["teleports"], f"{group} Play {n}")
    # The second peer's recorded packet IDs exercise a separate implementation.
    other = reports["secondary"]
    tested = unique((((r["host"], r["protocol"], r["mode"]), r) for r in other["tests"]), "secondary")
    require(len(tested) == 18 and all(r["ok"] for r in tested.values()), "secondary case count")
    for host in LOOPBACK:
        for n in (776, 777, 778):
            for mode in ("status", "keepalive", "disconnect"):
                row = tested[host, n, mode]
                require(row["client"]["protocol"] == n, "secondary protocol")
            row = tested[host, n, "disconnect"]
            for label, field in ((">play.join", "join"), (">play.position", "position"),
                                 ("<play.confirm", "teleport_confirm"), ("<play.loaded", "player_loaded"),
                                 (">play.ping", "ping"), ("<play.pong", "pong"), (">play.keepalive", "keep_alive"),
                                 ("<play.echo", "send_keep_alive"), (">play.disconnect", "disconnect")):
                require(f"{label} 0x{layout[n][field]:02x}" in row["events"], f"{n} {label} peer ID")



def evidence(args):
    cache = args.checkpoints
    kit = getattr(args, "kit_4", None)
    base = kit if kit is not None else cache
    live = base / ("live" if kit is not None else "interop-live-08")
    client = KIT_04 if kit is not None else LIVE_08
    npm = cache / "interop-peer-npm"
    data = npm / "node_modules/minecraft-data/minecraft-data/data"
    lock = read(HERE / "sources.json", SOURCE_LOCK)
    package = read(npm / "package-lock.json")["packages"]["node_modules/minecraft-data"]
    require(package == lock["package"], "incompatible package lock")
    for relative, reference in lock["index"].items():
        raw = (data / relative).read_bytes()
        require(digest(raw) == reference["sha256"] and git_blob(raw) == reference["gitBlob"],
                f"pinned metadata changed: {relative}")
    controls_map = lock["controlIndexes"]
    launcher = controls(controls_map["launcher"], "launcher", args.launcher)
    independent = controls(controls_map["mcmeta"], "mcmeta", args.mcmeta)
    catalogue = read(data / "pc/common/protocolVersions.json")
    index = release_index(catalogue, launcher, independent)

    files = {key: live / (key + ".json") for key in ["versions", "peer", "supplement", "stress"]}
    files.update({"aliases": live / "aliases-final.json",
                  "legacy": base / ("early" if kit is not None else "interop-early-02") / "report.json",
                  "secondary": base / ("secondary" if kit is not None else "interop-secondary-02") / "report.json"})
    reports = {key: read(file) for key, file in files.items()}
    for name, report in reports.items():
        if name == "versions":
            continue
        stamp = report["clientSHA256"] if name in ("legacy", "secondary") else report["binary"]["sha256"]
        require(stamp == client, f"different client in {name}")
        if "host" in report:
            require(report["host"] in LOOPBACK, f"unexpected host in {name}")
    old, modern, layout = parse_rust((CRATE / "src/legacy.rs").read_text(),
                                     (CRATE / "src/versions.rs").read_text())
    check_tables(index, reports["versions"], old, modern,
                 {"legacy": (CRATE / "docs/legacy.md").read_text(),
                  "modern": (CRATE / "docs/protocols.md").read_text()})
    proof, differences = schema_evidence(data, cache / "interop-peer-schemas", lock, modern, layout, reports)
    modern_labels = {label: num for label, (family, num) in index.items() if family == "modern"}
    rejected = alias_evidence(reports["aliases"], modern_labels)
    legacy_evidence(reports["legacy"], old)
    session_evidence(reports, layout)
    status_only, overrides, shared, labels = [], [], [], []
    for group in old + modern:
        n = group["protocol"]
        for name in group["releases"]:
            record = {"name": name, "protocol": n, "family": index[name][0]}
            if "offline_login" in group:
                record["request"] = status_style(n)
                record["checks"] = "dual-status-login-refusal" if group["offline_login"] else "dual-status"
                if not group["offline_login"]:
                    status_only.append(name)
            else:
                record.update({"checks": "explicit-auto", "aliasCodec": proof[n]["aliasCodec"],
                               "schemaDirectory": proof[n]["schema"]})
                if name != record["aliasCodec"]:
                    overrides.append(name)
                if name != record["schemaDirectory"]:
                    shared.append(name)
            labels.append(record)
    present = sum(value is not None for ids in layout.values() for value in ids.values())
    reviewed = set(launcher["labels"] + launcher["selectedSnapshots"])
    reviewed.update(name for name, _, _ in independent["stabilityExceptions"])
    unknown = reviewed - set(index) - set(rejected)
    report = {
        "format": 1, "clientSHA256": client, "sourcesSHA256": SOURCE_LOCK,
        "inputs": {str(f.relative_to(base)): digest(f.read_bytes()) for f in files.values()},
        "sourceFiles": {f: digest((CRATE / f).read_bytes()) for f in SOURCE_FILES},
        "totals": {"labels": len(labels), "modernProtocols": len(layout), "legacyProtocols": len(old),
                   "distinctNumbers": len(set(n for key, n in index.values())),
                   "primarySchemaFiles": len(lock["peerSchemaSHA256"]), "supplementFiles": len(SUPPLEMENTS),
                   "presentIDs": present, "absentIDs": len(layout) * 18 - present,
                   "canonicalLabelsWithoutArgumentCase": 0, "serverDistributions": 0,
                   "mainPeerNumbers": len(reports["peer"]["protocols"]),
                   "aliasPairs": len(modern_labels),
                   "differentCodecLabels": len(overrides), "differentSchemaDirectories": len(shared),
                   "legacyStatusOnlyLabels": len(status_only),
                   "launcherExactReleaseLabels": len(set(index).intersection(launcher["labels"])),
                   "secondaryCases": len(reports["secondary"]["tests"]),
                   "shortLegacyLoginLabels": sum(len(row["releases"]) for row in old if row["offline_login"]),
                   "independentReleaseNumbers": len(independent["protocols"])},
        "exceptions": {
            "launcherReleaseOnly": sorted(set(launcher["labels"]) - set(index)),
            "canonicalOnly": sorted(set(index) - set(launcher["labels"])),
            "mcmetaStability": independent["stabilityExceptions"],
            "rejectedTokens": rejected, "reviewedNoncanonicalNamesWithoutAliasCase": sorted(unknown),
            "legacyStatusOnly": status_only, "differentAliasCodecName": overrides,
            "differentSchemaDirectory": shared, "playTypeDifferences108": differences,
            "supplementalPrimaryGaps": sorted(SUPPLEMENTS - {108}),
        },
        "labels": labels,
    }
    return report, proof


def expected(kit):
    """The two recordings share a catalog. Only report hashes and the CLI differ."""
    catalog = read(HERE / "inventory.json")
    require(catalog["clientSHA256"] == LIVE_08, "unexpected historical inventory")
    if kit is None:
        return catalog
    pins = read(HERE / "kit-4.json")
    require(set(pins) == {"inputs", "clientSHA256"} and pins["clientSHA256"] == KIT_04,
            "unexpected kit 4 pins")
    return {**catalog, **pins}


def inventory(doc):
    # Keep one line per label so a new alias does not obscure other evidence.
    summary = {k: v for k, v in doc.items() if k != "labels"}
    prefix = json.dumps(summary, indent=2, sort_keys=True)[:-2]
    lines = [json.dumps(row, sort_keys=True) for row in doc["labels"]]
    return prefix + ',\n  "labels": [\n    ' + ',\n    '.join(lines) + '\n  ]\n}\n'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--checkpoints", type=Path, required=True)
    parser.add_argument("--kit-4", type=Path, metavar="RUN",
                        help="verify the separate kit 4 run instead of the historical reports")
    parser.add_argument("--launcher", type=Path, help="optional original pinned launcher index")
    parser.add_argument("--mcmeta", type=Path, help="optional original pinned mcmeta release index")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--inventory", action="store_true", help="emit the compact release inventory")
    mode.add_argument("--full", action="store_true", help="emit the inventory plus individual Play layouts")
    args = parser.parse_args()
    result, proof = evidence(args)
    if args.inventory:
        sys.stdout.write(inventory(result))
        return
    require(expected(args.kit_4) == result, "inventory or recorded input hashes changed")
    if args.full:
        result["schemas"] = proof
        print(json.dumps(result, indent=2, sort_keys=True))
    else:
        print(json.dumps({"checked": True, **result["totals"]}, sort_keys=True))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, IndexError, TypeError, OSError) as error:
        sys.exit(f"Provenance check failed: {error}")
