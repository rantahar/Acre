# Terrain

Makes random starting maps.

## API

- `TerrainGenerator.new()`, set `size`, `map_seed` and `kind` (-1 picks one),
  then `generate()`: returns a new `BlockGrid`. The same seed and settings give
  the same map.
- `supply_centre`: set by `generate()`, the centre cell of the supply area's top
  layer.
- `base_height`: rock height of the low ground.

Internal: the settings that shape the map, `HeightMap`, `TerrainShapes`, `Soil`, `River`.

## Uses

native, world/blocks.
