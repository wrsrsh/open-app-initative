//! Explicit protocol transition tests. The scripts stop at configuration,
//! so they are never counted as completed server joins.
use std::io::{self, Write};
use std::net::{TcpListener, TcpStream};
use std::thread;
use std::time::Duration;
use voxel_link::session::{Until, join};
use voxel_link::transport::Endpoint;
use voxel_link::versions::by_number;
use voxel_link::wire::{Decoder, Encoder, put_string, put_var};

fn exchange<F>(version: i32, test: F) -> io::Error
where
    F: FnOnce(TcpStream, &mut Decoder, &mut Encoder) + Send,
{
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap();
    thread::scope(|scope| {
        let server = scope.spawn(move || {
            let (mut peer, addr) = listener.accept().unwrap();
            assert!(addr.ip().is_loopback());
            peer.set_read_timeout(Some(Duration::from_secs(3))).unwrap();
            peer.set_write_timeout(Some(Duration::from_secs(3)))
                .unwrap();
            let mut rx = Decoder::default();
            let mut tx = Encoder::default();
            let handshake = rx.read(&mut peer, None).unwrap();
            assert_eq!(handshake.id, 0);
            assert_eq!(handshake.data.last(), Some(&2));
            let login = rx.read(&mut peer, None).unwrap();
            assert_eq!(login.id, 0);
            assert_eq!(&login.data[..5], b"\x04Dawn");
            assert_eq!(login.data.len(), 21);
            test(peer, &mut rx, &mut tx);
        });
        let answer = join(
            Endpoint::local(addr, Duration::from_secs(3)).unwrap(),
            by_number(version).unwrap(),
            "Dawn",
            Until::KeepAlive,
        );
        server.join().unwrap();
        answer.unwrap_err()
    })
}

fn success(version: i32, flags: u8) -> Vec<u8> {
    let mut packet = vec![0x91; 16];
    put_string(&mut packet, "Dawn").unwrap();
    put_var(&mut packet, 0);
    if version >= 776 {
        packet.extend_from_slice(&[0x82; 16]);
    }
    if version >= 778 {
        packet.push(flags);
    }
    packet
}

fn assert_packet(
    peer: &mut TcpStream,
    rx: &mut Decoder,
    compression: Option<usize>,
    id: i32,
    data: &[u8],
) {
    let packet = rx.read(peer, compression).unwrap();
    assert_eq!(packet.id, id);
    assert_eq!(packet.data, data);
}

#[test]
fn explicit_options_ack_uses_previous_framing_even_when_coalesced() {
    for (stage, flags) in [(None, 2), (Some(0), 2), (Some(256), 2), (Some(3), 0)] {
        let error = exchange(778, move |mut stream, rx, tx| {
            let mut send = vec![];
            if let Some(n) = stage {
                let mut payload = vec![];
                put_var(&mut payload, n);
                send.extend_from_slice(tx.encode(3, &payload, None).unwrap());
            }
            send.extend_from_slice(tx.encode(6, &[flags], None).unwrap());
            let active = if flags == 2 {
                Some(stage.unwrap_or(0) as usize)
            } else {
                None
            };
            send.extend_from_slice(tx.encode(2, &success(778, 0), active).unwrap());
            send.extend_from_slice(tx.encode(4, &77_i64.to_be_bytes(), active).unwrap());
            send.extend_from_slice(tx.encode(2, &[8, 0, 0], active).unwrap()); // stop in configuration
            stream.write_all(&send).unwrap();
            assert_packet(&mut stream, rx, None, 5, &[]);
            assert_packet(&mut stream, rx, active, 3, &[]);
            assert_eq!(rx.read(&mut stream, active).unwrap().id, 0);
            assert_packet(&mut stream, rx, active, 4, &77_i64.to_be_bytes());
        });
        assert_eq!(error.to_string(), "disconnected during configuration");
    }
}

#[test]
fn activation_at_login_success_and_shifted_registry_ids() {
    for version in [775, 776, 777, 778] {
        let error = exchange(version, move |mut stream, rx, tx| {
            let mut send = tx.encode(3, &[0], None).unwrap().to_vec();
            let old = if version == 778 { None } else { Some(0) };
            send.extend_from_slice(tx.encode(2, &success(version, 2), old).unwrap());
            let shift = i32::from(version >= 777);
            let active = Some(0);
            if shift == 1 {
                // A tags packet must not cause a known packs acknowledgement.
                send.extend_from_slice(tx.encode(14, &[0], active).unwrap());
            }
            let mut packs = vec![1];
            for field in ["local", "test", "1"] {
                put_string(&mut packs, field).unwrap();
            }
            send.extend_from_slice(tx.encode(14 + shift, &packs, active).unwrap());
            send.extend_from_slice(tx.encode(5, &123_i32.to_be_bytes(), active).unwrap());
            send.extend_from_slice(tx.encode(19 + shift, &[0], active).unwrap());
            stream.write_all(&send).unwrap();
            assert_packet(&mut stream, rx, old, 3, &[]);
            assert_eq!(rx.read(&mut stream, active).unwrap().id, 0);
            assert_packet(&mut stream, rx, active, 7, &[0]);
            assert_packet(&mut stream, rx, active, 5, &123_i32.to_be_bytes());
            assert!(
                rx.read(&mut stream, active).is_err(),
                "must not accept terms automatically"
            );
        });
        assert!(error.to_string().contains("manual acceptance"));
    }
}

#[test]
fn denied_or_unsupported_options_stop_the_session() {
    for flags in [1, 3, 4, 8, 128] {
        let error = exchange(778, move |mut s, rx, tx| {
            s.write_all(tx.encode(6, &[flags], None).unwrap()).unwrap();
            assert!(rx.read(&mut s, None).is_err());
        });
        if flags < 4 {
            assert_eq!(error.kind(), io::ErrorKind::PermissionDenied);
        } else {
            assert_eq!(error.kind(), io::ErrorKind::InvalidData);
        }
    }
    let error = exchange(775, |mut s, rx, tx| {
        s.write_all(tx.encode(1, &[], None).unwrap()).unwrap();
        assert!(rx.read(&mut s, None).is_err());
    });
    assert_eq!(error.kind(), io::ErrorKind::PermissionDenied);
}

#[test]
fn a_truncated_session_id_and_wrong_profile_are_rejected() {
    for (version, body) in [
        (776, success(775, 0)),
        (778, success(777, 0)),
        (777, vec![0; 17]),
    ] {
        let error = exchange(version, move |mut s, rx, tx| {
            s.write_all(tx.encode(2, &body, None).unwrap()).unwrap();
            assert!(rx.read(&mut s, None).is_err());
        });
        assert_eq!(error.kind(), io::ErrorKind::InvalidData);
    }
}
