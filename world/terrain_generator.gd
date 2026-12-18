## Terrain generator: random starting maps of a few realistic kinds.
##
## A map is built in layers. The rock surface has one of three shapes (a
## gentle slope, a hillside at the foot of a mountain range, or flat ground
## with one smooth hill) and some maps get a sheer cliff along a random line.
## Dirt settles on the rock (see Soil), and every column with dirt gets one
## layer of green vegetation on top. A water source sits on the highest point
## away from the edges; the river route from it to the map edge (see River)
## is carved 1 or 2 blocks deep and widened to 3 by lowering the columns on
## both sides to the bed. Finally loose rocks and bushes are scattered on the
## surface, off the river bed.
class_name TerrainGenerator
extends RefCounted

enum Kind { SLOPE, HILLSIDE, HILL }

## Grid size, z up.
var size := Vector3i(64, 64, 16)
## Seed for all random choices; the same seed gives the same map.
var map_seed := 0
## Map kind; -1 picks one at random from the seed.
var kind := -1
## Rock height at the low end of the map, in blocks.
var base_height := 3
## Total rise of a SLOPE map from its low edge to its high edge.
var slope_rise := 5.0
## Height of the mountain range on a HILLSIDE map, at its edge.
var mountain_height := 10.0
## Fraction of the map the mountain range's slope reaches across.
var mountain_reach := 0.8
## Range of peak heights for the hill on a HILL map.
var hill_peak := Vector2i(3, 6)
## Range of widths (Gaussian sigma, in blocks) for the hill.
var hill_width := Vector2(5.0, 9.0)
## Largest random change of the rock surface, in blocks; 0 for smooth rock.
var roughness := 0.0
## Noise frequency for `roughness`; smaller values give wider bumps.
var noise_frequency := 0.05
## Chance that the map has a cliff.
var cliff_chance := 0.25
## Height of the cliff step in blocks.
var cliff_height := 3
## Number of dirt layers laid at most (see Soil.settle).
var dirt_layers := 2
## Steepest step dirt stays on (see Soil.settle).
var dirt_max_step := 2
## Least distance of the water source from the map edge.
var source_inset := 10
## How deep the river cuts into the soil; it cuts 1 into bare rock.
var river_depth := 2
## Chance per column of a loose rock on the surface.
var rock_chance := 0.01
## Chance per vegetated column of a bush.
var bush_chance := 0.02

## Columns of the river bed of the last generated map: the route and the
## columns beside it that were lowered to widen it.
var river_bed: Array[Vector2i] = []


## Generates a new map.
##
## Returns:
##   A BlockGrid of the configured size.
func generate() -> BlockGrid:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	var map_kind := kind if kind >= 0 else rng.randi_range(0, Kind.size() - 1)
	var rock := _rock_map(map_kind, rng)
	var dirt := Soil.settle(rock, dirt_layers, dirt_max_step)
	var green := HeightMap.new(rock.size)
	for y in size.y:
		for x in size.x:
			green.set_height(Vector2i(x, y), 1 if dirt.get_height(Vector2i(x, y)) > 0 else 0)
	var surface := rock.plus(dirt).plus(green)
	var source := surface.highest(source_inset)
	var route := River.find_route(surface, source, rng)
	for column in route:
		_carve(column, rock, dirt, green)
	var bed := _widen(route, rock, dirt, green)
	river_bed = bed
	var grid := BlockGrid.create(size)
	for y in size.y:
		for x in size.x:
			_fill_column(grid, Vector2i(x, y), rock, dirt, green)
	_scatter(grid, rock.plus(dirt).plus(green), green, bed, rng)
	var source_top := rock.get_height(source) + dirt.get_height(source) + green.get_height(source)
	grid.set_block(Vector3i(source.x, source.y, source_top), BlockType.SOURCE)
	return grid


