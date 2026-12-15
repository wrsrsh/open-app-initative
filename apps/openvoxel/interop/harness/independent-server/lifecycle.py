"""Drive one bounded lifecycle at a time inside Twisted's reactor."""
import json
import subprocess
import time

from twisted.internet import defer, task
from checks import Failed, check_row, require, verify
from quarry_peer import OfflineServer, NAME


async def lifecycle(reactor, executable, host, wire):
    server = OfflineServer(host)
    result = {"host": host, "wire": wire, "version": server.minecraft_versions[wire],
              "connections": server.logs, "ok": False}
    listener = reactor.listenTCP(0, server, backlog=2, interface=host)
    address = listener.getHost()
    result["port"] = server.port = address.port
    target = f"[::1]:{address.port}" if host == "::1" else f"{host}:{address.port}"
    children = {}
    end = time.monotonic() + 7

    def launch(role):
        join = role in ("primary", "full", "rejoin")
        server.role = role
        args = [str(executable), "join" if join else "status", target,
                "--protocol", str(wire), "--timeout-ms", "5500", "--json"]
        if join:
            args += ["--name", "LabSpare" if role == "full" else NAME,
                     "--until", "keepalive" if role == "rejoin" else "disconnect"]
        children[role] = subprocess.Popen(args, stdin=subprocess.DEVNULL,
                                          stdout=subprocess.PIPE, stderr=subprocess.PIPE)

    async def wait_until(done):
        while not done():
            require(server.failure is None, server.failure)
            require(time.monotonic() < end, "timeout")
            await task.deferLater(reactor, 0.002, lambda: None)
        require(server.failure is None, server.failure)

    async def finish(role, occupancy):
        child = children[role]
        await wait_until(lambda: child.poll() is not None and role in server.sessions and server.sessions[role].closed)
        log = server.sessions[role].record
        await wait_until(lambda: log.get("closed"))
        require(not child.stderr.read(1), "child-stderr")
        raw = child.stdout.read(8193)
        require(len(raw) <= 8192, "child-output")
        doc = json.loads(raw)
        log["exit"] = child.returncode
        if doc.get("ok") is False:
            log["rejected_during_login"] = doc.get("error") == "server rejected login"
            log["receipt"] = {"ok": False, "kind": doc.get("kind")}
        else:
            log["receipt"] = doc
        verify(log, wire, result["version"], role)
        require(log["roster_after_close"] == occupancy == len(server.players), "roster")

    try:
        require(address.host == host and address.port != 0 and server.online_mode is False, "listener")
        launch("empty")
        await finish("empty", 0)
        launch("primary")
        await wait_until(lambda: "primary" in server.sessions and server.sessions["primary"].record["echo_widths"])
        primary = server.sessions["primary"]
        require(server.players == {primary}, "active")
        launch("occupied")
        await finish("occupied", 1)
        launch("full")
        await finish("full", 1)
        require(server.players == {primary} and not primary.closed, "preserve-primary")
        primary.send_pose(1)
        await finish("primary", 0)
        launch("rejoin")
        await finish("rejoin", 0)
        launch("released")
        await finish("released", 0)
        require(len(server.logs) == 6 and not server.players, "clean")
        result["ok"] = True
    except Exception as error:
        result["failure"] = str(error) if isinstance(error, Failed) else type(error).__name__
    finally:
        for child in children.values():
            if child.poll() is None:
                child.kill()
                child.wait()
            child.stdout.close()
            child.stderr.close()
        for protocol in server.sessions.values():
            if not protocol.closed:
                protocol.transport.abortConnection()
        await defer.maybeDeferred(listener.stopListening)
        result["stopped"] = not listener.connected
    if result["ok"]:
        check_row(result, host, wire)
    return result
