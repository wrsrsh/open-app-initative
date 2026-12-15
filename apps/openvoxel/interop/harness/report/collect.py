"""Reduce the private loopback suite to checked, redistributable per-release data."""

import argparse
from collections import Counter
from hashlib import sha256
import json
from pathlib import Path
import re


class Mismatch(ValueError):
    """Two reports disagree or a required observation is missing."""


def require(ok, message):
    if not ok:
        raise Mismatch(message)


def indexed(records, key, *, size=None):
    records = list(records)
    result = {row[key]: row for row in records}
    require(len(result) == len(records), f"repeated {key}")
    if size is not None:
        require(len(result) == size, f"expected {size} unique values for {key}")
    return result


def expand(rows, expected):
    pairs = {}
    for number, row in rows.items():
        require(type(number) is int and 0 < number < 1000, "invalid protocol")
        require(row["releases"], f"empty release list for {number}")
        for version in row["releases"]:
            require(re.fullmatch(r"\d{1,2}\.\d{1,2}(?:\.\d{1,2})?", version), "invalid label")
            require(version not in pairs, f"duplicate release {version}")
            pairs[version] = number
    require(len(pairs) == expected, f"expected {expected} releases")
    return pairs


def legacy_rows(versions, early, audit):
    rows = indexed(versions, "protocol", size=13)
    releases = expand(rows, 20)
    login = {name for name, n in releases.items() if rows[n]["offline_login"] is True}
    require(len(login) == 7 and {releases[v] for v in login} == {22, 23, 28, 29},
            "early login partition changed")
    require(early["catalogue"] == versions, "legacy catalog mismatch")
    require(early["total"] == early["passed"] == len(early["tests"]) == 138,
            "incomplete early suite")
    require(all(c["ok"] is True for c in early["tests"]), "failed early case")
    hosts = {"127.0.0.1": 69, "::1": 69}
    require(Counter(t["host"] for t in early["tests"]) == hosts == audit["connectionsByHost"],
            "legacy address audit")
    require(audit["syscalls"] == {"socket": 276, "bind": 138, "listen": 138, "connect": 138},
            "unaccounted early socket")
    families = indexed(early["families"], "host", size=2)
    for host in hosts:
        group = families[host]
        require(group["refusalsWithoutFurtherBytes"] == 19 and group["negativeEchoes"] == 7,
                "early refusal or signed echo missing")
        cases = [c for c in early["tests"] if c["host"] == host]
        for check, wanted in (("status", set(releases)), ("login", login), ("refuse", login)):
            samples = indexed((c for c in cases if c["case"] == check), "token")
            require(set(samples) == set(group["verifiedLabels"][check]) == wanted,
                    f"{host} {check} coverage disagrees")
            for label, sample in samples.items():
                cli = sample["cli"]
                require(sample["protocol"] == releases[label], "wrong legacy family")
                require(sample["clientEOF"] and not sample["extraClientByteObserved"],
                        "unexpected bytes after early exchange")
                if check == "refuse":
                    require(not cli["ok"] and cli["kind"] == "Unsupported", "challenge accepted")
                elif check == "status":
                    require(cli["ok"] and cli["kind"] == "legacy-status" and
                            cli["requested_protocol"] == releases[label], "missing legacy status")
                else:
                    nonce, reply = sample["wire"][-2:]
                    require(cli["ok"] and cli["login"] and cli["keepalives"] == 1 and
                            "joined" not in cli and nonce["server"] == "keepalive" and
                            reply["client"] == "echo" and nonce["hex"] == reply["hex"],
                            "unverified early echo")
    require(audit["refusals"] == 38, "missing legacy refusal proof")
    return [{"id": number, "releases": row["releases"], "peer": "legacy",
             "stage": "login" if row["offline_login"] else "status"} for number, row in rows.items()]


