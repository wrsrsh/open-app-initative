//! Stable Java Edition release labels and a subset of Play packet IDs.
//!
//! IDs are scoped to one state and direction. A shared ID does not imply a
//! shared payload layout. See ../docs/protocols.md for sources and limits.

/// Play IDs from the client's point of view. Zero is an ordinary packet ID.
/// Optional fields are absent when a release has no such packet.
#[derive(Copy, Clone, Debug, Eq, PartialEq)]
pub struct Protocol {
    pub number: i32,
    pub releases: &'static [&'static str],
    /// Server → client, Play Login (Join Game).
    pub join: i32,
    /// Server → client.
    pub keep_alive: i32,
    /// Client → server.
    pub send_keep_alive: i32,
    /// Server → client.
    pub disconnect: i32,
    /// Server → client, synchronize the client's position.
    pub position: i32,
    /// Client → server, accept teleportation.
    pub teleport_confirm: Option<i32>,
    /// Server → client, distinct from status and the optional timing request.
    pub ping: Option<i32>,
    /// Client → server, reply to the Play ping.
    pub pong: Option<i32>,
    /// Server → client, begin reconfiguration from Play.
    pub start_configuration: Option<i32>,
    /// Client → server, acknowledge the transition out of Play.
    pub acknowledge_configuration: Option<i32>,
    /// Server → client.
    pub chunk_batch_finished: Option<i32>,
    /// Client → server.
    pub chunk_batch_received: Option<i32>,
    /// Client → server.
    pub player_loaded: Option<i32>,
    /// Client → server, position AND rotation.
    pub move_position_look: i32,
    /// Client → server, Play Client Information.
    pub settings: i32,
}

/// Play-only controls introduced in 1.20.5. These IDs belong to a different
/// state than similarly named login and configuration messages.
#[derive(Copy, Clone, Debug, Eq, PartialEq)]
pub struct PlayControls {
    pub transfer: i32,
    pub cookie_request: i32,
    pub cookie_response: i32,
}

impl Protocol {
    pub const fn controls(&self) -> Option<PlayControls> {
        let (transfer, cookie_request, cookie_response) = match self.number {
            766..=767 => (0x73, 0x16, 0x11),
            768..=769 => (0x7a, 0x16, 0x13),
            770 => (0x7a, 0x15, 0x13),
            771..=772 => (0x7a, 0x15, 0x14),
            773..=774 => (0x7f, 0x15, 0x14),
            775..=776 => (0x81, 0x15, 0x15),
            777 => (0x84, 0x15, 0x15),
            778 => (0x85, 0x16, 0x15),
            _ => return None,
        };
        Some(PlayControls {
            transfer,
            cookie_request,
            cookie_response,
        })
    }
}

#[cfg(test)]
mod controls_tests {
    use super::*;

    #[test]
    fn new_control_ids_do_not_overlap_in_the_same_direction() {
        let mut found = 0;
        for p in PROTOCOLS {
            let Some(c) = p.controls() else {
                assert!(p.number < 766);
                continue;
            };
            found += 1;
            assert!(p.number >= 766);
            assert_ne!(c.transfer, c.cookie_request);
            for receive in [
                Some(p.join),
                Some(p.keep_alive),
                Some(p.disconnect),
                Some(p.position),
                p.ping,
                p.start_configuration,
                p.chunk_batch_finished,
            ]
            .into_iter()
            .flatten()
            {
                assert_ne!(receive, c.cookie_request);
                assert_ne!(receive, c.transfer);
            }
            for send in [
                Some(p.send_keep_alive),
                Some(p.settings),
                Some(p.move_position_look),
                p.teleport_confirm,
                p.pong,
                p.acknowledge_configuration,
                p.chunk_batch_received,
                p.player_loaded,
            ]
            .into_iter()
            .flatten()
            {
                assert_ne!(send, c.cookie_response);
            }
        }
        assert_eq!(found, 13);
    }
}

