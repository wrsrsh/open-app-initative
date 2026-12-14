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
