use crate::{
    math::Seed,
    yard::{Course, Kind::*, Pad},
};

pub const TITLES: [&str; 4] = ["Sunfish Pier", "Paper Peaks", "Mango Drift", "Lantern Loop"];

pub fn trail(index: usize) -> Course {
    let p = Pad::new;
    let pads = match index {
        1 => vec![
            p(Start, 0, 26, 0, 8, 7, 3),
            p(Deck, 0, 18, 2, 5, 5, 2),
            p(Paper, -3, 12, 3, 5, 4, 6).ribbon(),
            p(Paper, -6, 6, 4, 5, 4, 6),
            p(Flag, -6, 0, 5, 6, 5, 3),
            p(Draft, -5, -7, 5, 5, 5, 1),
            p(Deck, 0, -13, 12, 5, 5, 2).ribbon(),
            p(Shuttle, 6, -20, 12, 5, 4, 4),
            p(Spring, 9, -27, 12, 5, 5, 5),
            p(Flag, 11, -36, 18, 6, 6, 3),
            p(Shuttle, 7, -43, 18, 4, 5, 4).ribbon(),
            p(Deck, 3, -49, 16, 4, 4, 2),
            p(Gate, 1, -56, 16, 8, 7, 5),
        ],
        2 => vec![
            p(Start, -9, 32, 0, 8, 7, 2),
            p(Boost, -9, 24, 0, 6, 5, 1),
            p(Deck, -7, 14, 1, 5, 5, 0).ribbon(),
            p(Shuttle, -4, 7, 2, 4, 4, 3),
            p(Flag, 1, 1, 2, 6, 6, 2),
            p(Spring, 5, -5, 2, 4, 4, 5),
            p(Deck, 9, -13, 9, 5, 6, 0).ribbon(),
            p(Paper, 13, -19, 10, 4, 4, 6),
            p(Paper, 10, -25, 11, 4, 4, 6),
            p(Flag, 5, -30, 11, 5, 5, 2),
            p(Draft, 0, -35, 11, 4, 4, 1),
            p(Deck, -4, -42, 17, 4, 5, 0).ribbon(),
            p(Boost, -5, -49, 17, 5, 4, 1),
            p(Gate, -7, -60, 17, 8, 7, 5),
        ],
        3 => vec![
            p(Start, -9, 23, 0, 8, 7, 4),
            p(Shuttle, -8, 15, 0, 5, 4, 3),
            p(Deck, -5, 8, 1, 4, 4, 1).ribbon(),
            p(Spring, -4, 2, 1, 4, 4, 2),
            p(Flag, -9, -6, 8, 6, 5, 4),
            p(Paper, -7, -13, 9, 4, 4, 6),
            p(Paper, -3, -18, 10, 4, 4, 6),
            p(Paper, 2, -21, 11, 4, 4, 6),
            p(Deck, 8, -21, 10, 5, 5, 1).ribbon(),
            p(Shuttle, 15, -18, 10, 4, 4, 3).turn(1),
            p(Flag, 19, -11, 10, 5, 5, 4),
            p(Boost, 19, -5, 10, 4, 4, 0).turn(2),
            p(Deck, 18, 5, 10, 5, 5, 1),
            p(Draft, 16, 11, 10, 5, 4, 3),
            p(Deck, 12, 18, 16, 5, 4, 1).ribbon(),
            p(Gate, 7, 24, 16, 8, 7, 2).turn(2),
        ],
        _ => vec![
            p(Start, 0, 22, 0, 8, 7, 0),
            p(Deck, 0, 14, 1, 6, 5, 1),
            p(Deck, 3, 7, 2, 5, 5, 2).ribbon(),
            p(Flag, 3, 0, 2, 6, 6, 0),
            p(Spring, 1, -7, 2, 5, 5, 4),
            p(Deck, 0, -15, 8, 6, 6, 1).ribbon(),
            p(Paper, -4, -22, 7, 5, 5, 6),
            p(Flag, -3, -29, 6, 6, 5, 0),
            p(Shuttle, 1, -36, 6, 5, 4, 3).ribbon(),
            p(Gate, 2, -43, 6, 8, 7, 2),
        ],
    };
    let i = if index < 4 { index } else { 0 };
    Course::new(TITLES[i], i as u8, pads)
}

