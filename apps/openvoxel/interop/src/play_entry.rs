//! Strict payload readers for Play Login and unnamed disconnect components.
//! Both APIs take bytes after the packet ID. Neither stores peer text or NBT.

use crate::versions;
use crate::wire::{Fields, MAX_BODY, bad};
use std::io;

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Entry {
    pub entity: i32,
    pub game_mode: u8,
    pub hardcore: bool,
    /// Signed dimension number through 1.15.2, registry ID from 1.20.5.
    /// Intermediate releases describe the dimension by name or compound.
    pub dimension: Option<i32>,
    pub view_distance: Option<i32>,
    pub simulation_distance: Option<i32>,
}

fn payload(data: &[u8]) -> io::Result<Fields<'_>> {
    if data.len() > MAX_BODY {
        return Err(bad("Play payload exceeds packet budget"));
    }
    Ok(Fields(data))
}

/// Validate a complete Join Game payload for an explicitly indexed protocol.
/// The packet ID, framing, and compression have already been removed.
pub fn parse(number: i32, data: &[u8]) -> io::Result<Entry> {
    if number > 778 || versions::by_number(number).is_none() {
        return Err(io::Error::new(
            io::ErrorKind::Unsupported,
            "unknown Play entry layout",
        ));
    }
    let mut input = payload(data)?;
    let entity = i32::from_be_bytes(input.array()?);
    let entry = match number {
        ..=578 => classic(&mut input, number, entity)?,
        735..=763 => with_registry(&mut input, number, entity)?,
        _ => configured(&mut input, number, entity)?,
    };
    input.end()?;
    Ok(entry)
}

fn nonnegative(input: &mut Fields<'_>) -> io::Result<i32> {
    let value = input.var()?;
    if value < 0 {
        return Err(bad("negative Play entry count or registry ID"));
    }
    Ok(value)
}

fn mode(value: i32) -> io::Result<u8> {
    if !(0..=3).contains(&value) {
        return Err(bad("invalid game mode"));
    }
    Ok(value as u8)
}

fn packed_mode(input: &mut Fields<'_>) -> io::Result<(bool, u8)> {
    let flags = input.byte()?;
    Ok((flags & 0x08 != 0, mode(i32::from(flags & !0x08))?))
}

fn previous_mode(input: &mut Fields<'_>) -> io::Result<()> {
    match input.byte()? {
        0..=3 | 0xff => Ok(()),
        _ => Err(bad("invalid previous game mode")),
    }
}

fn world_name(input: &mut Fields<'_>) -> io::Result<()> {
    let name = input.string(32_767)?;
    if name.is_empty() || name.chars().any(char::is_control) {
        return Err(bad("empty or invalid world identifier"));
    }
    Ok(())
}

fn worlds(input: &mut Fields<'_>) -> io::Result<()> {
    // Every nonempty name requires at least a prefix byte and a data byte.
    // A count never triggers allocation or a loop beyond the input size.
    let count = input.length(input.0.len() / 2)?;
    for _ in 0..count {
        world_name(input)?;
    }
    Ok(())
}

fn last_death(input: &mut Fields<'_>) -> io::Result<()> {
    if input.flag()? {
        world_name(input)?;
        input.take(8)?; // packed block position
    }
    Ok(())
}

// 1.7.2–1.15.2. Dimension widened from a signed byte to i32 in 1.9.1.
fn classic(input: &mut Fields<'_>, number: i32, entity: i32) -> io::Result<Entry> {
    let (hardcore, game_mode) = packed_mode(input)?;
    let dimension = if number < 108 {
        i32::from(input.byte()? as i8)
    } else {
        i32::from_be_bytes(input.array()?)
    };
    if number < 477 && input.byte()? > 3 {
        return Err(bad("invalid difficulty"));
    }
    if number >= 573 {
        input.take(8)?; // hashed seed
    }
    input.byte()?; // player limit
    input.string(16)?; // level type
    let view_distance = if number >= 477 {
        Some(nonnegative(input)?)
    } else {
        None
    };
    if number >= 47 {
        input.flag()?; // reduced debug
    }
    if number >= 573 {
        input.flag()?; // respawn screen
    }
    Ok(Entry {
        entity,
        game_mode,
        hardcore,
        dimension: Some(dimension),
        view_distance,
        simulation_distance: None,
    })
}