impl Protocol {
    // Used only for rows with an exact match on all fifteen Play IDs.
    const fn with_releases(self, number: i32, releases: &'static [&'static str]) -> Self {
        Self {
            number,
            releases,
            ..self
        }
    }
}

/// One row per wire protocol, in ascending numerical order.
/// Stable patch aliases are listed in release order.
pub static PROTOCOLS: &[Protocol] = &[
    P4,
    P4.with_releases(5, &["1.7.6", "1.7.7", "1.7.8", "1.7.9", "1.7.10"]),
    P4.with_releases(
        47,
        &[
            "1.8", "1.8.1", "1.8.2", "1.8.3", "1.8.4", "1.8.5", "1.8.6", "1.8.7", "1.8.8", "1.8.9",
        ],
    ),
    P107,
    P107.with_releases(108, &["1.9.1"]),
    P107.with_releases(109, &["1.9.2"]),
    P107.with_releases(110, &["1.9.3", "1.9.4"]),
    P107.with_releases(210, &["1.10", "1.10.1", "1.10.2"]),
    P107.with_releases(315, &["1.11"]),
    P107.with_releases(316, &["1.11.1", "1.11.2"]),
    P335,
    P338,
    P338.with_releases(340, &["1.12.2"]),
    P393,
    P393.with_releases(401, &["1.13.1"]),
    P393.with_releases(404, &["1.13.2"]),
    P477,
    P477.with_releases(480, &["1.14.1"]),
    P477.with_releases(485, &["1.14.2"]),
    P477.with_releases(490, &["1.14.3"]),
    P477.with_releases(498, &["1.14.4"]),
    P573,
    P573.with_releases(575, &["1.15.1"]),
    P573.with_releases(578, &["1.15.2"]),
    P735,
    P735.with_releases(736, &["1.16.1"]),
    P751,
    P751.with_releases(753, &["1.16.3"]),
    P751.with_releases(754, &["1.16.4", "1.16.5"]),
    P755,
    P755.with_releases(756, &["1.17.1"]),
    P755.with_releases(757, &["1.18", "1.18.1"]),
    P755.with_releases(758, &["1.18.2"]),
    P759,
    P760,
    P761,
    P762,
    P762.with_releases(763, &["1.20", "1.20.1"]),
    P764,
    P765,
    P766,
    P766.with_releases(767, &["1.21", "1.21.1"]),
    P768,
    P769,
    P770,
    P771,
    P771.with_releases(772, &["1.21.7", "1.21.8"]),
    P773,
    P773.with_releases(774, &["1.21.11"]),
    P775,
    P775.with_releases(776, &["26.2"]),
    P777,
    P778,
];

/// Return only the exact wire number, never an adjacent protocol.
pub fn by_number(number: i32) -> Option<&'static Protocol> {
    PROTOCOLS
        .binary_search_by_key(&number, |p| p.number)
        .ok()
        .map(|index| &PROTOCOLS[index])
}

/// Match a stable release label verbatim. No coercion of unknown patches,
/// snapshots, ranges, display strings, or numeric protocol IDs.
pub fn by_version(version: &str) -> Option<&'static Protocol> {
    PROTOCOLS.iter().find(|p| p.releases.contains(&version))
}

const P4: Protocol = Protocol {
    number: 4,
    releases: &["1.7.2", "1.7.4", "1.7.5"],
    join: 0x01,
    keep_alive: 0x00,
    send_keep_alive: 0x00,
    disconnect: 0x40,
    position: 0x08,
    teleport_confirm: None,
    ping: None,
    pong: None,
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x06,
    settings: 0x15,
};

const P107: Protocol = Protocol {
    number: 107,
    releases: &["1.9"],
    join: 0x23,
    keep_alive: 0x1f,
    send_keep_alive: 0x0b,
    disconnect: 0x1a,
    position: 0x2e,
    teleport_confirm: Some(0x00),
    ping: None,
    pong: None,
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x0d,
    settings: 0x04,
};

