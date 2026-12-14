use std::io::ErrorKind;
use voxel_link::play_entry::{Entry, parse, validate_reason_nbt};
use voxel_link::versions::PROTOCOLS;

// Synthetic payloads encoded outside this crate by the independent schema
// serializers listed in docs/play-entry.md. Only the Play packet body remains.
// Group IDs that produce identical bytes for these exact input values.
const CASES: &[(&[i32], &str)] = &[
    (&[4, 5], "ffffffef09ff02170764656661756c74"),
    (&[47, 107], "ffffffef09ff02170764656661756c7401"),
    (
        &[108, 109, 110, 210, 315, 316, 335, 338, 340, 393, 401, 404],
        "ffffffef09ffffffff02170764656661756c7401",
    ),
    (
        &[477, 480, 485, 490, 498],
        "ffffffef09ffffffff170764656661756c740c01",
    ),
    (
        &[573, 575, 578],
        "ffffffef09ffffffff0000000000000003170764656661756c740c0100",
    ),
    (
        &[735, 736],
        "ffffffef09ff0203693a6103693a620a0000080001780001790003693a7403693a620000000000000003170c01000001",
    ),
    (
        &[751, 753, 754, 755, 756],
        "ffffffef0101ff0203693a6103693a620a000008000178000179000a00000300017a000000070003693a620000000000000003170c01000001",
    ),
    (
        &[757, 758],
        "ffffffef0101ff0203693a6103693a620a000008000178000179000a00000300017a000000070003693a620000000000000003170c0901000001",
    ),
    (
        &[759, 760, 761, 762],
        "ffffffef0101ff0203693a6103693a620a0000080001780001790003693a7403693a620000000000000003170c09010000010103693a61000000c000001000",
    ),
    (
        &[763],
        "ffffffef0101ff0203693a6103693a620a0000080001780001790003693a7403693a620000000000000003170c09010000010103693a61000000c000001000ac02",
    ),
    (
        &[764, 765],
        "ffffffef010203693a6103693a62170c0901000103693a7403693a62000000000000000301ff00010103693a61000000c000001000ac02",
    ),
    (
        &[766, 767],
        "ffffffef010203693a6103693a62170c090100010703693a62000000000000000301ff00010103693a61000000c000001000ac0200",
    ),
    (
        &[768, 769, 770, 771, 772, 773, 774, 775],
        "ffffffef010203693a6103693a62170c090100010703693a62000000000000000301ff00010103693a61000000c000001000ac02fbffffff0f00",
    ),
    (
        &[776, 777],
        "ffffffef010203693a6103693a62170c090100010703693a62000000000000000301ff00010103693a61000000c000001000ac02fbffffff0f0100",
    ),
    (
        &[778],
        "ffffffef010203693a6103693a62170c090100010703693a620100010103693a61000000c000001000ac02fbffffff0f0100",
    ),
];

fn bytes(hex: &str) -> Vec<u8> {
    assert!(hex.len().is_multiple_of(2));
    (0..hex.len())
        .step_by(2)
        .map(|pos| u8::from_str_radix(&hex[pos..pos + 2], 16).unwrap())
        .collect()
}

fn sample(number: i32) -> Vec<u8> {
    bytes(
        CASES
            .iter()
            .find(|(ids, _)| ids.contains(&number))
            .unwrap()
            .1,
    )
}

#[test]
fn external_vectors_cover_the_exact_release_table() {
    let mut visited = Vec::new();
    for &(ids, hex) in CASES {
        let packet = bytes(hex);
        for &number in ids {
            visited.push(number);
            let expected = Entry {
                entity: -17,
                game_mode: 1,
                hardcore: true,
                dimension: match number {
                    ..=578 => Some(-1),
                    766.. => Some(7),
                    _ => None,
                },
                view_distance: (number >= 477).then_some(12),
                simulation_distance: (number >= 757).then_some(9),
            };
            assert_eq!(
                parse(number, &packet).unwrap_or_else(|err| panic!("{number}: {err}")),
                expected,
                "{number}"
            );
        }
    }
    let mut registered: Vec<_> = PROTOCOLS.iter().map(|row| row.number).collect();
    visited.sort_unstable();
    registered.sort_unstable();
    assert_eq!(visited, registered);
}

#[test]
fn entry_requires_exact_packet_boundaries() {
    for &(ids, hex) in CASES {
        let mut packet = bytes(hex);
        for &number in ids {
            for end in 0..packet.len() {
                assert!(
                    parse(number, &packet[..end]).is_err(),
                    "accepted {number} prefix {end}"
                );
            }
            packet.push(0);
            assert!(parse(number, &packet).is_err(), "accepted {number} suffix");
            packet.pop();
        }
    }
    for number in [-1, 0, 29, 106, 750, 779, i32::MAX] {
        assert_eq!(
            parse(number, &sample(778)).unwrap_err().kind(),
            ErrorKind::Unsupported
        );
    }
}