// 1.16–1.20.1. The registry and sometimes the dimension are named NBT roots.
fn with_registry(input: &mut Fields<'_>, number: i32, entity: i32) -> io::Result<Entry> {
    let (hardcore, game_mode) = if number < 751 {
        packed_mode(input)?
    } else {
        (input.flag()?, mode(i32::from(input.byte()?))?)
    };
    previous_mode(input)?;
    worlds(input)?;
    named_compound(input)?;
    if (751..=758).contains(&number) {
        named_compound(input)?;
    } else {
        world_name(input)?;
    }
    world_name(input)?;
    input.take(8)?; // hashed seed
    if number < 751 {
        input.byte()?;
    } else {
        nonnegative(input)?;
    }
    let view_distance = Some(nonnegative(input)?);
    let simulation_distance = if number >= 757 {
        Some(nonnegative(input)?)
    } else {
        None
    };
    input.flag()?; // reduced debug
    input.flag()?; // respawn screen
    input.flag()?; // debug world
    input.flag()?; // flat world
    if number >= 759 {
        last_death(input)?;
    }
    if number >= 763 {
        nonnegative(input)?; // portal cooldown
    }
    Ok(Entry {
        entity,
        game_mode,
        hardcore,
        dimension: None,
        view_distance,
        simulation_distance,
    })
}

// 1.20.2 and newer. These fields follow the separate Configuration phase.
fn configured(input: &mut Fields<'_>, number: i32, entity: i32) -> io::Result<Entry> {
    let hardcore = input.flag()?;
    worlds(input)?;
    nonnegative(input)?; // player limit
    let view_distance = Some(nonnegative(input)?);
    let simulation_distance = Some(nonnegative(input)?);
    input.flag()?; // reduced debug
    input.flag()?; // respawn screen
    input.flag()?; // limited crafting

    let dimension = if number < 766 {
        world_name(input)?; // dimension type key
        None
    } else {
        Some(nonnegative(input)?)
    };
    world_name(input)?;
    let game_mode = if number == 778 {
        // 26.4 omits the seed and debug flag. The optional previous mode
        // uses zero for absent and the enum ordinal plus one otherwise.
        let current = mode(input.var()?)?;
        if !(0..=4).contains(&input.var()?) {
            return Err(bad("invalid optional previous mode"));
        }
        current
    } else {
        input.take(8)?; // hashed seed
        let current = mode(i32::from(input.byte()?))?;
        previous_mode(input)?;
        input.flag()?; // debug world
        current
    };
    input.flag()?; // flat world
    last_death(input)?;
    nonnegative(input)?; // portal cooldown
    if number >= 768 {
        input.var()?; // signed sea level
    }
    if number >= 776 {
        input.flag()?; // online mode
    }
    if number >= 766 {
        input.flag()?; // secure chat
    }
    Ok(Entry {
        entity,
        game_mode,
        hardcore,
        dimension,
        view_distance,
        simulation_distance,
    })
}

/// Validate one complete, unnamed network NBT text component (protocol 765+).
/// Checks structure only. No translation, styling, or user text is evaluated.
pub fn validate_reason_nbt(data: &[u8]) -> io::Result<()> {
    let mut input = payload(data)?;
    let kind = input.byte()?;
    if !matches!(kind, 8..=10) {
        return Err(bad(
            "expected string, list or compound disconnect component",
        ));
    }
    nbt_value(&mut input, kind)?;
    input.end()
}

fn named_compound(input: &mut Fields<'_>) -> io::Result<()> {
    if input.byte()? != 10 {
        return Err(bad("expected named registry compound"));
    }
    nbt_text(input)?;
    nbt_value(input, 10)
}

