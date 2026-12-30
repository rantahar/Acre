# World

What exists and happens on the map: blocks and their dynamics, the generated
terrain, and the plans given for it. The state itself (blocks, water, orders)
is held by the grid in [native](../native/README.md).

| Part | Contents |
|---|---|
| [blocks/](blocks/README.md) | Block types and their rules |
| [terrain/](terrain/README.md) | Map generator |
| [plans/](plans/README.md) | Orders and recipes |
| `world.gd` | The node that runs it all |
| `cell_space.gd` | Converts between cells and scene positions |

## API

- `World`: a node that makes the map, holds it and runs its ticks.
  - `generate()`: makes the map.
  - `grid`, `centre`, `supply_centre`: the grid and two cells to find one's way by.
  - `blocks_changed`, `water_changed`, `orders_changed`: signals for every change
    on the map. Who changes the grid from outside has the change announced here;
    main.gd connects them.
- `CellSpace.to_world(cell)`: centre of a cell in the scene.
- `CellSpace.to_grid(world_vector)`: the inverse, for positions and directions.

## Uses

native. Nothing in world/ uses stewards/, ui/ or map_renderer/.
