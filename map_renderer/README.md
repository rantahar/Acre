# Map renderer

Draws what is on the grid: blocks, water and orders. It only reads the world.
Things that are nodes, such as stewards, draw themselves.

## API

- `MapRenderer`: a node (`map_renderer.tscn`) with a child node per thing drawn.
  - `follow(world)`: draws a world now and whenever it changes.
  - `show_preview(cells, order, type)`: draws orders that are not given yet.

Internal: `BlockRenderer`, `WaterRenderer`, `OrderRenderer`.

## Uses

native, world.