def observe_peer(row):
    number = row["protocol"]
    cases = indexed(row["tests"], "mode", size=3)
    require(set(cases) == {"status", "keepalive", "disconnect"}, "unknown session case")
    for mode, case in cases.items():
        peer, cli = case["peer"], case["client"]
        require(case["ok"] and cli["ok"] and peer["protocol"] == cli["protocol"] == number,
                f"inconsistent protocol {number} in {mode}")
        if mode == "status":
            require(cli["kind"] == "status" and cli["mapped"] and peer["ping"] and
                    peer.get("pong", peer["ping"]) == peer["ping"] and
                    peer["events"][-2:] == ["<ping", ">ping"], "missing status round trip")
            continue
        require(cli["joined"] and cli["joins"] == cli["keepalives"] == cli["teleports"] == 1 and
                cli["disconnected"] == (mode == "disconnect"), "wrong end state")
        require(peer["challenge"] == peer["echo"] and "<keep_alive" in peer["events"],
                "server did not verify keepalive")
        if "teleport" in peer:
            require(peer["confirmation"] == peer["teleport"], "teleport ID mismatch")
        else:
            require(peer.get("positionMatched") or peer.get("coordinatesConfirmed"),
                    "unconfirmed legacy position")
        if number >= 777:
            require(peer["coordinatesConfirmed"], "missing absolute pose")
    return cases["keepalive"]["client"]


def release_checks(aliases, releases):
    require(aliases["serverDistributions"] == 0 and aliases["listingMatched"],
            "unexpected source for release checks")
    data = aliases["cases"]
    require(len(data) == aliases["summary"]["passed"] == aliases["summary"]["total"] == 294
            and all(t["ok"] is True for t in data), "incomplete release suite")
    for mode in ("explicit", "automatic"):
        tests = indexed((t for t in data if t["mode"] == mode), "release")
        require(tests.keys() == releases.keys(), f"{mode} labels differ")
        for name, number in releases.items():
            item = tests[name]
            seen = item["observed"]
            require(item["expected"] == "join" and seen["exit"] == 0 and seen["disconnected"] and
                    item["protocol"] == seen["loginProtocol"] == seen["reportedId"] == number and
                    seen["keepalives"] == seen["positions"] == 1, f"failed label {name}")
            if mode == "automatic":
                require(seen["advertisedId"] == number and seen["matchingPong"] and
                        seen["gotPing"] and seen["distinctSockets"], "auto lookup mismatch")
    denials = [t for t in data if t["expected"] == "PermissionDenied"]
    require(len(denials) == 108 and all(t["observed"]["refusalReplyBytes"] == 0 for t in denials),
            "client replied after challenge")


def modern_rows(versions, peer, extra, aliases, stress):
    rows = indexed(versions, "protocol", size=53)
    releases = expand(rows, 84)
    primary = indexed(peer["protocols"], "protocol", size=48)
    schema = indexed(extra["protocols"], "protocol", size=6)
    require(primary.keys() & schema.keys() == {108} and
            primary.keys() | schema.keys() == rows.keys(), "incorrect schema overlap")
    for doc in [peer, extra]:
        require(doc["passed"] == len(doc["protocols"]), "missing positive controls")
        for item in doc["protocols"]:
            observe_peer(item)
    release_checks(aliases, releases)
    codecs = indexed(aliases["codecs"], "protocol", size=53)
    require(expand(codecs, 84) == releases, "codec catalog differs from CLI")
    exercised = indexed(stress["protocols"], "protocol", size=53)
    require(stress["passed"] == stress["total"] ==
            sum(len(t["tests"]) for t in exercised.values()) == 359, "stress total")
    out = []
    for number, row in rows.items():
        client = observe_peer((schema if number in schema else primary)[number])
        cases = indexed(exercised[number]["tests"], "mode")
        require(all(test["ok"] is True for test in cases.values()), "failed stress case")
        soak = cases["soak"]
        require(soak["peer"]["positions"] == soak["peer"]["echoes"] ==
                soak["client"]["keepalives"] == soak["client"]["teleports"] ==
                stress["rounds"] == 96 and soak["client"]["disconnected"], "soak proof missing")
        codec = codecs[number]
        kind = {4: "shared", 108: "both"}.get(number, "schema" if number in schema else "peer")
        require(codec["version"] in row["releases"], "wrong label on schema")
        out.append({"id": number, "releases": row["releases"], "peer": kind,
                    "stage": "play", "codec": codec["version"], "stress": len(cases),
                    "rounds": soak["peer"]["echoes"], "config": client["configurations"],
                    "pose": "coordinates" if number <= 47 else "id" if number < 777 else "id+pose"})
    return out