const P335: Protocol = Protocol {
    number: 335,
    releases: &["1.12"],
    join: 0x23,
    keep_alive: 0x1f,
    send_keep_alive: 0x0c,
    disconnect: 0x1a,
    position: 0x2e,
    teleport_confirm: Some(0x00),
    ping: None,
    pong: None,
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x0f,
    settings: 0x05,
};

const P338: Protocol = Protocol {
    number: 338,
    releases: &["1.12.1"],
    join: 0x23,
    keep_alive: 0x1f,
    send_keep_alive: 0x0b,
    disconnect: 0x1a,
    position: 0x2f,
    teleport_confirm: Some(0x00),
    ping: None,
    pong: None,
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x0e,
    settings: 0x04,
};

const P393: Protocol = Protocol {
    number: 393,
    releases: &["1.13"],
    join: 0x25,
    keep_alive: 0x21,
    send_keep_alive: 0x0e,
    disconnect: 0x1b,
    position: 0x32,
    teleport_confirm: Some(0x00),
    ping: None,
    pong: None,
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x11,
    settings: 0x04,
};

const P477: Protocol = Protocol {
    number: 477,
    releases: &["1.14"],
    join: 0x25,
    keep_alive: 0x20,
    send_keep_alive: 0x0f,
    disconnect: 0x1a,
    position: 0x35,
    teleport_confirm: Some(0x00),
    ping: None,
    pong: None,
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x12,
    settings: 0x05,
};

const P573: Protocol = Protocol {
    number: 573,
    releases: &["1.15"],
    join: 0x26,
    keep_alive: 0x21,
    send_keep_alive: 0x0f,
    disconnect: 0x1b,
    position: 0x36,
    teleport_confirm: Some(0x00),
    ping: None,
    pong: None,
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x12,
    settings: 0x05,
};

const P735: Protocol = Protocol {
    number: 735,
    releases: &["1.16"],
    join: 0x25,
    keep_alive: 0x20,
    send_keep_alive: 0x10,
    disconnect: 0x1a,
    position: 0x35,
    teleport_confirm: Some(0x00),
    ping: None,
    pong: None,
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x13,
    settings: 0x05,
};

const P751: Protocol = Protocol {
    number: 751,
    releases: &["1.16.2"],
    join: 0x24,
    keep_alive: 0x1f,
    send_keep_alive: 0x10,
    disconnect: 0x19,
    position: 0x34,
    teleport_confirm: Some(0x00),
    ping: None,
    pong: None,
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x13,
    settings: 0x05,
};

const P755: Protocol = Protocol {
    number: 755,
    releases: &["1.17"],
    join: 0x26,
    keep_alive: 0x21,
    send_keep_alive: 0x0f,
    disconnect: 0x1a,
    position: 0x38,
    teleport_confirm: Some(0x00),
    ping: Some(0x30),
    pong: Some(0x1d),
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x12,
    settings: 0x05,
};

const P759: Protocol = Protocol {
    number: 759,
    releases: &["1.19"],
    join: 0x23,
    keep_alive: 0x1e,
    send_keep_alive: 0x11,
    disconnect: 0x17,
    position: 0x36,
    teleport_confirm: Some(0x00),
    ping: Some(0x2d),
    pong: Some(0x1f),
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x14,
    settings: 0x07,
};

const P760: Protocol = Protocol {
    number: 760,
    releases: &["1.19.1", "1.19.2"],
    join: 0x25,
    keep_alive: 0x20,
    send_keep_alive: 0x12,
    disconnect: 0x19,
    position: 0x39,
    teleport_confirm: Some(0x00),
    ping: Some(0x2f),
    pong: Some(0x20),
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x15,
    settings: 0x08,
};

const P761: Protocol = Protocol {
    number: 761,
    releases: &["1.19.3"],
    join: 0x24,
    keep_alive: 0x1f,
    send_keep_alive: 0x11,
    disconnect: 0x17,
    position: 0x38,
    teleport_confirm: Some(0x00),
    ping: Some(0x2e),
    pong: Some(0x1f),
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x14,
    settings: 0x07,
};

