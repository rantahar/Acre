## Block rules check: small scenes where the rules' result is known.
##
## Checks that brown beside water turns green and drains the water, that
## green away from water dries and turns brown, that green beside water stays
## wet, that a strip of soil from a pond grows a steady green band 9 blocks
## wide, that groundwater falls by 1 going sideways or up and keeps its level
## going down, and that a generated map has no green and a white
## supply area. Exits with code 1 if any check fails.
##   godot --headless --path . --script res://tests/check_block_rules.gd
extends SceneTree

## Size of the small test grids.
const GRID_SIZE := Vector3i(5, 5, 3)

var _failures := 0


## Runs every check and quits with the exit code.
func _init() -> void:
	_check_wet_brown()
	_check_dry_green()
	_check_wet_green()
	_check_green_band()
	_check_groundwater_by_height()
	_check_generated_soil()
	_check_supply_area()
	print("block rules: %s" % ("all checks passed" if _failures == 0 else "%d checks failed" % _failures))
	quit(1 if _failures > 0 else 0)


## Prints the result of a check and counts a failure.
##
## [param ok]: Whether the check passed.
## [param what]: What was checked.
func _expect(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failures += 1


## A grid with a gray floor at z = 0.
##
## [param grid_size]: Grid size.
##
## Returns: The new grid.
func _floor_grid(grid_size: Vector3i) -> BlockGrid:
	var grid := BlockGrid.create(grid_size)
	grid.fill_box(Vector3i.ZERO, Vector3i(grid_size.x, grid_size.y, 1), BlockType.GRAY)
	return grid


## A brown block with 50 units of water beside it turns green in one update,
## with groundwater [constant SoilBlock.RIVERSIDE_GROUNDWATER], and the water loses
## [constant SoilBlock.DRAIN_UNITS].
func _check_wet_brown() -> void:
	var grid := _floor_grid(GRID_SIZE)
	var soil := Vector3i(2, 2, 1)
	var puddle := Vector3i(3, 2, 1)
	grid.set_block(soil, BlockType.BROWN)
	var water := Water.create(grid)
	water.add(puddle, 50.0)
	var rules := BlockRules.new(grid, water)
	var changed := rules.update()
	var groundwater := grid.get_state(soil, SoilBlock.GROUNDWATER_STATE)
	_expect(changed and grid.get_block(soil) == BlockType.GREEN, "wet brown turns green")
	_expect(groundwater == SoilBlock.RIVERSIDE_GROUNDWATER, "green has groundwater %d (%d)" % [SoilBlock.RIVERSIDE_GROUNDWATER, groundwater])
	_expect(is_equal_approx(water.get_amount(puddle), 50.0 - SoilBlock.DRAIN_UNITS), "the water lost %.0f unit (%.1f left)" % [SoilBlock.DRAIN_UNITS, water.get_amount(puddle)])


## A green block away from water with groundwater
## [constant SoilBlock.RIVERSIDE_GROUNDWATER] stays green one update less than
## that and turns brown on the
## next.
func _check_dry_green() -> void:
	var grid := _floor_grid(GRID_SIZE)
	var plant := Vector3i(2, 2, 1)
	grid.set_block(plant, BlockType.GREEN)
	grid.set_state(plant, SoilBlock.GROUNDWATER_STATE, SoilBlock.RIVERSIDE_GROUNDWATER)
	var rules := BlockRules.new(grid, Water.create(grid))
	for t in SoilBlock.RIVERSIDE_GROUNDWATER - 1:
		rules.update()
	_expect(grid.get_block(plant) == BlockType.GREEN and grid.get_state(plant, SoilBlock.GROUNDWATER_STATE) == 1, "dry green lasts %d updates, down to 1" % (SoilBlock.RIVERSIDE_GROUNDWATER - 1))
	rules.update()
	_expect(grid.get_block(plant) == BlockType.BROWN, "dry green turns brown at update %d" % SoilBlock.RIVERSIDE_GROUNDWATER)


## A green block beside a puddle stays green and wet for 30 updates.
func _check_wet_green() -> void:
	var grid := _floor_grid(GRID_SIZE)
	var plant := Vector3i(2, 2, 1)
	var puddle := Vector3i(3, 2, 1)
	grid.set_block(plant, BlockType.BROWN)
	var water := Water.create(grid)
	water.add(puddle, 100.0)
	var rules := BlockRules.new(grid, water)
	for t in 30:
		rules.update()
	var groundwater := grid.get_state(plant, SoilBlock.GROUNDWATER_STATE)
	_expect(grid.get_block(plant) == BlockType.GREEN and groundwater == SoilBlock.RIVERSIDE_GROUNDWATER, "wet green stays at groundwater %d (%d)" % [SoilBlock.RIVERSIDE_GROUNDWATER, groundwater])


## A strip of brown blocks starting beside a kept-full puddle settles to a
## green band of groundwater 9, 8, ... 1, then brown, the same from one update to
## the next.
func _check_green_band() -> void:
	var strip_length := 15
	var grid := _floor_grid(Vector3i(strip_length + 1, 1, 3))
	var puddle := Vector3i(0, 0, 1)
	grid.fill_box(Vector3i(1, 0, 1), Vector3i(strip_length + 1, 1, 2), BlockType.BROWN)
	var water := Water.create(grid)
	var rules := BlockRules.new(grid, water)
	for t in 60:
		water.add(puddle, 100.0 - water.get_amount(puddle))
		rules.update()
	var band := _strip_groundwater(grid, strip_length)
	water.add(puddle, 100.0 - water.get_amount(puddle))
	rules.update()
	var next_band := _strip_groundwater(grid, strip_length)
	var expected_band: Array[int] = [9, 8, 7, 6, 5, 4, 3, 2, 1, -1, -1, -1, -1, -1, -1]
	_expect(band == expected_band, "green band %s" % [band])
	_expect(band == next_band, "green band is steady (next %s)" % [next_band])


## Groundwater along a strip of soil at y = 0, z = 1, from x = 1.
##
## [param grid]: The grid.
## [param strip_length]: Number of blocks in the strip.
##
## Returns: Groundwater of each green block, -1 for brown.
func _strip_groundwater(grid: BlockGrid, strip_length: int) -> Array[int]:
	var groundwater: Array[int] = []
	for x in range(1, strip_length + 1):
		var cell := Vector3i(x, 0, 1)
		groundwater.append(grid.get_state(cell, SoilBlock.GROUNDWATER_STATE) if grid.get_block(cell) == BlockType.GREEN else -1)
	return groundwater


## Around a green block with groundwater 5, the block beside it gets 4, the
## one below it 5 (moving down loses nothing) and the one above it 4.
func _check_groundwater_by_height() -> void:
	var grid := BlockGrid.create(Vector3i(3, 1, 3))
	var plant := Vector3i(1, 0, 1)
	grid.set_block(plant, BlockType.GREEN)
	grid.set_state(plant, SoilBlock.GROUNDWATER_STATE, 5)
	var neighbours: Array[Vector3i] = [Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(1, 0, 2)]
	for cell in neighbours:
		grid.set_block(cell, BlockType.BROWN)
	var levels := BrownBlock.new().find_neighbour_groundwater(neighbours, grid)
	_expect(levels == PackedInt32Array([4, 5, 4]), "groundwater beside, below, above a 5: %s" % [levels])


## A generated map has no green blocks.
func _check_generated_soil() -> void:
	var generator := TerrainGenerator.new()
	generator.map_seed = 11
	var green_count := generator.generate().find_blocks(BlockType.GREEN).size()
	_expect(green_count == 0, "generated map has %d green blocks" % green_count)


## A generated map has a level 3 x 3 white area around its supply centre, off
## the river bed.
func _check_supply_area() -> void:
	var generator := TerrainGenerator.new()
	generator.map_seed = 11
	var grid := generator.generate()
	var centre := generator.supply_centre
	var white_count := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if grid.get_block(centre + Vector3i(dx, dy, 0)) == BlockType.WHITE:
				white_count += 1
	_expect(white_count == 9, "supply area has %d of 9 white blocks" % white_count)
	_expect(not generator.river_bed.has(Vector2i(centre.x, centre.y)), "supply area is off the river bed")