## Rock surface heights: the kind's shape, optional roughness and cliff.
##
## Heights leave room above for soil and loose blocks.
func _rock_map(map_kind: int, rng: RandomNumberGenerator) -> HeightMap:
	var map_size := Vector2(size.x, size.y)
	var shape: Callable
	match map_kind:
		Kind.SLOPE:
			shape = TerrainShapes.slope(map_size, base_height, slope_rise, rng)
		Kind.HILLSIDE:
			shape = TerrainShapes.hillside(map_size, base_height, mountain_height, mountain_reach, rng)
		_:
			shape = TerrainShapes.hill(map_size, base_height, hill_peak, hill_width, rng)
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = noise_frequency
	var has_cliff := rng.randf() < cliff_chance
	var cliff_point := Vector2(rng.randf_range(0.25, 0.75) * size.x, rng.randf_range(0.25, 0.75) * size.y)
	var cliff_normal := Vector2.from_angle(rng.randf() * TAU)
	var rock := HeightMap.new(Vector2i(size.x, size.y))
	var max_rock := size.z - dirt_layers - 2
	for y in size.y:
		for x in size.x:
			var point := Vector2(x, y)
			var h: float = shape.call(point) + noise.get_noise_2d(x, y) * roughness
			if has_cliff and (point - cliff_point).dot(cliff_normal) > 0.0:
				h += cliff_height
			rock.set_height(Vector2i(x, y), clampi(roundi(h), 1, max_rock))
	return rock


## Cuts the river bed into one column: through the soil down to `river_depth`,
## stopping at the rock, but at least 1 block deep.
func _carve(column: Vector2i, rock: HeightMap, dirt: HeightMap, green: HeightMap) -> void:
	var soil := dirt.get_height(column) + green.get_height(column)
	var depth := clampi(soil, 1, river_depth)
	for layer in [green, dirt, rock]:
		var removed := mini(depth, layer.get_height(column))
		layer.set_height(column, layer.get_height(column) - removed)
		depth -= removed
	rock.set_height(column, maxi(rock.get_height(column), 1))


## Widens the carved river to 3 blocks by lowering the side neighbours of
## the route to the lowest bed height of the route columns they touch. Route
## columns themselves keep their carved height.
##
## Returns:
##   All columns of the river bed: the route and the lowered neighbours.
func _widen(route: Array[Vector2i], rock: HeightMap, dirt: HeightMap, green: HeightMap) -> Array[Vector2i]:
	var targets := {}  # neighbour column -> height to lower it to
	for column in route:
		var bed_height := rock.get_height(column) + dirt.get_height(column) + green.get_height(column)
		for neighbour in rock.neighbours(column):
			if not route.has(neighbour):
				targets[neighbour] = mini(targets.get(neighbour, bed_height), bed_height)
	var bed: Array[Vector2i] = route.duplicate()
	for neighbour in targets:
		_lower_to(neighbour, targets[neighbour], rock, dirt, green)
		bed.append(neighbour)
	return bed


## Removes blocks from the top of a column (green, then dirt, then rock) until
## it is at most `height` high, keeping at least one rock layer.
func _lower_to(column: Vector2i, height: int, rock: HeightMap, dirt: HeightMap, green: HeightMap) -> void:
	var excess := rock.get_height(column) + dirt.get_height(column) + green.get_height(column) - height
	for layer in [green, dirt, rock]:
		var removed := clampi(excess, 0, layer.get_height(column))
		layer.set_height(column, layer.get_height(column) - removed)
		excess -= removed
	rock.set_height(column, maxi(rock.get_height(column), 1))


## Fills one column: gray rock, brown dirt, then green vegetation.
func _fill_column(grid: BlockGrid, column: Vector2i, rock: HeightMap, dirt: HeightMap, green: HeightMap) -> void:
	var z := 0
	for layer in [[rock, BlockType.GRAY], [dirt, BlockType.BROWN], [green, BlockType.GREEN]]:
		for i in layer[0].get_height(column):
			grid.set_block(Vector3i(column.x, column.y, z), layer[1])
			z += 1


## Puts loose gray rocks and green bushes on the surface, off the river bed.
func _scatter(
	grid: BlockGrid, surface: HeightMap, green: HeightMap, bed: Array[Vector2i], rng: RandomNumberGenerator
) -> void:
	for y in size.y:
		for x in size.x:
			var column := Vector2i(x, y)
			if bed.has(column):
				continue
			var top := Vector3i(x, y, surface.get_height(column))
			if rng.randf() < rock_chance:
				grid.set_block(top, BlockType.GRAY)
			elif green.get_height(column) > 0 and rng.randf() < bush_chance:
				grid.set_block(top, BlockType.GREEN)
