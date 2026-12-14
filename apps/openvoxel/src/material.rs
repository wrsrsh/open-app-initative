//! Material codes are part of the save format and the WebGL palette.

pub type Block = u8;
pub const AIR: Block = 0;
pub const GRASS: Block = 1;
pub const LOAM: Block = 2;
pub const SHALE: Block = 3;
pub const FIR: Block = 4;
pub const NEEDLES: Block = 5;
pub const SAND: Block = 6;
pub const PLANK: Block = 7;
pub const GLASS: Block = 8;
pub const LANTERN: Block = 9;
pub const AMBER: Block = 10;
pub const TILES: Block = 11;
pub const SNOW: Block = 12;
pub const MAPLE: Block = 13;
pub const CHALK: Block = 14;
pub const BASALT: Block = 15;

// These cells are foundations, ruin structures and nests for lenses.
pub const ROOT: Block = 16;
pub const RUIN: Block = 17;
pub const NEST: Block = 18;
pub const SIGNAL: Block = 19;
pub const WATER: Block = 20;
pub const LENS: Block = 21; // Inventory only.
pub const ITEMS: usize = LENS as usize + 1;

pub const MAX_COUNT: u16 = 999;
pub type Inventory = [u16; ITEMS];

pub fn initial_inventory() -> Inventory {
    let mut items = [0; ITEMS];
    for (b, n) in [
        (FIR, 5),
        (SHALE, 8),
        (PLANK, 16),
        (TILES, 8),
        (LANTERN, 2),
        (GLASS, 4),
        (AMBER, 1),
    ] {
        items[b as usize] = n;
    }
    items
}

pub fn opaque(block: Block) -> bool {
    !matches!(block, AIR | GLASS | WATER)
}

pub fn solid(block: Block) -> bool {
    !matches!(block, AIR | WATER)
}

pub fn duration(block: Block) -> f32 {
    match block {
        NEEDLES | MAPLE | SNOW => 0.13,
        GRASS | SAND | LOAM => 0.24,
        SHALE | BASALT | AMBER => 0.54,
        _ => 0.36,
    }
}

pub struct Recipe {
    pub output: (Block, u16),
    pub cost: &'static [(Block, u16)],
}

pub const RECIPES: [Recipe; 5] = [
    Recipe {
        output: (LENS, 1),
        cost: &[(AMBER, 2), (SAND, 2)],
    },
    Recipe {
        output: (PLANK, 6),
        cost: &[(FIR, 1)],
    },
    Recipe {
        output: (LANTERN, 3),
        cost: &[(AMBER, 1), (SHALE, 1)],
    },
    Recipe {
        output: (GLASS, 4),
        cost: &[(SAND, 2), (AMBER, 1)],
    },
    Recipe {
        output: (TILES, 6),
        cost: &[(LOAM, 2), (SHALE, 1)],
    },
];

/// Check all ingredients and output space before changing any counts.
pub fn craft(items: &mut Inventory, index: usize) -> bool {
    let Some(recipe) = RECIPES.get(index) else {
        return false;
    };
    let (output, count) = recipe.output;
    if items[output as usize] > MAX_COUNT - count
        || !recipe.cost.iter().all(|&(m, n)| items[m as usize] >= n)
    {
        return false;
    }
    for &(m, n) in recipe.cost {
        items[m as usize] -= n;
    }
    items[output as usize] += count;
    true
}