def distribution(raw):
    require(len(raw) == 40 and all(type(x) is int and x >= 0 for x in raw), "invalid samples")
    ordered = sorted(raw)
    return dict(n=40, min=ordered[0], p50=ordered[19], p95=ordered[37],
                p99=ordered[39], max=ordered[39])


def timing(report):
    summary = report["summary"]
    require(summary["warmupSessions"] == 80 and summary["measuredSessions"] == 800,
            "incomplete measurements")
    require(len(summary["groups"]) == 20, "timing group count")
    require(len(report["controls"]) == 44 and all(c["ok"] for c in report["controls"]),
            "help control count")
    control = distribution([c["metrics"]["wallUs"] for c in report["controls"]
                            if c["phase"] == "measured"])
    require(control == summary["help"]["wallUs"], "startup summary mismatch")
    domains = {5, 47, 764, 775, 778}
    modes = {"status", "join", "keepalive", "soak"}
    buckets = {key: {} for key in domains}
    for group in report["protocols"]:
        num, cycle = group["protocol"], group["cycle"]
        require(num in domains and type(cycle) is int and -4 <= cycle < 40, "invalid group")
        require(group["phase"] == ("warmup" if cycle < 0 else "measured"), "warmup mixed in")
        require(cycle not in buckets[num], "duplicate cycle")
        cases = indexed(group["tests"], "mode", size=4)
        require(cases.keys() == modes and all(t["ok"] and t["client"]["ok"] and
                t["client"]["protocol"] == num for t in cases.values()), "missing timing data")
        buckets[num][cycle] = cases
    peak = 0
    table = []
    for num, group in sorted(buckets.items()):
        require(len(group) == 44, "missing timing cycle")
        aggregate = indexed((r for r in summary["groups"] if r["protocol"] == num), "mode")
        values = {"id": num}
        for mode in sorted(modes):
            metric = "pingUs" if mode == "status" else "sessionUs"
            for key in (metric, "peakKiB"):
                data = distribution([group[i][mode]["metrics"][key] for i in range(40)])
                require(data == aggregate[mode]["metrics"][key], "untrusted timing summary")
                if key == metric:
                    values[mode] = [data["p50"], data["p95"], data["max"]]
                else:
                    peak = max(peak, data["max"])
        table.append(values)
    return {"peak": peak, "startup": control["p50"], "groups": table}


def secondary(report, audit, digest, client):
    require(report["clientSHA256"] == audit["clientSHA256"] == client and
            audit["reportSHA256"] == digest, "unverified second peer")
    hosts = {"127.0.0.1", "::1"}
    modes = {"status", "keepalive", "disconnect"}
    require(audit["operations"] == {mode: 6 for mode in modes} and
            audit["connections"] == {host: 9 for host in hosts} and
            audit["syscalls"] == dict(socket=36, bind=18, listen=18, connect=18),
            "unverified second socket trace")
    require(report["library"] == "github.com/ezchr/go-mcjava v0.2.9",
            "unrecognized independent codec")
    cases = set()
    for case in report["tests"]:
        cli = case["client"]
        n, mode = case["protocol"], case["mode"]
        cases.add((n, case["host"], mode))
        require(case["ok"] and cli["ok"] and n == cli["protocol"], "inconsistent Go exchange")
        if mode == "status":
            require(cli["mapped"] and case["statusNonce"] and cli["kind"] == "status",
                    "missing Go ping")
        else:
            require(cli["joined"] and cli["keepalives"] == cli["teleports"] == cli["configurations"] == 1
                    and cli["disconnected"] == (mode == "disconnect") and
                    cli["frames_in"] == case["sent"] and cli["frames_out"] == case["received"]
                    and cli["decoded_bytes"] == case["decodedBytes"], "Go exchange totals disagree")
            nonce = int(case["playNonce"])
            require(abs(nonce) > 2 ** 53 and nonce % 2 and (nonce < 0) == cli["disconnected"],
                    "incorrect Go keepalive")
    require(len(report["tests"]) == report["passed"] == 18 and
            cases == {(n, host, mode) for n in (776, 777, 778) for host in hosts for mode in modes},
            "missing or duplicate independent session")
    return [776, 777, 778]