const P762: Protocol = Protocol {
    number: 762,
    releases: &["1.19.4"],
    join: 0x28,
    keep_alive: 0x23,
    send_keep_alive: 0x12,
    disconnect: 0x1a,
    position: 0x3c,
    teleport_confirm: Some(0x00),
    ping: Some(0x32),
    pong: Some(0x20),
    start_configuration: None,
    acknowledge_configuration: None,
    chunk_batch_finished: None,
    chunk_batch_received: None,
    player_loaded: None,
    move_position_look: 0x15,
    settings: 0x08,
};

const P764: Protocol = Protocol {
    number: 764,
    releases: &["1.20.2"],
    join: 0x29,
    keep_alive: 0x24,
    send_keep_alive: 0x14,
    disconnect: 0x1b,
    position: 0x3e,
    teleport_confirm: Some(0x00),
    ping: Some(0x33),
    pong: Some(0x23),
    start_configuration: Some(0x65),
    acknowledge_configuration: Some(0x0b),
    chunk_batch_finished: Some(0x0c),
    chunk_batch_received: Some(0x07),
    player_loaded: None,
    move_position_look: 0x17,
    settings: 0x09,
};

const P765: Protocol = Protocol {
    number: 765,
    releases: &["1.20.3", "1.20.4"],
    join: 0x29,
    keep_alive: 0x24,
    send_keep_alive: 0x15,
    disconnect: 0x1b,
    position: 0x3e,
    teleport_confirm: Some(0x00),
    ping: Some(0x33),
    pong: Some(0x24),
    start_configuration: Some(0x67),
    acknowledge_configuration: Some(0x0b),
    chunk_batch_finished: Some(0x0c),
    chunk_batch_received: Some(0x07),
    player_loaded: None,
    move_position_look: 0x18,
    settings: 0x09,
};

const P766: Protocol = Protocol {
    number: 766,
    releases: &["1.20.5", "1.20.6"],
    join: 0x2b,
    keep_alive: 0x26,
    send_keep_alive: 0x18,
    disconnect: 0x1d,
    position: 0x40,
    teleport_confirm: Some(0x00),
    ping: Some(0x35),
    pong: Some(0x27),
    start_configuration: Some(0x69),
    acknowledge_configuration: Some(0x0c),
    chunk_batch_finished: Some(0x0c),
    chunk_batch_received: Some(0x08),
    player_loaded: None,
    move_position_look: 0x1b,
    settings: 0x0a,
};

const P768: Protocol = Protocol {
    number: 768,
    releases: &["1.21.2", "1.21.3"],
    join: 0x2c,
    keep_alive: 0x27,
    send_keep_alive: 0x1a,
    disconnect: 0x1d,
    position: 0x42,
    teleport_confirm: Some(0x00),
    ping: Some(0x37),
    pong: Some(0x29),
    start_configuration: Some(0x70),
    acknowledge_configuration: Some(0x0e),
    chunk_batch_finished: Some(0x0c),
    chunk_batch_received: Some(0x09),
    player_loaded: None,
    move_position_look: 0x1d,
    settings: 0x0c,
};

const P769: Protocol = Protocol {
    number: 769,
    releases: &["1.21.4"],
    join: 0x2c,
    keep_alive: 0x27,
    send_keep_alive: 0x1a,
    disconnect: 0x1d,
    position: 0x42,
    teleport_confirm: Some(0x00),
    ping: Some(0x37),
    pong: Some(0x2b),
    start_configuration: Some(0x70),
    acknowledge_configuration: Some(0x0e),
    chunk_batch_finished: Some(0x0c),
    chunk_batch_received: Some(0x09),
    player_loaded: Some(0x2a),
    move_position_look: 0x1d,
    settings: 0x0c,
};

const P770: Protocol = Protocol {
    number: 770,
    releases: &["1.21.5"],
    join: 0x2b,
    keep_alive: 0x26,
    send_keep_alive: 0x1a,
    disconnect: 0x1c,
    position: 0x41,
    teleport_confirm: Some(0x00),
    ping: Some(0x36),
    pong: Some(0x2b),
    start_configuration: Some(0x6f),
    acknowledge_configuration: Some(0x0e),
    chunk_batch_finished: Some(0x0b),
    chunk_batch_received: Some(0x09),
    player_loaded: Some(0x2a),
    move_position_look: 0x1d,
    settings: 0x0c,
};