fn require_invalid(number: i32, index: usize, value: u8) {
    let mut packet = sample(number);
    assert_ne!(packet[index], value);
    packet[index] = value;
    assert!(
        parse(number, &packet).is_err(),
        "accepted {number} byte {index} = {value}"
    );
}

#[test]
fn packed_modes_classic_lengths_and_named_roots() {
    require_invalid(4, 4, 0x10);
    require_invalid(5, 6, 4);
    require_invalid(47, 8, 17);
    require_invalid(107, 9, 0xff);
    require_invalid(108, 12, 0xff);
    require_invalid(735, 5, 4);
    require_invalid(751, 4, 3);
    require_invalid(751, 5, 8);
    require_invalid(755, 6, 0xfe);
    require_invalid(759, 7, 100);
    for number in [735, 751, 758, 759, 763] {
        let mut packet = sample(number);
        let root = packet.windows(3).position(|b| b == [10, 0, 0]).unwrap();
        require_invalid(number, root, 8);
        require_invalid(number, root + 1, 0xff);
        // A named compound must consume its name before reading children.
        packet.splice(root + 1..root + 3, [0, 2, b'r', b'1']);
        parse(number, &packet).unwrap();
        let end = packet
            .windows(4)
            .position(|b| b == [0, 1, b'y', 0])
            .unwrap()
            + 3;
        packet.remove(end);
        assert!(parse(number, &packet).is_err());
    }
}

#[test]
fn configured_counts_names_flags_and_mode_changes() {
    for number in [764, 765, 766, 767, 768, 775, 776, 777, 778] {
        require_invalid(number, 4, 2);
        require_invalid(number, 5, 120);
        require_invalid(number, 7, 0xff);
        require_invalid(number, 7, 0);
        for flag in [17, 18, 19] {
            require_invalid(number, flag, 2);
        }
        for index in [14, 15, 16] {
            let mut packet = sample(number);
            packet.splice(index..=index, bytes("ffffffff0f"));
            assert!(
                parse(number, &packet).is_err(),
                "negative count in {number}"
            );
        }
        let game = match number {
            764 | 765 => 36,
            778 => 25,
            _ => 33,
        };
        require_invalid(number, game, 4);
        require_invalid(number, game + 1, 5);
        let dead = game + if number == 778 { 3 } else { 4 };
        require_invalid(number, dead, 7);
        let mut packet = sample(number);
        packet.splice(dead..dead + 13, [0]);
        parse(number, &packet).unwrap_or_else(|err| panic!("absent death {number}: {err}"));
        packet[dead] = 1;
        assert!(parse(number, &packet).is_err());
    }
    let mut modern = sample(778);
    modern[26] = 4; // previous mode 3, offset by one
    parse(778, &modern).unwrap();
    modern.splice(20..=20, bytes("ac02"));
    assert_eq!(parse(778, &modern).unwrap().dimension, Some(300));
    modern.splice(20..22, bytes("ffffffff0f"));
    assert!(parse(778, &modern).is_err());
    for number in [766, 768, 775, 776, 777, 778] {
        let len = sample(number).len();
        require_invalid(number, len - 1, 2);
        if number >= 776 {
            require_invalid(number, len - 2, 2);
        }
    }
    assert!(parse(775, &sample(776)).is_err());
    assert!(parse(777, &sample(778)).is_err());
    assert!(parse(778, &sample(777)).is_err());
}

#[test]
fn nonconstant_lengths_and_no_world_or_death_list() {
    let mut packet = sample(778);
    packet.splice(28..41, [0]);
    packet.splice(5..14, [0]);
    parse(778, &packet).unwrap();
    let mut many = vec![0x80, 1]; // 128 worlds
    for _ in 0..128 {
        many.extend([3, b'i', b':', b'w']);
    }
    packet.splice(5..=5, many);
    parse(778, &packet).unwrap();
    packet.splice(5..7, [0xff, 0xff, 0xff, 0xff, 0x7f]);
    assert!(parse(778, &packet).is_err());
}