def stream_study(data, rounds, pairs, client):
    from statistics import median
    baseline = data["sha256"]["before"]
    require(data["synthetic"] and data["protocol"] == 47 and data["rounds"] == rounds and
            data["pairs"] == pairs and data["sha256"]["after"] == client and
            re.fullmatch("[a-f0-9]{64}", baseline) and baseline != client, "invalid comparison")
    require(len(data["samples"]) == 4 * pairs, "incomplete paired study")
    result = {"rounds": rounds, "pairs": pairs, "baseline": baseline}
    for mode in ("stream", "json"):
        require(re.fullmatch("[a-f0-9]{64}", data["normalized_output_sha256"][mode]),
                "missing parity digest")
        measurements = {}
        for variant in ("before", "after"):
            sample = indexed((s for s in data["samples"]
                              if s["mode"] == mode and s["binary"] == variant), "pair", size=pairs)
            require(set(sample) == set(range(pairs)) and
                    all(s["lines"] == (2 * rounds + 2 if mode == "stream" else 1)
                        for s in sample.values()), "lost progress lines")
            measurements[variant] = sample
        result[mode] = {}
        for metric in ["session_us", "cpu_us"]:
            before, after = [[measurements[name][i][metric] for i in range(pairs)]
                             for name in ("before", "after")]
            require(all(type(n) is int and n > 0 for n in before + after), "timing out of range")
            faster = sum(a < b for b, a in zip(before, after))
            b, a = median(before), median(after)
            declared = data["medians"][mode][metric]
            require((b, a, faster) == (declared["before"], declared["after"],
                                       declared["pairs_lower_after"]), "wrong pair summary")
            result[mode][metric] = [b, a, faster]
    return result


def review_command(command, audit, name):
    """Only invoke reviewers from this checkout. Never import private inputs."""
    import os
    import subprocess

    env = {k: v for k, v in os.environ.items() if k not in ("NODE_OPTIONS", "NODE_PATH")}
    check = subprocess.run(command, capture_output=True, timeout=20, check=False, env=env)
    require(check.returncode == 0 and
            json.dumps(json.loads(check.stdout), sort_keys=True) == json.dumps(audit, sort_keys=True),
            f"{name} trace differs from audit")


def review_exchange(reviewer, args, audit, digest, client, name):
    import sys

    require(audit.get("reportSHA256") == digest and audit.get("clientSHA256") == client,
            f"unrelated {name} attachment")
    review_command([sys.executable, "-E", "-s", "-B", reviewer, "--sha256", client, *args],
                   audit, name)


def server_checks(paths, read, hashes, client, rows):
    """Match both server libraries to modern wire IDs, never to a legacy namesake."""
    import sys

    quarry, library = paths
    root = Path(__file__).resolve().parents[1]

    def verified(directory, suite, key):
        report = read(directory, suite, key)
        audit = read(directory, suite + ".audit", key + "Audit")
        require(report["suite"] == suite and report["ok"] is True, f"wrong {key} suite")
        if key == "quarry":
            command = [sys.executable, "-I", "-S", "-B", root / "independent-server/verify.py"]
            trace = directory / f"{suite}.trace"
            digest, pin = audit["report_sha256"], audit["client_sha256"]
            trace_hash = audit["trace_sha256"]
        else:
            command = ["node", root / "library-server/audit.cjs"]
            trace = directory / f"{suite}.network.log"
            digest, pin = audit["reportSHA256"], audit["clientSHA256"]
            trace_hash = audit["traceSHA256"]
        require(digest == hashes[key] and pin == client, f"unrelated {key} attachment")
        review_command([*command, "--client-sha256", client, directory / f"{suite}.json", trace],
                       audit, key)
        hashes[key + "Trace"] = trace_hash
        return report

    return server_matrix(verified(quarry, "all", "quarry"),
                         verified(library, "all", "library"),
                         verified(library, "defaults", "defaults"), rows)