const P771: Protocol = Protocol {
    number: 771,
    releases: &["1.21.6"],
    join: 0x2b,
    keep_alive: 0x26,
    send_keep_alive: 0x1b,
    disconnect: 0x1c,
    position: 0x41,
    teleport_confirm: Some(0x00),
    ping: Some(0x36),
    pong: Some(0x2c),
    start_configuration: Some(0x6f),
    acknowledge_configuration: Some(0x0f),
    chunk_batch_finished: Some(0x0b),
    chunk_batch_received: Some(0x0a),
    player_loaded: Some(0x2b),
    move_position_look: 0x1e,
    settings: 0x0d,
};

const P773: Protocol = Protocol {
    number: 773,
    releases: &["1.21.9", "1.21.10"],
    join: 0x30,
    keep_alive: 0x2b,
    send_keep_alive: 0x1b,
    disconnect: 0x20,
    position: 0x46,
    teleport_confirm: Some(0x00),
    ping: Some(0x3b),
    pong: Some(0x2c),
    start_configuration: Some(0x74),
    acknowledge_configuration: Some(0x0f),
    chunk_batch_finished: Some(0x0b),
    chunk_batch_received: Some(0x0a),
    player_loaded: Some(0x2b),
    move_position_look: 0x1e,
    settings: 0x0d,
};

const P775: Protocol = Protocol {
    number: 775,
    releases: &["26.1", "26.1.1", "26.1.2"],
    join: 0x31,
    keep_alive: 0x2c,
    send_keep_alive: 0x1c,
    disconnect: 0x20,
    position: 0x48,
    teleport_confirm: Some(0x00),
    ping: Some(0x3d),
    pong: Some(0x2d),
    start_configuration: Some(0x76),
    acknowledge_configuration: Some(0x10),
    chunk_batch_finished: Some(0x0b),
    chunk_batch_received: Some(0x0b),
    player_loaded: Some(0x2c),
    move_position_look: 0x1f,
    settings: 0x0e,
};

const P777: Protocol = Protocol {
    number: 777,
    releases: &["26.3"],
    join: 0x32,
    keep_alive: 0x2d,
    send_keep_alive: 0x1c,
    disconnect: 0x20,
    position: 0x49,
    teleport_confirm: Some(0x00),
    ping: Some(0x3e),
    pong: Some(0x2d),
    start_configuration: Some(0x78),
    acknowledge_configuration: Some(0x10),
    chunk_batch_finished: Some(0x0b),
    chunk_batch_received: Some(0x0b),
    player_loaded: Some(0x2c),
    move_position_look: 0x1f,
    settings: 0x0e,
};

