//! An encoded face is only 12 bytes. The vertex shader expands it to a quad.
//! The six bases match the WebGL strip winding and the AO corner order.
use crate::{material::*, math::*, terrain::*};

const X: Cell = Cell(1, 0, 0);
const Y: Cell = Cell(0, 1, 0);
const Z: Cell = Cell(0, 0, 1);
const BASIS: [(Cell, Cell); 6] = [
    (Cell(0, 0, -1), Y),
    (Z, Y),
    (X, Cell(0, 0, -1)),
    (X, Z),
    (X, Y),
    (Cell(-1, 0, 0), Y),
];

#[derive(Clone, Copy)]
#[repr(C, align(4))]
pub struct Face {
    cell_side: [u8; 4],
    material_shade: [u8; 4],
    ambient: [u8; 4],
}
const _: () = assert!(std::mem::size_of::<Face>() == 12);

#[derive(Default)]
pub struct Mesh {
    pub solid: Vec<Face>,
    pub translucent: Vec<Face>,
    pub plants: Vec<Face>,
}

impl Mesh {
    pub fn build(&mut self, world: &World, id: usize) {
        self.solid.clear();
        self.translucent.clear();
        self.plants.clear();
        let x0 = id as i32 % ROW * CHUNK;
        let z0 = id as i32 / ROW * CHUNK;
        for z in z0..z0 + CHUNK {
            for x in x0..x0 + CHUNK {
                let mut shadow = 255u8;
                let mut exposed = true;
                for y in (0..HEIGHT).rev() {
                    let p = Cell(x, y, z);
                    let mat = world.get(p);
                    if mat == AIR {
                        continue;
                    }
                    let variant = hash(world.seed, x + y * 287, z);
                    if mat == WATER {
                        exposed = false;
                        if world.get(p + Y) == AIR {
                            self.translucent.push(Face {
                                cell_side: [x as u8, y as u8, z as u8, 2],
                                material_shade: [mat, variant as u8, shadow, 0],
                                ambient: [255; 4],
                            });
                        }
                        continue;
                    }
                    for (direction, d) in NEIGHBORS.iter().enumerate() {
                        let outside = p + *d;
                        let neighbor = world.get(outside);
                        if opaque(neighbor) || neighbor == mat || outside.1 < 0 {
                            continue;
                        }
                        let (u, v) = BASIS[direction];
                        let ao = std::array::from_fn(|i| {
                            let a = u * if i & 1 == 0 { -1 } else { 1 };
                            let b = v * if i & 2 == 0 { -1 } else { 1 };
                            let s1 = opaque(world.get(outside + a));
                            let s2 = opaque(world.get(outside + b));
                            let edge = opaque(world.get(outside + a + b));
                            let amount = if s1 && s2 {
                                3
                            } else {
                                s1 as u8 + s2 as u8 + edge as u8
                            };
                            255 - amount * 39
                        });
                        let face = Face {
                            cell_side: [x as u8, y as u8, z as u8, direction as u8],
                            // 0 is dry, 1 faces water and 2 catches precipitation.
                            // Transparent roofs block weather without darkening the room.
                            material_shade: [
                                mat,
                                variant as u8,
                                shadow,
                                if exposed && direction == 2 {
                                    2
                                } else {
                                    u8::from(neighbor == WATER)
                                },
                            ],
                            ambient: ao,
                        };
                        if mat == GLASS {
                            self.translucent.push(face);
                        } else {
                            self.solid.push(face);
                        }
                        if direction == 2
                            && mat == GRASS
                            && neighbor == AIR
                            && variant % 9 < 4
                            && y + 1 < HEIGHT
                        {
                            let flower = match variant >> 16 & 15 {
                                0 | 1 => 23,
                                2 => 24,
                                3 => 25,
                                _ => 22,
                            };
                            for angle in 6..=7 {
                                self.plants.push(Face {
                                    cell_side: [x as u8, (y + 1) as u8, z as u8, angle],
                                    material_shade: [flower, variant as u8, shadow, 0],
                                    ambient: [255; 4],
                                });
                            }
                        }
                    }
                    exposed = false;
                    if opaque(mat) {
                        shadow = shadow
                            .saturating_sub(match mat {
                                MAPLE | NEEDLES => 22,
                                _ => 62,
                            })
                            .max(48);
                    }
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn wet_faces_track_a_flood_and_a_seal_across_chunk_edges() {
        let mut w = World::new(42);
        let mut mesh = Mesh::default();
        let lamp = Cell(15, 7, 15);
        let id = chunk(lamp);
        for x in 15..=17 {
            for z in 14..=16 {
                for y in 6..=SEA {
                    let opening = x == 16 && z == 15 && y >= 7;
                    w.edit(Cell(x, y, z), if opening { AIR } else { SHALE });
                }
            }
        }
        w.edit(lamp, LANTERN);
        for (cover, expected) in [(AIR, 1), (GLASS, 0), (AIR, 1)] {
            w.edit(Cell(16, SEA, 15), cover);
            w.dirty.fill(false);
            w.flood();
            assert!(w.dirty[id]);
            mesh.build(&w, id);
            let face = mesh
                .solid
                .iter()
                .find(|f| f.cell_side == [15, 7, 15, 0])
                .unwrap();
            assert_eq!(face.material_shade[0], LANTERN);
            assert_eq!(face.material_shade[3], expected);
        }
    }

    #[test]
    fn only_the_highest_surface_collects_snow_even_under_glass() {
        let mut world = World::new(618);
        let mut mesh = Mesh::default();
        let deck = Cell(42, 48, 90);
        let roof = deck + Cell(0, 4, 0);
        world.edit(deck, PLANK);
        for b in [AIR, GLASS, NEEDLES, TILES, AIR] {
            world.edit(roof, b);
            mesh.build(&world, chunk(deck));
            let flags = |faces: &[Face], cell: Cell| {
                faces
                    .iter()
                    .find(|f| f.cell_side == [cell.0 as u8, cell.1 as u8, cell.2 as u8, 2])
                    .unwrap()
                    .material_shade[3]
            };
            assert_eq!(flags(&mesh.solid, deck), if b == AIR { 2 } else { 0 });
            if b != AIR {
                assert_eq!(
                    flags(
                        if b == GLASS {
                            &mesh.translucent
                        } else {
                            &mesh.solid
                        },
                        roof
                    ),
                    2
                );
            }
        }
    }

    #[test]
    fn culls_hidden_faces_and_marks_ao_on_neighbors() {
        let mut world = World::new(1);
        let mut mesh = Mesh::default();
        world.dirty.fill(false);
        world.edit(Cell(16, 51, 16), PLANK);
        assert!(world.dirty[0] && world.dirty[1] && world.dirty[9] && world.dirty[10]);
        world.edit(Cell(17, 51, 16), FIR);
        mesh.build(&world, 10);
        let n = mesh.solid.iter().filter(|f| f.cell_side[1] == 51).count();
        assert_eq!(n, 10);
        assert!(!mesh.solid.iter().any(|f| f.cell_side == [16, 51, 16, 0]));
        assert!(!mesh.solid.iter().any(|f| f.cell_side == [17, 51, 16, 1]));
        world.edit(Cell(15, 52, 16), SHALE);
        mesh.build(&world, 10);
        let upper = mesh
            .solid
            .iter()
            .find(|f| f.cell_side == [16, 51, 16, 2])
            .unwrap();
        assert!(upper.ambient[0] < upper.ambient[1]);
        assert!(mesh.solid.iter().all(|f| f.cell_side[3] < 6));
        assert!(!mesh.plants.is_empty());
        assert!(mesh.plants.iter().all(|f| f.cell_side[3] >= 6));
        let blades = mesh.plants.len();
        mesh.build(&world, 10);
        assert_eq!(mesh.plants.len(), blades);
    }
}