def server_matrix(quarry, library, defaults, rows):
    modern = indexed((r for r in rows if r["stage"] == "play"), "id", size=53)
    hosts = ("127.0.0.1", "::1")
    require(quarry["ipv4_only"] is False, "both Quarry families are required")
    versions = {}
    for host in hosts:
        family = indexed((r for r in quarry["rows"] if r["host"] == host), "wire", size=24)
        labels = {wire: r["version"] for wire, r in family.items()}
        require(all(n in modern and label in modern[n]["releases"] for n, label in labels.items()),
                "Quarry label disagrees with the release catalog")
        require(not versions or versions == labels, "Quarry families disagree")
        versions = labels
    codecs, resolved, prereleases = {}, {}, []
    for r in library["rows"]:
        n, label, name = r["protocol"], r["version"], r["canonical"]
        require(n in modern, "unknown server protocol")
        if r["source"] == "prerelease":
            require(n == 108 and name == label == "1.9.1-pre2", "unexpected prerelease")
            prereleases.append(n)
        else:
            require(name in modern[n]["releases"], "library codec disagrees with catalog")
        if name != label:
            resolved[label] = name
        codecs.setdefault(n, []).append(label)
    missing = sorted(set(modern) - set(codecs))
    require(len(codecs) == 48 and prereleases == [108] and resolved == {"1.7": "1.7.10"} and
            missing == library["unavailable"] == defaults["unavailable"] == [4, 485, 776, 777, 778],
            "library coverage differs")
    timers = indexed(defaults["rows"], "protocol", size=2)
    require(set(timers) == {5, 775} and
            all(r["version"] in codecs[n] for n, r in timers.items()), "default timer labels")
    counts = [report["summary"]["passed"] for report in (quarry, library, defaults)]
    require(counts == [48, 147, 6], "incomplete server suites")
    return {"quarry": {str(n): label for n, label in versions.items()},
            "node": {str(n): labels for n, labels in codecs.items()},
            "resolved": resolved, "prerelease": prereleases, "defaults": sorted(timers),
            "passed": dict(zip(("quarry", "node", "defaults"), counts))}


def review_greeting(directory, report, audit, digest, client, suite):
    require(report["clientSHA256"] == client, "unrelated greeting report")
    reviewer = Path(__file__).resolve().parents[1] / "greeting" / "audit.py"
    args = ["--suite", suite, directory / "report.json", directory / "network.log"]
    review_exchange(reviewer, args, audit, digest, client, "greeting")


def protocol47(directory, report, audit, digest, client, rows):
    """Keep the two meanings of ID 47 separate even when selectors overlap."""
    reviewer = Path(__file__).resolve().parents[1] / "greeting" / "protocol47.py"
    args = ["--report", directory / "report.json", "--trace", directory / "network.log"]
    review_exchange(reviewer, args, audit, digest, client, "protocol 47")
    families = [r for r in rows if r["id"] == 47]
    early = [r for r in families if r["stage"] == "status" and r.get("greeting")]
    play = [r for r in families if r["stage"] == "play"]
    require(len(families) == 2 and len(early) == len(play) == 1 and
            early[0]["releases"] == ["1.4.2"], "missing protocol 47 family")
    selectors = {case["selector"] for case in report["tests"] if case["outcome"] == "play"}
    require(set(play[0]["releases"]) == selectors - {"47", "auto"},
            "unverified modern release for ID 47")
    counts = audit["outcomes"]
    return {"cases": audit["verifiedCases"], "beforeConnect": audit["noConnectCases"],
            "connected": audit["syscalls"]["connect"], "challenges": counts["challenge"],
            "disconnects": counts["disconnect"], "play": counts["play"], "auth": counts["auth"]}


def sweep(directory, report, audit, digest, client, rows):
    """Revalidate sockets and require the same stage for every individual name."""
    reviewer = Path(__file__).resolve().parents[2] / "kit" / "sweep.py"
    args = ["--report", directory / "report.json", "--trace", directory / "network.log"]
    review_exchange(reviewer, args, audit, digest, client, "release sweep")
    stages = {"status": "first_reply", "login": "offline_login", "play": "play"}
    expected = {(label, r["id"], stages[r["stage"]]) for r in rows for label in r["releases"]}
    receipts = report["releases"]
    observed = {(r["release"], r["protocol"], r["stage"]) for r in receipts}
    require(expected == observed and len(expected) == len(receipts) == 104,
            "sweep disagrees with release matrix")
    return {"cases": report["checks"], "connections": report["connections"],
            "stops": report["authentication_stops"], "positions": report["position_replies"],
            "playEchoes": report["play_echoes"], "earlyEchoes": report["early_echoes"],
            "perName": {stage: next(r["checks"] for r in receipts if r["stage"] == target)
                        for stage, target in stages.items()}}