// NBT has a u16 byte count and uses Java modified UTF-8. Accept ordinary
// UTF-8 too, since some peers encode supplementary characters directly.
// The fallback validates code units without allocating or normalizing them.
fn nbt_text(input: &mut Fields<'_>) -> io::Result<()> {
    let n = usize::from(u16::from_be_bytes(input.array()?));
    let mut bytes = input.take(n)?;
    if std::str::from_utf8(bytes).is_ok() {
        return Ok(());
    }
    while !bytes.is_empty() {
        bytes = match bytes {
            [0..=0x7f, rest @ ..]
            | [0xc0, 0x80, rest @ ..]
            | [0xc2..=0xdf, 0x80..=0xbf, rest @ ..]
            | [0xe0, 0xa0..=0xbf, 0x80..=0xbf, rest @ ..]
            | [0xe1..=0xef, 0x80..=0xbf, 0x80..=0xbf, rest @ ..] => rest,
            _ => return Err(bad("invalid NBT string encoding")),
        };
    }
    Ok(())
}

fn nbt_count(input: &mut Fields<'_>) -> io::Result<usize> {
    usize::try_from(i32::from_be_bytes(input.array()?))
        .map_err(|_| bad("negative NBT collection length"))
}

fn skip_fixed(input: &mut Fields<'_>, count: usize, width: usize) -> io::Result<()> {
    let bytes = count
        .checked_mul(width)
        .ok_or_else(|| bad("NBT size overflow"))?;
    input.take(bytes)?;
    Ok(())
}

#[derive(Clone, Copy)]
enum Children {
    Compound,
    List { item: u8, left: usize },
}

fn fixed_width(kind: u8) -> Option<usize> {
    match kind {
        1 => Some(1),
        2 => Some(2),
        3 | 5 => Some(4),
        4 | 6 => Some(8),
        _ => None,
    }
}

// Named registry roots and unnamed chat components share this walker.
// No recursion, collection allocation, or scan for a guessed terminator.
// Each variable-size child consumes input before we schedule another one.
fn nbt_value(input: &mut Fields<'_>, mut kind: u8) -> io::Result<()> {
    const DEPTH: usize = 64;
    let mut stack = [Children::Compound; DEPTH];
    let mut depth = 0;
    'value: loop {
        if depth == DEPTH && matches!(kind, 9 | 10) {
            return Err(bad("NBT nesting limit exceeded"));
        }
        let mut nested = None;
        match kind {
            1..=6 => {
                let width = fixed_width(kind).ok_or_else(|| bad("invalid numeric NBT tag"))?;
                input.take(width)?;
            }
            7 | 11 | 12 => {
                let count = nbt_count(input)?;
                let width = match kind {
                    7 => 1,
                    11 => 4,
                    _ => 8,
                };
                skip_fixed(input, count, width)?;
            }
            8 => nbt_text(input)?,
            9 => {
                let item = input.byte()?;
                let left = nbt_count(input)?;
                if left != 0 {
                    if !(1..=12).contains(&item) || left > input.0.len() {
                        return Err(bad("invalid NBT list type or length"));
                    }
                    if depth == 0 && !matches!(item, 8..=10) {
                        return Err(bad("invalid disconnect component list"));
                    }
                    if let Some(width) = fixed_width(item) {
                        skip_fixed(input, left, width)?;
                    } else {
                        nested = Some(Children::List { item, left });
                    }
                }
            }
            10 => nested = Some(Children::Compound),
            _ => return Err(bad("unknown NBT tag")),
        }
        if let Some(children) = nested {
            stack[depth] = children;
            depth += 1;
        }
        while depth > 0 {
            match &mut stack[depth - 1] {
                Children::Compound => {
                    kind = input.byte()?;
                    if kind != 0 {
                        nbt_text(input)?;
                        continue 'value;
                    }
                }
                Children::List { item, left } => {
                    if *left > 0 {
                        *left -= 1;
                        kind = *item;
                        continue 'value;
                    }
                }
            }
            depth -= 1;
        }
        return Ok(());
    }
}
