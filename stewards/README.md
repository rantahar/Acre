# Stewards

Figures that walk the map and carry out the orders on the grid.

## API

- `Stewards`: a node holding every steward as a child node.
  - `add_steward(grid, column, supply_centre)`: adds one on top of a column. It
    works through the orders and adds its own automatic ones.
  - `blocks_changed`: signal, emitted after a steward has changed blocks.

Internal: everything else. `Steward` is one steward, `OrderJob` picks the errands
it runs, `PatchOrders` and `HouseOrders` add the automatic orders, `WayBack` keeps
it from cutting itself off, and `StewardModel` is its figure.

## Uses

native, world. Not ui/ or map_renderer/.