#[test]
fn disconnect_supports_unnamed_strings_lists_and_compounds() {
    for hex in [
        "080000", // empty text
        "0800026f6b",
        "080008c080eda0bdedb880", // modified UTF-8 NUL and a surrogate pair
        "080004f09f9880",         // peer emitting standard supplementary UTF-8
        "0a0800047465787400026f6b00",
        "090800000002000161000162",
        "090a000000010800047465787400026f6b00",
        "090900000001080000000100026f6b",
        "0a090000000000000000", // empty list with TAG_End element marker
    ] {
        let mut body = bytes(hex);
        validate_reason_nbt(&body).unwrap_or_else(|err| panic!("{hex}: {err}"));
        for end in 0..body.len() {
            assert!(
                validate_reason_nbt(&body[..end]).is_err(),
                "{hex} prefix {end}"
            );
        }
        body.push(0);
        assert!(validate_reason_nbt(&body).is_err(), "{hex} suffix");
    }
}

#[test]
fn compound_handles_every_tag_and_lists_of_variable_sized_items() {
    let mut packet = vec![10];
    for (tag, width) in [(1, 1), (2, 2), (3, 4), (4, 8), (5, 4), (6, 8)] {
        packet.extend([tag, 0, 1, b'a' + tag]);
        packet.extend(vec![0x01; width]);
        packet.extend([9, 0, 1, b'j' + tag, tag, 0, 0, 0, 2]);
        packet.extend(vec![0x02; 2 * width]);
    }
    for (tag, width) in [(7, 1), (11, 4), (12, 8)] {
        packet.extend([tag, 0, 1, b'0' + tag, 0, 0, 0, 1]);
        packet.extend(vec![3; width]);
        packet.extend([9, 0, 1, b'A' + tag, tag, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 1]);
        packet.extend(vec![4; width]);
    }
    packet.extend(bytes(
        "09000565787472610a0000000208000474657874000178000800047465787400017900",
    ));
    packet.push(0);
    validate_reason_nbt(&packet).unwrap();
    for end in 0..packet.len() {
        assert!(
            validate_reason_nbt(&packet[..end]).is_err(),
            "accepted tag prefix {end}"
        );
    }
}

#[test]
fn reject_invalid_component_structure_and_unbounded_lengths() {
    for hex in [
        "",
        "00",
        "0101",
        "0300000001", // no component
        "0a000000",
        "0a0d000000", // named root or unknown member
        "080001c0",
        "080002c181",
        "080003e08080",
        "080004f4908080",
        "0a080001fe000000",
        "09000000000100",
        "09010000000100",
        "090d0000000100",
        "0908ffffffff",
        "0a070000ffffffff00",
        "0a0b00007fffffff00",
        "0a0c00007fffffff00",
        "0a090000067fffffff00",
        "0a090000087fffffff00",
        "0a090000000000000100", // positive count of TAG_End
    ] {
        assert!(validate_reason_nbt(&bytes(hex)).is_err(), "accepted {hex}");
    }
}

#[test]
fn nesting_budget_applies_to_compounds_and_lists() {
    for depth in [1, 64, 65, 50_000] {
        let mut nested = vec![10];
        for _ in 1..depth {
            nested.extend([10, 0, 0]);
        }
        nested.extend(vec![0; depth]);
        let mut lists = vec![9];
        for _ in 1..depth {
            lists.extend([9, 0, 0, 0, 1]);
        }
        lists.extend([8, 0, 0, 0, 1, 0, 1, b'h']);
        for data in [nested, lists] {
            assert_eq!(
                validate_reason_nbt(&data).is_ok(),
                depth <= 64,
                "depth {depth}"
            );
        }
    }
}

#[test]
fn packet_and_string_budgets_have_real_boundaries() {
    use voxel_link::wire::MAX_BODY;
    // Anonymous compound with one byte array. The array data and compound end
    // are all zero. An extra byte here belongs to the array, not a suffix.
    for size in [MAX_BODY, MAX_BODY + 1] {
        let mut reason = vec![10, 7, 0, 0];
        reason.extend(((size - 9) as i32).to_be_bytes());
        reason.resize(size, 0);
        assert_eq!(validate_reason_nbt(&reason).is_ok(), size == MAX_BODY);
    }
    let mut name = sample(4);
    name.truncate(8);
    name.push(16);
    name.extend([b'a'; 16]);
    parse(4, &name).unwrap();
    name[8] = 17;
    name.push(b'b');
    assert!(parse(4, &name).is_err());
    let mut supplementary = sample(4);
    supplementary.truncate(8);
    supplementary.push(32);
    supplementary.extend("😀".repeat(8).as_bytes());
    parse(4, &supplementary).unwrap();
    supplementary[8] = 36;
    supplementary.extend("😀".as_bytes());
    assert!(parse(4, &supplementary).is_err());
}
