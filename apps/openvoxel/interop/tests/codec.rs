use std::io::{self, Read};
use voxel_link::wire::{Decoder, Encoder, Fields, MAX_BODY, MAX_FRAME, put_string, put_var};

struct Fragment<'a> {
    bytes: &'a [u8],
    width: usize,
}
impl Read for Fragment<'_> {
    fn read(&mut self, target: &mut [u8]) -> io::Result<usize> {
        let n = target.len().min(self.width);
        self.bytes.read(&mut target[..n])
    }
}

#[test]
fn signed_integers_and_overflow() {
    for (number, bytes) in [
        (0, &[0][..]),
        (127, &[127]),
        (128, &[128, 1]),
        (255, &[255, 1]),
        (i32::MAX, &[255, 255, 255, 255, 7]),
        (i32::MIN, &[128, 128, 128, 128, 8]),
        (-1, &[255, 255, 255, 255, 15]),
    ] {
        let mut encoded = vec![];
        put_var(&mut encoded, number);
        assert_eq!(encoded, bytes);
        let mut input = Fields(&encoded);
        assert_eq!(input.var().unwrap(), number);
        input.end().unwrap();
    }
    for bad in [&[][..], &[128], &[255; 6], &[128, 128, 128, 128, 16]] {
        assert!(Fields(bad).var().is_err());
    }
    let mut seed = 13_u32;
    let mut buffer = vec![];
    for _ in 0..100_000 {
        seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
        buffer.clear();
        put_var(&mut buffer, seed as i32);
        assert_eq!(Fields(&buffer).var().unwrap(), seed as i32);
    }
}

#[test]
fn strings_and_widths() {
    let mut bytes = vec![];
    put_string(&mut bytes, "北🌱").unwrap();
    assert_eq!(Fields(&bytes).string(3).unwrap(), "北🌱");
    assert!(Fields(&bytes).string(2).is_err());
    assert!(Fields(&[1, 255]).string(4).is_err());
    assert!(Fields(&[4, 1]).string(4).is_err());
    assert!(Fields(&[2]).flag().is_err());
    assert!(Fields(&[1]).end().is_err());
    assert!(Fields(&[255, 255, 255, 255, 15]).length(65535).is_err());
}

#[test]
fn partial_and_coalesced_reads_with_a_state_change() {
    let mut out = Encoder::default();
    let mut wire = vec![];
    let payloads: Vec<_> = [
        0_usize, 1, 126, 127, 128, 254, 255, 256, 300, 16383, 16384, 180000, 12, 1,
    ]
    .into_iter()
    .map(|len| (0..len).map(|i| (i % 251) as u8).collect::<Vec<_>>())
    .collect();
    for threshold in [None, Some(256), Some(0), Some(2), None] {
        for bytes in &payloads {
            wire.extend_from_slice(out.encode(1, bytes, threshold).unwrap());
        }
    }
    for width in [1, 3, 64, 32768, wire.len()] {
        let mut source = Fragment {
            bytes: &wire,
            width,
        };
        let mut decoder = Decoder::default();
        for threshold in [None, Some(256), Some(0), Some(2), None] {
            for bytes in &payloads {
                let packet = decoder.read(&mut source, threshold).unwrap();
                assert_eq!(packet.id, 1);
                assert_eq!(packet.data, bytes);
            }
        }
        assert!(source.bytes.is_empty());
        assert_eq!(decoder.frames, (5 * payloads.len()) as u64);
    }
}

#[test]
fn malformed_input_is_bounded() {
    let mut codec = Decoder::default();
    let mut reject = |mut bytes: &[u8], threshold: Option<usize>| {
        assert!(codec.read(&mut bytes, threshold).is_err(), "{bytes:?}");
    };
    reject(&[0], None);
    reject(&[0x80, 0x80, 0x80, 0], None);
    reject(&[3, 0], None);
    reject(&[1, 0x80], None);
    reject(&[5, 0xff, 0xff, 0xff, 0xff, 15], None);
    reject(&[1, 0], Some(5));
    reject(&[2, 2, 0], Some(3));
    reject(&[3, 2, 0, 1], Some(1));
    let mut giant = vec![4];
    put_var(&mut giant, (MAX_BODY + 1) as i32);
    reject(&giant, Some(0));
    let mut writer = Encoder::default();
    let original = writer.encode(0x25, &[77; 80], Some(0)).unwrap().to_vec();
    for i in 0..original.len() {
        reject(&original[..i], Some(0));
    }
    for size in [5, 80, 82] {
        let mut wrong = original.clone();
        wrong[1] = size;
        reject(&wrong, Some(0));
    }
    let mut trailing = original.clone();
    trailing[0] += 1;
    trailing.push(0);
    reject(&trailing, Some(0));
    let mut corrupt = original.clone();
    *corrupt.last_mut().unwrap() ^= 1;
    reject(&corrupt, Some(0));
    assert_eq!(codec.frames, 0);
    assert_eq!(
        codec.read(&mut &original[..], Some(0)).unwrap().data,
        &[77; 80]
    );
}