def greetings(directory, report, audit, digest, client, rows):
    """Match baseline selectors to the client's independent catalog."""
    review_greeting(directory, report, audit, digest, client, "baseline")
    hosts = ("127.0.0.1", "::1")
    require(report["total"] == report["passed"] == len(report["tests"]) ==
            audit["verifiedCases"] == 284 and audit["noConnectCases"] == 22 and
            audit["connectionsByHost"] == dict.fromkeys(hosts, 131),
            "missing greeting cases")
    selected = [row for row in rows if row["stage"] == "status"]
    names = {name: r["id"] for r in selected for name in r["releases"]}
    require(len(names) == 13 and len(selected) == 9, "wrong greeting families")
    selectors = {**names, **{str(row["id"]): row["id"] for row in selected}}
    expected = {(host, label, n, kind) for label, n in selectors.items()
                for host in hosts for kind in ("challenge", "disconnect")}
    actual = []
    for case in report["tests"]:
        wire = case["wire"]
        require(case["ok"] is True, "failed greeting")
        if wire is not None:
            require(wire["requestMatched"] is True and wire["clientEOF"] is True and
                    wire["extraClientByteObserved"] is False, "unverified first reply")
        if case["scenario"] in ("challenge", "disconnect"):
            require(case["scenario"] == case["expected"] and case["exit"] == 0 and
                    wire is not None, "invalid successful envelope")
            actual.append((case["host"], case["selector"], case["protocol"], case["scenario"]))
    require(len(actual) == len(expected) == 88 and set(actual) == expected,
            "incomplete greeting selector set")
    for row in selected:
        row["greeting"] = True
    return {"cases": 284, "connected": 262, "beforeConnect": 22,
            "selectors": len(selectors), "exchanges": len(expected)}


def protocol39(directory, report, audit, digest, client, rows):
    """A separate, overlapping first-reply study. Never advance a release stage."""
    review_greeting(directory, report, audit, digest, client, "protocol-39")
    selected = [row for row in rows if row["id"] == 39]
    require(len(selected) == 1 and selected[0]["stage"] == "status" and
            selected[0].get("greeting") is True and selected[0]["releases"] == ["1.3.1", "1.3.2"],
            "protocol 39 needs both baseline first replies")
    selectors = [*selected[0]["releases"], "39"]
    outcomes = {"challenge": 3, "disconnect": 1, "UnexpectedEof": 21, "TimedOut": 2}
    expected = {(host, token, result): count for host in ("127.0.0.1", "::1")
                for token in selectors for result, count in outcomes.items()}
    cases = report["tests"]
    require(Counter((t["host"], t["selector"], t["expected"]) for t in cases) == expected,
            "incomplete protocol 39 study")
    counts = Counter(t["expected"] for t in cases)
    times = [t["wire"]["replyToCloseMs"] for t in cases if t["expected"] == "TimedOut"]
    return {"cases": len(cases), "selectors": selectors,
            "challenges": counts["challenge"], "disconnects": counts["disconnect"],
            "prefixes": counts["UnexpectedEof"], "timeouts": len(times),
            "budgetMs": report["timeoutMs"], "closeMs": [min(times), max(times)]}


