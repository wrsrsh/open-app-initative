//! Exact length and ID bytes when crossing from plain to compressed framing.
#![forbid(unsafe_code)]

use voxel_link::wire::{Encoder, MAX_FRAME};

#[test]
fn body_length_includes_every_id_byte_and_a_separate_plain_marker() {
    let cases: &[(i32, &[u8])] = &[
        (0, &[0]),
        (127, &[127]),
        (128, &[128, 1]),
        (16383, &[255, 127]),
        (16384, &[128, 128, 1]),
        (2097151, &[255, 255, 127]),
        (2097152, &[128, 128, 128, 1]),
        (268435455, &[255, 255, 255, 127]),
        (268435456, &[128, 128, 128, 128, 1]),
        (i32::MAX, &[255, 255, 255, 255, 7]),
    ];
    let mut tx = Encoder::default();
    for &(id, encoded) in cases {
        let data = vec![42; 127 - encoded.len()];
        let plain = [&[127][..], encoded, &data].concat();
        assert_eq!(tx.encode(id, &data, None).unwrap(), plain);
        let wrapped = [&[128, 1, 0][..], encoded, &data].concat();
        assert_eq!(tx.encode(id, &data, Some(128)).unwrap(), wrapped);
        let compressed = tx.encode(id, &data, Some(127)).unwrap().to_vec();
        assert_eq!(compressed[1], 127);
        assert_eq!(compressed.len(), compressed[0] as usize + 1);
        // Neither a plain write nor the previous deflate stream can affect a retry.
        assert_eq!(tx.encode(id, &data, None).unwrap(), plain);
        assert_eq!(tx.encode(id, &data, Some(0)).unwrap(), compressed);
    }
}

#[test]
fn final_plain_frame_limit_accounts_for_the_marker() {
    let mut tx = Encoder::default();
    let body = vec![5; MAX_FRAME - 2];
    let frame = tx.encode(128, &body, None).unwrap();
    assert_eq!(&frame[..5], &[255, 255, 127, 128, 1]);
    assert!(tx.encode(128, &body, Some(MAX_FRAME + 1)).is_err());
    let frame = tx.encode(128, &body[1..], Some(MAX_FRAME + 1)).unwrap();
    assert_eq!(&frame[..6], &[255, 255, 127, 0, 128, 1]);
}
