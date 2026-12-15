//! Complete, independent zlib frames must fit both the byte and history bounds.
#![forbid(unsafe_code)]
use std::io::ErrorKind;
use voxel_link::wire::{Decoder, Encoder, Fields, MAX_BODY, MAX_FRAME, put_var};

fn compressed(payload: &[u8]) -> Vec<u8> {
    let mut encoder = Encoder::default();
    let frame = encoder.encode(63, payload, Some(1)).unwrap();
    let mut src = Fields(frame);
    let outer = src.length(MAX_FRAME).unwrap();
    assert_eq!(outer, src.0.len());
    assert_eq!(src.length(MAX_BODY).unwrap(), payload.len() + 1);
    src.0.to_vec()
}

fn envelope(expected: usize, stream: &[u8]) -> Vec<u8> {
    let mut frame = vec![];
    put_var(&mut frame, expected as i32);
    frame.extend_from_slice(stream);
    let mut wire = vec![];
    put_var(&mut wire, frame.len() as i32);
    wire.extend_from_slice(&frame);
    wire
}

fn reject(decoder: &mut Decoder, declared: usize, compressed: &[u8]) {
    let before = (decoder.frames, decoder.body_bytes);
    let wire = envelope(declared, compressed);
    let err = decoder.read(&mut &wire[..], Some(1)).unwrap_err();
    assert_eq!(err.kind(), ErrorKind::InvalidData);
    assert_eq!((decoder.frames, decoder.body_bytes), before);
}

fn accept(decoder: &mut Decoder, data: &[u8], compressed: &[u8]) {
    let wire = envelope(data.len() + 1, compressed);
    let mut input = &wire[..];
    let packet = decoder.read(&mut input, Some(data.len() + 1)).unwrap();
    assert_eq!(packet.id, 63);
    assert_eq!(packet.data, data);
    assert!(input.is_empty());
}

#[test]
fn zlib_header_checksum_end_marker_and_packet_boundaries_are_required() {
    let payload = [17; 2047];
    let expected = payload.len() + 1;
    let stream = compressed(&payload);
    let mut decoder = Decoder::default();
    accept(&mut decoder, &payload, &stream);
    for i in [0, 1, stream.len() - 4, stream.len() - 1] {
        let mut changed = stream.clone();
        changed[i] ^= 1;
        reject(&mut decoder, expected, &changed);
    }
    for cut in 0..stream.len() {
        reject(&mut decoder, expected, &stream[..cut]);
    }
    reject(&mut decoder, expected, &stream[2..stream.len() - 4]);
    reject(&mut decoder, expected, &[&stream[..], &[0]].concat());
    reject(&mut decoder, expected, &stream.repeat(2));
    for declared in [1, expected - 2, expected - 1, expected + 1, MAX_BODY + 1] {
        reject(&mut decoder, declared, &stream);
    }
    accept(&mut decoder, &payload, &stream);
    assert_eq!((decoder.frames, decoder.body_bytes), (2, 4096));
}

#[test]
fn independent_zlib_frames_grow_shrink_and_obey_the_output_limit() {
    let mut decoder = Decoder::default();
    let mut bytes = 0;
    let widths = [256, 2048, 65536, 2, MAX_BODY, 511, 512, 128];
    for (i, size) in widths.into_iter().enumerate() {
        let data = vec![i as u8 + 1; size - 1];
        let stream = compressed(&data);
        let frame = envelope(size, &stream);
        let err = decoder.read(&mut &frame[..], Some(size + 1)).unwrap_err();
        assert_eq!(err.kind(), ErrorKind::InvalidData);
        // Declared size, not previously reserved capacity, bounds this frame.
        reject(&mut decoder, 1, &stream);
        accept(&mut decoder, &data, &stream);
        bytes += size as u64;
        assert_eq!(decoder.body_bytes, bytes);
    }
    assert_eq!(decoder.frames, widths.len() as u64);
}