def build(dirs):
    hashes = {}

    def read(directory, name, key=None):
        raw = (directory / f"{name}.json").read_bytes()
        require(len(raw) < 4_000_000, "oversized report")
        require((key or name) not in hashes, "ambiguous report name")
        hashes[key or name] = sha256(raw).hexdigest()
        return json.loads(raw)

    catalog, peer, extra, stress, aliases = (
        read(dirs.live, name) for name in ("versions", "peer", "supplement", "stress", "aliases-final")
    )
    early = read(dirs.early, "report")
    hashes["early"] = hashes.pop("report")
    audit = read(dirs.early, "audit")
    perf = read(dirs.timing, "report")
    hashes["timing"] = hashes.pop("report")
    client = early["clientSHA256"]
    require(re.fullmatch("[0-9a-f]{64}", client) and audit["clientSHA256"] == client and
            audit["reportSHA256"] == hashes["early"], "unverified early attachment")
    for item in (peer, extra, stress, aliases, perf):
        require(item["binary"]["sha256"] == client and item["host"] == "127.0.0.1",
                "all reports must cover one binary on loopback")
    require(catalog["kind"] == "versions" and catalog["ok"], "incomplete release index")
    before = legacy_rows(catalog["legacy"], early, audit)
    recent = modern_rows(catalog["versions"], peer, extra, aliases, stress)
    rows = before + recent
    labels = [v for row in rows for v in row["releases"]]
    require(len(set(labels)) == len(labels) == 104, "expected 104 distinct release labels")
    require(len([row for row in rows if row["id"] == 47]) == 2, "lost a protocol 47 family")
    data = {"schema": 1, "client": client, "checks": 953, "sources": hashes,
            "rows": rows, "timing": timing(perf)}
    if getattr(dirs, "greeting", None):
        observed = read(dirs.greeting, "report", "greeting")
        receipt = read(dirs.greeting, "audit", "greetingAudit")
        data["greeting"] = greetings(dirs.greeting, observed, receipt,
                                     hashes["greeting"], client, before)
        data["checks"] += data["greeting"]["cases"]
    if getattr(dirs, "protocol_39", None):
        require("greeting" in data, "protocol 39 requires the greeting baseline")
        observed = read(dirs.protocol_39, "report", "protocol39")
        receipt = read(dirs.protocol_39, "audit", "protocol39Audit")
        data["protocol39"] = protocol39(dirs.protocol_39, observed, receipt,
                                        hashes["protocol39"], client, before)
    # Both studies overlap the canonical matrix. Neither changes a stage or total.
    for option, key, reviewer in [("protocol_47", "protocol47", protocol47),
                                  ("sweep", "sweep", sweep)]:
        directory = getattr(dirs, option, None)
        if directory:
            require("greeting" in data, f"{key} requires the greeting baseline")
            observed = read(directory, "report", key)
            receipt = read(directory, "audit", key + "Audit")
            data[key] = reviewer(directory, observed, receipt, hashes[key], client, rows)
    if getattr(dirs, "secondary", None):
        result, receipt = read(dirs.secondary, "report"), read(dirs.secondary, "audit", "goAudit")
        hashes["go"] = hashes.pop("report")
        data["go"] = secondary(result, receipt, hashes["go"], client)
        data["checks"] += len(result["tests"])
    if getattr(dirs, "servers", None):
        data["servers"] = server_checks(dirs.servers, read, hashes, client, rows)
    if getattr(dirs, "stream", None):
        data["stream"] = [stream_study(read(dirs.stream, f"reproduction-{n}"), n, pairs, client)
                          for n, pairs in [(1024, 28), (2048, 24)]]
        require(data["stream"][0]["baseline"] == data["stream"][1]["baseline"],
                "stream comparisons use different baselines")
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for directory in ("live", "early", "timing"):
        parser.add_argument("--" + directory, type=Path, required=True)
    parser.add_argument("--greeting", type=Path, help="Early greeting reports and trace directory")
    parser.add_argument("--protocol-39", type=Path, help="Separate protocol 39 reports and trace")
    parser.add_argument("--protocol-47", type=Path, help="Separate dual-stack ID 47 comparison")
    parser.add_argument("--sweep", type=Path, help="Separate Rust release sweep and socket audit")
    parser.add_argument("--secondary", type=Path, help="Go peer and audit directory")
    parser.add_argument("--servers", nargs=2, type=Path, metavar=("QUARRY", "LIBRARY"),
                        help="Quarry and Node library reports, receipts and socket traces")
    parser.add_argument("--stream", type=Path, help="Paired CLI timing directory")
    parser.add_argument("--out", type=Path, required=True, help="New JSON file")
    args = parser.parse_args()
    data = build(args)
    with args.out.open("x", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=True, allow_nan=False)
        f.write("\n")


if __name__ == "__main__":
    main()
