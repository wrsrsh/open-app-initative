"""Shared, dependency-free verification of live and recorded sessions."""


class Failed(Exception):
    pass


def require(ok, code):
    if not ok:
        raise Failed(code)


FOCUS = {4: "1.7.5", 108: "1.9.1", 485: "1.14.2"}
RELEASES = (4, 5, 47, 107, 108, 109, 110, 210, 315, 316, 335, 338,
            340, 393, 401, 404, 477, 480, 485, 490, 498, 573, 575, 578)
HOSTS = ("127.0.0.1", "::1")
ROLES = ("empty", "primary", "occupied", "full", "rejoin", "released")
POSES = [(11.25, 71.0, -3.25, 24.0, -6.0), (13.75, 69.0, -2.25, 26.0, -1.0)]


def plan(suite, ipv4_only):
    require(suite in ("focus", "all") and type(ipv4_only) is bool, "suite")
    wires = FOCUS if suite == "focus" else RELEASES
    return [(host, wire) for host in (HOSTS[:1] if ipv4_only else HOSTS) for wire in wires]


def verify(log, wire, version, role):
    code, doc = log["exit"], log["receipt"]
    require(log["role"] == role and log["roster_after_close"] == int(role in ("occupied", "full")), "roster")
    require(log.get("closed") and log["endpoint"] and log["wire"] == wire, "endpoint")
    sent, received = log["sent"], log["received"]
    if role == "full":
        require(code == 1 and doc.get("ok") is False and doc.get("kind") == "InvalidData"
                and log.get("rejected_during_login"), "refusal")
        require(sent == ["login_disconnect"] and received == ["handshake"]
                and log["final_state"] == "login" and not log.get("joined"), "admission")
        return
    require(code == 0 and doc["ok"] and doc["protocol"] == wire, "client")
    if role in ("empty", "occupied", "released"):
        require(doc["kind"] == "status" and doc["capacity"] == 1 and doc["players"] == int(role == "occupied")
                and doc["version"] == version and doc["mapped"]
                and doc["ping_us"] >= 0 and log.get("pong"), "status")
        require(received == ["handshake", "status_request", "status_ping"]
                and sent == ["status_response", "status_pong"] and log["final_state"] == "status", "status-path")
        return
    primary = role == "primary"
    count = 2 if primary else 1
    confirm = "teleport_confirm" if wire >= 107 else "player_position_and_look"
    require(received == ["handshake", "login_start", "client_settings"] + [confirm, "keep_alive"] * count,
            "inbound-path")
    expected = ["login_set_compression"] if wire >= 47 else []
    expected += ["login_success", "join_game"] + ["player_position_and_look", "keep_alive"] * count
    if primary:
        expected += ["disconnect"]
    require(sent == expected and log["final_state"] == "play", "outbound-path")
    require(log.get("joined") and log.get("left") and log.get("settings") and log["poses"] == count
            and log["echo_widths"] == [4 if wire < 47 else 5 if wire < 340 else 8] * count, "controls")
    require(doc["kind"] == "join" and doc["entity"] == 71 and doc["joined"] and doc["joins"] == 1
            and doc["keepalives"] == doc["teleports"] == count and doc["disconnected"] == primary
            and doc["dimension"] == -1 and doc["game_mode"] == 1 and not doc["hardcore"]
            and doc["view_distance"] == (4 if wire >= 477 else None), "client-play")
    require(doc["compression"] == (8 if wire >= 47 else None)
            and log["threshold"] == (8 if wire >= 47 else -1)
            and (log["above_threshold"] > 0) == (wire >= 47), "compression")
    require(tuple(doc["position"] + doc["rotation"]) == POSES[count - 1], "client-position")
    require(len(received) == doc["frames_out"] and len(sent) == doc["frames_in"]
            and log["bytes"] == doc["decoded_bytes"], "counters")


def check_row(row, host, wire):
    require(row["ok"] and row["stopped"] and row["host"] == host and row["wire"] == wire, "row")
    if wire in FOCUS:
        require(row["version"] == FOCUS[wire], "release-label")
    require(type(row["port"]) is int and 0 < row["port"] <= 65535, "port")
    require(len(row["connections"]) == len(ROLES), "connection-count")
    for log, role in zip(row["connections"], ROLES):
        verify(log, wire, row["version"], role)


def summarize(rows):
    clients = [entry for row in rows if row["ok"] for entry in row["connections"]]
    joins = [c for c in clients if c.get("joined")]
    return {
        "servers": len(rows), "protocols": len({row["wire"] for row in rows}),
        "passed": sum(row["ok"] for row in rows), "connections_verified": len(clients),
        "status_pongs": sum(bool(c.get("pong")) for c in clients),
        "full_refusals": sum(c["role"] == "full" for c in clients),
        "joins": len(joins), "rejoins": sum(c["role"] == "rejoin" for c in joins),
        "positions": sum(c["poses"] for c in joins),
        "echoes": sum(len(c["echo_widths"]) for c in joins),
        "compressed_sessions": sum(c["threshold"] >= 0 for c in joins),
    }