pub const WIND_NAMES: [&str; 4] = [
    "Pinwheel Bay",
    "Tangerine Run",
    "Koi Narrows",
    "Comet Relay",
];

/// A second tour. The first route teaches single boosts over wide water.
/// Later courses link multiple openings, bank east and finally turn south.
pub fn wind_race(index: usize) -> Course {
    let p = Pad::new;
    let ring = |x, z, h, width, turn, ink| {
        let (w, d) = if turn % 2 == 0 {
            (width, 2)
        } else {
            (2, width)
        };
        p(Hoop, x, z, h, w, d, ink).turn(turn).ribbon()
    };
    let id = if index < WIND_NAMES.len() { index } else { 0 };
    let pads = match id {
        1 => vec![
            p(Start, -10, 47, 0, 8, 8, 2),
            p(Deck, -10, 38, 2, 7, 6, 1),
            ring(-9, 30, 8, 6, 0, 0),
            ring(-7, 19, 11, 6, 0, 4),
            p(Flag, -5, 5, 8, 8, 8, 1),
            p(Paper, -2, -3, 9, 6, 5, 6),
            p(Deck, 1, -10, 10, 6, 6, 0),
            ring(3, -18, 16, 6, 0, 1),
            ring(4, -29, 19, 6, 0, 4),
            p(Flag, 4, -43, 16, 8, 8, 1),
            p(Shuttle, 5, -51, 16, 5, 5, 2),
            p(Gate, 3, -59, 17, 9, 8, 0),
            p(Balloon, -19, 29, 2, 7, 7, 1),
            p(Balloon, 4, 15, 13, 6, 5, 2),
            p(Balloon, -16, -15, 20, 8, 8, 0),
            p(Balloon, 15, -27, 12, 6, 6, 2),
            p(Mill, -11, -43, 5, 10, 7, 1),
        ],
        2 => vec![
            p(Start, -30, 33, 0, 8, 8, 3),
            p(Deck, -30, 24, 1, 7, 6, 4),
            ring(-30, 16, 7, 6, 0, 3),
            p(Flag, -30, 2, 3, 8, 8, 4).turn(1),
            p(Deck, -21, 2, 3, 6, 7, 3),
            ring(-13, 2, 9, 6, 1, 4),
            ring(-2, 2, 12, 6, 1, 3),
            p(Flag, 12, 2, 9, 8, 8, 4),
            p(Deck, 12, -7, 10, 7, 6, 1),
            ring(12, -15, 16, 6, 0, 3),
            p(Shuttle, 10, -29, 12, 6, 6, 2),
            p(Gate, 7, -37, 13, 9, 8, 4),
            p(Koi, -39, 17, 7, 8, 4, 1),
            p(Koi, -38, 13, 4, 6, 3, 2),
            p(Koi, -15, -9, 14, 9, 5, 0).turn(2),
            p(Koi, -7, -6, 11, 6, 3, 4).turn(2),
            p(Koi, -4, 11, 6, 9, 4, 1).turn(2),
            p(Koi, 21, -10, 12, 4, 7, 3).turn(3),
            p(Koi, 26, -17, 11, 5, 8, 2).turn(3),
            p(Koi, 20, -24, 16, 4, 6, 0).turn(3),
        ],
        3 => vec![
            p(Start, -17, 42, 0, 8, 8, 3),
            p(Deck, -17, 33, 2, 6, 6, 6),
            ring(-16, 25, 8, 5, 0, 4),
            ring(-15, 14, 11, 5, 0, 3),
            ring(-13, 3, 14, 5, 0, 0),
            p(Flag, -13, -11, 10, 8, 8, 3),
            p(Paper, -13, -19, 10, 5, 5, 6),
            p(Paper, -13, -25, 11, 5, 4, 6),
            p(Spring, -13, -31, 11, 5, 5, 4),
            p(Flag, -12, -40, 17, 7, 6, 3).turn(1),
            p(Deck, -3, -40, 18, 6, 6, 2),
            ring(5, -40, 24, 5, 1, 4),
            ring(16, -40, 27, 5, 1, 0),
            p(Flag, 30, -40, 23, 8, 8, 3).turn(2),
            p(Deck, 30, -31, 24, 6, 6, 0),
            ring(30, -23, 30, 5, 2, 4),
            ring(30, -12, 33, 5, 2, 3),
            ring(30, -1, 36, 5, 2, 0),
            p(Gate, 30, 13, 32, 9, 9, 2).turn(2),
            p(Balloon, -25, 21, 4, 6, 6, 3),
            p(Balloon, -24, 0, 12, 7, 7, 4),
            p(Mill, -25, -30, 5, 10, 8, 3),
            p(Balloon, 2, -51, 24, 6, 6, 2),
            p(Mill, 23, -53, 12, 9, 8, 0),
            p(Balloon, 40, -10, 31, 6, 6, 4),
            p(Balloon, 20, -3, 23, 6, 6, 3),
        ],
        _ => vec![
            p(Start, 0, 40, 0, 9, 8, 0),
            p(Deck, 0, 31, 0, 8, 7, 1),
            ring(0, 23, 6, 7, 0, 1),
            p(Flag, 0, 9, 2, 9, 8, 0),
            p(Deck, 2, 0, 2, 7, 6, 2),
            p(Deck, 2, -7, 3, 7, 6, 1),
            ring(2, -15, 9, 7, 0, 4),
            p(Flag, 2, -29, 5, 9, 8, 0),
            p(Deck, -1, -38, 5, 7, 6, 1),
            ring(-1, -46, 11, 7, 0, 2),
            p(Gate, -1, -60, 7, 9, 9, 5),
            p(Mill, -12, 25, -4, 11, 8, 1),
            p(Mill, 12, 13, -6, 9, 8, 0),
            p(Mill, -11, -9, -1, 9, 7, 2),
            p(Mill, 13, -21, 1, 10, 8, 4),
            p(Mill, -13, -42, 3, 11, 9, 1),
            p(Mill, 12, -55, 0, 9, 7, 3),
        ],
    };
    Course::new(WIND_NAMES[id], [0, 2, 1, 3][id], pads)
}