const P778: Protocol = Protocol {
    number: 778,
    releases: &["26.4"],
    join: 0x33,
    keep_alive: 0x2e,
    send_keep_alive: 0x1c,
    disconnect: 0x21,
    position: 0x4a,
    teleport_confirm: Some(0x00),
    ping: Some(0x3f),
    pong: Some(0x2d),
    start_configuration: Some(0x79),
    acknowledge_configuration: Some(0x10),
    chunk_batch_finished: Some(0x0c),
    chunk_batch_received: Some(0x0b),
    player_loaded: Some(0x2c),
    move_position_look: 0x1f,
    settings: 0x0e,
};

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::BTreeSet;

    #[test]
    fn complete_index_round_trips_in_strict_order() {
        assert_eq!(PROTOCOLS.len(), 53);
        let mut names = BTreeSet::new();
        for p in PROTOCOLS {
            assert_eq!(by_number(p.number), Some(p));
            assert!(!p.releases.is_empty());
            for &name in p.releases {
                assert!(names.insert(name), "duplicate release {}", name);
                assert_eq!(by_version(name), Some(p));
            }
        }
        assert!(PROTOCOLS.windows(2).all(|w| w[0].number < w[1].number));
        assert_eq!(names.len(), 84);
    }

    #[test]
    fn aliases_use_their_own_wire_numbers() {
        for (number, labels) in [
            (4, "1.7.2 1.7.4 1.7.5"),
            (5, "1.7.6 1.7.7 1.7.8 1.7.9 1.7.10"),
            (
                47,
                "1.8 1.8.1 1.8.2 1.8.3 1.8.4 1.8.5 1.8.6 1.8.7 1.8.8 1.8.9",
            ),
            (108, "1.9.1"),
            (110, "1.9.3 1.9.4"),
            (210, "1.10 1.10.1 1.10.2"),
            (316, "1.11.1 1.11.2"),
            (485, "1.14.2"),
            (754, "1.16.4 1.16.5"),
            (757, "1.18 1.18.1"),
            (760, "1.19.1 1.19.2"),
            (763, "1.20 1.20.1"),
            (765, "1.20.3 1.20.4"),
            (766, "1.20.5 1.20.6"),
            (767, "1.21 1.21.1"),
            (768, "1.21.2 1.21.3"),
            (772, "1.21.7 1.21.8"),
            (773, "1.21.9 1.21.10"),
            (774, "1.21.11"),
            (775, "26.1 26.1.1 26.1.2"),
            (776, "26.2"),
            (777, "26.3"),
            (778, "26.4"),
        ] {
            assert_eq!(by_number(number).unwrap().releases.join(" "), labels);
            for name in labels.split_whitespace() {
                assert_eq!(by_version(name).map(|p| p.number), Some(number));
            }
        }
    }

    #[test]
    fn no_snapshot_or_nearest_match() {
        for label in [
            "",
            "1.7",
            "1.7.1",
            "1.7.3",
            "1.7.3-pre",
            "1.8.0",
            "1.8.10",
            "1.09.1",
            "1.21.x",
            "v1.21.1",
            " 26.1",
            "26.1\n",
            "26.4.1-rc-1",
            "26.4.1",
            "26.5",
            "latest",
            "778",
            "26.4\0",
        ] {
            assert_eq!(by_version(label), None, "{}", label);
        }
        for n in [
            i32::MIN,
            -1,
            0,
            3,
            6,
            46,
            48,
            111,
            339,
            484,
            752,
            779,
            1_073_742_178,
            i32::MAX,
        ] {
            assert_eq!(by_number(n), None, "{}", n);
        }
    }

    #[test]
    fn optional_packets_are_gated_by_release() {
        for p in PROTOCOLS {
            let n = p.number;
            assert_eq!(p.teleport_confirm, (n >= 107).then_some(0));
            assert_eq!(p.ping.is_some(), n >= 755);
            assert_eq!(p.pong.is_some(), n >= 755);
            assert_eq!(p.start_configuration.is_some(), n >= 764);
            assert_eq!(p.acknowledge_configuration.is_some(), n >= 764);
            assert_eq!(p.chunk_batch_finished.is_some(), n >= 764);
            assert_eq!(p.chunk_batch_received.is_some(), n >= 764);
            assert_eq!(p.player_loaded.is_some(), n >= 769);
        }
    }

    #[test]
    fn play_ids_are_unique_within_each_direction() {
        for p in PROTOCOLS {
            let clientbound = [
                Some(p.join),
                Some(p.keep_alive),
                Some(p.disconnect),
                Some(p.position),
                p.ping,
                p.start_configuration,
                p.chunk_batch_finished,
            ];
            let serverbound = [
                Some(p.send_keep_alive),
                Some(p.move_position_look),
                Some(p.settings),
                p.teleport_confirm,
                p.pong,
                p.acknowledge_configuration,
                p.chunk_batch_received,
                p.player_loaded,
            ];
            for ids in [&clientbound[..], &serverbound[..]] {
                let mut seen = BTreeSet::new();
                for &id in ids.iter().flatten() {
                    assert!(
                        id >= 0 && seen.insert(id),
                        "protocol {} id {:#x}",
                        p.number,
                        id
                    );
                }
            }
        }
    }

    #[test]
    fn legacy_zero_keep_alive_and_patch_shifts() {
        for n in [4, 5, 47] {
            let p = by_number(n).unwrap();
            assert_eq!((p.keep_alive, p.send_keep_alive), (0, 0));
            assert_eq!((p.join, p.disconnect, p.position), (1, 0x40, 8));
            assert_eq!((p.move_position_look, p.settings), (6, 0x15));
        }
        // Never infer intermediate values. IDs can move in both directions.
        for (n, position, send, movement, settings) in [
            (107, 0x2e, 0x0b, 0x0d, 4),
            (335, 0x2e, 0x0c, 0x0f, 5),
            (338, 0x2f, 0x0b, 0x0e, 4),
            (485, 0x35, 0x0f, 0x12, 5),
            (754, 0x34, 0x10, 0x13, 5),
            (755, 0x38, 0x0f, 0x12, 5),
            (759, 0x36, 0x11, 0x14, 7),
            (760, 0x39, 0x12, 0x15, 8),
            (761, 0x38, 0x11, 0x14, 7),
        ] {
            let p = by_number(n).unwrap();
            assert_eq!(
                (
                    p.position,
                    p.send_keep_alive,
                    p.move_position_look,
                    p.settings
                ),
                (position, send, movement, settings),
                "protocol {}",
                n
            );
        }
    }

    #[test]
    fn changes_in_the_play_configuration_and_batch_controls() {
        for (n, start, ack, finished, received, pong) in [
            (764, 0x65, 0x0b, 0x0c, 0x07, 0x23),
            (765, 0x67, 0x0b, 0x0c, 0x07, 0x24),
            (766, 0x69, 0x0c, 0x0c, 0x08, 0x27),
            (768, 0x70, 0x0e, 0x0c, 0x09, 0x29),
            (769, 0x70, 0x0e, 0x0c, 0x09, 0x2b),
            (770, 0x6f, 0x0e, 0x0b, 0x09, 0x2b),
            (771, 0x6f, 0x0f, 0x0b, 0x0a, 0x2c),
            (774, 0x74, 0x0f, 0x0b, 0x0a, 0x2c),
        ] {
            let p = by_number(n).unwrap();
            assert_eq!(p.start_configuration, Some(start));
            assert_eq!(p.acknowledge_configuration, Some(ack));
            assert_eq!(p.chunk_batch_finished, Some(finished));
            assert_eq!(p.chunk_batch_received, Some(received));
            assert_eq!(p.pong, Some(pong));
        }
    }

    #[test]
    fn release_26_play_ids_in_both_directions() {
        for (n, clientbound) in [
            (775, [0x31, 0x2c, 0x20, 0x48, 0x3d, 0x76, 0x0b]),
            (776, [0x31, 0x2c, 0x20, 0x48, 0x3d, 0x76, 0x0b]),
            (777, [0x32, 0x2d, 0x20, 0x49, 0x3e, 0x78, 0x0b]),
            (778, [0x33, 0x2e, 0x21, 0x4a, 0x3f, 0x79, 0x0c]),
        ] {
            let p = by_number(n).unwrap();
            assert_eq!(
                [
                    p.join,
                    p.keep_alive,
                    p.disconnect,
                    p.position,
                    p.ping.unwrap(),
                    p.start_configuration.unwrap(),
                    p.chunk_batch_finished.unwrap(),
                ],
                clientbound
            );
            assert_eq!(
                [
                    p.send_keep_alive,
                    p.move_position_look,
                    p.settings,
                    p.teleport_confirm.unwrap(),
                    p.pong.unwrap(),
                    p.acknowledge_configuration.unwrap(),
                    p.chunk_batch_received.unwrap(),
                    p.player_loaded.unwrap(),
                ],
                [0x1c, 0x1f, 0x0e, 0x00, 0x2d, 0x10, 0x0b, 0x2c]
            );
        }
    }
}