#[test]
fn boundary_lengths_and_external_zlib_frame() {
    let mut out = Encoder::default();
    let mut incoming = Decoder::default();
    assert!(out.encode(-1, &[], None).is_err());
    assert!(out.encode(0, &vec![1; MAX_FRAME], None).is_err());
    let payload = vec![7; MAX_FRAME - 1];
    let mut wire = out.encode(0, &payload, None).unwrap();
    assert_eq!(&wire[..3], &[255, 255, 127]);
    assert_eq!(incoming.read(&mut wire, None).unwrap().data, payload);
    let giant = vec![32; MAX_BODY - 1];
    let mut compressed = out.encode(1, &giant, Some(8)).unwrap();
    assert_eq!(incoming.read(&mut compressed, Some(8)).unwrap().data, giant);
    assert!(out.encode(256, &giant, Some(8)).is_err());
    // A stored, uncompressed DEFLATE block carrying ID 0 and no payload.
    let stored = [13_u8, 1, 0x78, 0x01, 1, 1, 0, 254, 255, 0, 0, 1, 0, 1];
    let packet = incoming.read(&mut &stored[..], Some(1)).unwrap();
    assert_eq!(packet.id, 0);
    assert!(packet.data.is_empty());
}

// The ordinary signed VarInt reader is the oracle for the packet ID shortcut.
// Check every two-byte body, including continuations, against both envelopes.
#[test]
fn packet_ids_and_remaining_bytes_match_the_general_field_reader() {
    let mut decoder = Decoder::default();
    let mut good = 0;
    for first in 0..=255u8 {
        for second in 0..=255u8 {
            let body = [first, second];
            let mut cursor = Fields(&body);
            let expected = cursor.var().map(|id| (id, cursor.0));
            for (frame, threshold) in [
                (&[2, first, second][..], None),
                (&[3, 0, first, second][..], Some(256)),
            ] {
                let mut source = frame;
                let parsed = decoder.read(&mut source, threshold);
                match &expected {
                    Ok((id, rest)) => {
                        let packet = parsed.unwrap();
                        assert_eq!((packet.id, packet.data), (*id, *rest));
                        good += 1;
                    }
                    Err(error) => {
                        let actual = parsed.expect_err("expected a truncated ID");
                        assert_eq!(actual.kind(), error.kind());
                        assert_eq!(actual.to_string(), error.to_string());
                    }
                }
                assert!(source.is_empty());
                assert_eq!((decoder.frames, decoder.body_bytes), (good, good * 2));
            }
        }
    }
    assert_eq!(good, 98_304);
}

#[test]
fn compressed_and_plain_ids_cross_the_single_byte_boundary() {
    let mut encoder = Encoder::default();
    let mut decoder = Decoder::default();
    let mut bytes = 0;
    for threshold in [Some(1), None, Some(256)] {
        for id in (0..=128).chain([255, 16_383, 16_384, 1 << 21, 1 << 28, i32::MAX]) {
            let data = [0x80, 0, 255];
            let mut wire = encoder.encode(id, &data, threshold).unwrap();
            let decoded = decoder.read(&mut wire, threshold).unwrap();
            assert_eq!((decoded.id, decoded.data), (id, data.as_slice()));
            assert!(wire.is_empty());
            let mut prefix = vec![];
            put_var(&mut prefix, id);
            bytes += (prefix.len() + data.len()) as u64;
            assert_eq!(decoder.body_bytes, bytes);
        }
    }
    assert_eq!(decoder.frames, 405);
}
