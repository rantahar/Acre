# Blocks

Block types and the rules that run them. There is one `Block` object per type,
not per block; all data about a block is on the grid.

## API

- `BlockType`: the type constants (`EMPTY`, `GREEN`, `WHITE`, ...) and
  `BLOCK_HEIGHT`, a block's height relative to its width.
  - `drawable_types()`: every type but `EMPTY`.
  - `block(type)`: the type's `Block`, with `block_name` and `color`.
  - `mesh_path(type)`: its saved mesh.
  - `place(grid, water, cell, type)`: puts a block in a cell and moves the water
    there up. Use it instead of `BlockGrid.set_block` once a map is running.
- `BlockRules.new(grid, water)`, then `update()` once per block tick: runs the
  rules of every type; true if any block changed.
- `SoilBlock.is_watered(grid, cell)`: whether a soil block is watered.
- `WhiteBlock.mark_supply(grid, cell)`: makes a white block part of the supply
  platform.
- `RoundedBlock.build(size, bevel)`: a rounded box mesh.
- Constants: `Block.UP` and `Block.SIDE_OFFSETS`, neighbour offsets;
  `WaterBundleBlock.WATER_UNITS`, the water in one bundle.

Internal: the states a type keeps on the grid, and what they mean.

## Adding a block type

Add a `Block` subclass in `types/`, with `has_rules()` and `update(cells, rules)`
if it has rules, list it in `BlockType`, and run
[block_generator](../../block_generator/README.md).

## Uses

native.