/// Two gaps on the same heading. The last one is beyond the reach of
/// a tap from the practice stop, but leaves room to land with a glide.
pub fn school() -> Course {
    let p = Pad::new;
    Course::new(
        "Flight school",
        2,
        vec![
            p(Start, 0, 22, 0, 10, 8, 0),
            p(Deck, 0, 15, 0, 10, 6, 2).ribbon(),
            p(Flag, 0, 5, 0, 10, 8, 5),
            p(Gate, 0, -10, 0, 10, 8, 1),
            p(Balloon, -9, 7, 4, 5, 5, 4),
            p(Koi, 9, -2, 7, 5, 4, 3).turn(3),
            p(Mill, -10, -10, -3, 7, 6, 0),
        ],
    )
}

pub fn empty() -> Course {
    Course::new(
        "My skyway",
        0,
        vec![
            Pad::new(Start, 0, 8, 0, 6, 6, 0),
            Pad::new(Gate, 0, -8, 0, 6, 6, 2),
        ],
    )
}

pub fn generated(seed: u32) -> Course {
    let mut random = Seed(seed);
    let theme = (random.roll() % 4) as u8;
    let mut pads = vec![Pad::new(Start, 0, 35, 0, 7, 7, 0)];
    let mut x = 0i16;
    let mut h = 0i16;
    for i in 1..13 {
        x = (x + (random.roll() % 7) as i16 - 3).clamp(-14, 14);
        h = (h + (random.roll() % 4) as i16 - 1).clamp(-2, 20);
        let kind = if i % 4 == 0 {
            Flag
        } else {
            [Deck, Deck, Deck, Shuttle, Paper][(random.roll() % 5) as usize]
        };
        let mut p = Pad::new(kind, x, 35 - 7 * i, h, 5, 5, (random.roll() % 7) as u8);
        p.ribbon = i % 4 == 2;
        pads.push(p);
    }
    pads.push(Pad::new(Gate, x, 35 - 7 * 13, h, 7, 7, 2));
    Course::new("Wind study", theme, pads)
}
