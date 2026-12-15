"""Application hooks for an unmodified Quarry offline ServerFactory."""
import logging

from quarry.net.server import ServerFactory, ServerProtocol

from checks import POSES

NAME = "LabVisitor"


def entry(buf, wire):
    """Small synthetic entry for the pre-registry releases."""
    body = buf.pack("iB", 71, 1) + buf.pack("b" if wire < 108 else "i", -1)
    if wire < 477:
        body += buf.pack("B", 1)
    if wire >= 573:
        body += buf.pack("q", 17)
    body += buf.pack("B", 1) + buf.pack_string("default")
    if wire >= 477:
        body += buf.pack_varint(4)
    if wire >= 47:
        body += buf.pack("?", False)
    if wire >= 573:
        body += buf.pack("?", True)
    return body


def settings(buf, wire):
    locale = "en_US" if wire < 335 else "en_us"
    flags = b"\x01\x00" if wire < 47 else b"\x00"
    hand = buf.pack_varint(1) if wire >= 107 else b""
    return buf.pack_string(locale) + buf.pack("bb?", 4, 0, True) + flags + hand


def challenge(buf, wire, index):
    if wire >= 340:
        return buf.pack("q", (-(1 << 63), (1 << 63) - 1)[index])
    value = (-(1 << 31), (1 << 31) - 1)[index]
    return buf.pack("i", value) if wire < 47 else buf.pack_varint(value)


class Session(ServerProtocol):
    def connection_made(self):
        super().connection_made()
        factory = self.factory
        self.record = {
            "role": factory.role, "sent": [], "received": [], "bytes": 0,
            "above_threshold": 0, "poses": 0, "echo_widths": [],
        }
        self.expected_pose = None
        self.expected_echo = None
        self.ping = None
        factory.logs.append(self.record)
        if (self.remote_addr.host != factory.host or self.transport.getHost().host != factory.host
                or factory.role in factory.sessions):
            self.fail("unexpected-connection")
            return
        factory.sessions[factory.role] = self

    def fail(self, code):
        self.factory.failure = code
        self.transport.abortConnection()

    def protocol_error(self, err):
        self.fail("library-protocol-error")

    def connection_lost(self, reason=None):
        super().connection_lost(reason)
        self.record["closed"] = self.closed
        self.record["roster_after_close"] = len(self.factory.players)
        self.record["endpoint"] = (self.connect_host == self.factory.host
                                   and self.connect_port == self.factory.port)
        self.record["wire"] = self.protocol_version
        self.record["final_state"] = self.protocol_mode

    # Observe the public send and receive hooks without selecting packet IDs,
    # writing frames or changing Quarry's protocol state.
    def packet_received(self, buff, name):
        self.record["received"].append(name)
        if name == "status_ping":
            self.ping = bytes(buff.buff[buff.pos:])
        super().packet_received(buff, name)

    def send_packet(self, name, *data):
        size = len(self.buff_type.pack_varint(self.get_packet_ident(name))) + sum(map(len, data))
        threshold = self.compression_threshold
        super().send_packet(name, *data)
        self.record["sent"].append(name)
        self.record["bytes"] += size
        if 0 <= threshold <= size:
            self.record["above_threshold"] += 1
        if name == "status_pong":
            self.record["pong"] = self.ping is not None and len(self.ping) == 8 and self.ping == b"".join(data)

    def player_joined(self):
        super().player_joined()
        if (self.protocol_mode != "play" or not self.in_game or self not in self.factory.players
                or self.factory.online_mode or not self.display_name_confirmed or self.display_name != NAME
                or self.cipher.encryptor or self.cipher.decryptor):
            self.fail("offline-join")
            return
        self.record["joined"] = True
        self.record["threshold"] = self.compression_threshold
        self.send_packet("join_game", entry(self.buff_type, self.protocol_version))
        self.send_pose(0)

    def player_left(self):
        super().player_left()
        self.record["left"] = True

    def packet_client_settings(self, buff):
        self.record["settings"] = buff.read() == settings(self.buff_type, self.protocol_version)

    def send_pose(self, index):
        buf, wire = self.buff_type, self.protocol_version
        values = POSES[index]
        relative = index == 1 and wire >= 47
        delta = tuple(v - u for v, u in zip(values, POSES[0])) if relative else values
        packet = buf.pack("dddffB", *delta, 31 if relative else 0)
        if wire >= 107:
            sequence = buf.pack_varint(16383 + index)
            packet += sequence
            self.expected_pose = ("teleport_confirm", sequence)
        else:
            x, y, z, yaw, pitch = values
            stance = buf.pack("d", y + 1.62) if wire < 47 else b""
            reply = buf.pack("d", x) + stance + buf.pack("ddff?", y, z, yaw, pitch, False)
            self.expected_pose = ("player_position_and_look", reply)
        self.send_packet("player_position_and_look", packet)

    def packet_teleport_confirm(self, buff):
        self.confirm("teleport_confirm", buff.read())

    def packet_player_position_and_look(self, buff):
        self.confirm("player_position_and_look", buff.read())

    def confirm(self, kind, raw):
        if self.expected_pose != (kind, raw):
            self.fail("position-reply")
            return
        self.expected_pose = None
        self.record["poses"] += 1
        self.ticker.add_delay(1, self.send_challenge)

    def send_challenge(self):
        index = len(self.record["echo_widths"])
        self.expected_echo = challenge(self.buff_type, self.protocol_version, index)
        self.send_packet("keep_alive", self.expected_echo)

    def packet_keep_alive(self, buff):
        payload = buff.read()
        if payload != self.expected_echo:
            self.fail("keepalive-reply")
            return
        self.expected_echo = None
        self.record["echo_widths"].append(len(payload))
        if len(self.record["echo_widths"]) == 2:
            self.close("Check complete")


class OfflineServer(ServerFactory):
    protocol = Session
    online_mode = False
    max_players = 1
    motd = "Local protocol check"
    compression_threshold = 8
    connection_timeout = 6
    log_level = logging.CRITICAL

    def __init__(self, host):
        super().__init__()
        self.host = host
        self.sessions = {}
        self.logs = []
        self.role = None
        self.failure = None
