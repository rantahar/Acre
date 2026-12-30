## Block rules check: small scenes where the rules' result is known.
##
## Checks that brown beside water turns green without using the water, that
## green away from water dries and turns brown, that green beside water stays
## wet, that a strip of soil from a pond grows a steady green band 9 blocks
## wide, that groundwater falls by 1 going sideways or up and keeps its level
## going down, that a water bundle waters soil for a minute and turns into
## water off soil, that bushes grow by a pond and no trees do, that a watered spot grows a
## tree only in the middle of a plus sign of green blocks,
## and that a generated map has no green and a white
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
	_check_water_bundle()
	_check_bundle_off_soil()
	_check_bushes()
	_check_tree()
	_check_branching_tree()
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
## with groundwater [constant SoilBlock.RIVERSIDE_GROUNDWATER], and the water
## keeps its amount.
func _check_wet_brown() -> void:
	var grid := _floor_grid(GRID_SIZE)
	var soil := Vector3i(2, 2, 1)
	var puddle := Vector3i(3, 2, 1)
	grid.set_block(soil, BlockType.BROWN)
	var water := grid.get_water()
	water.add(puddle, 50.0)
	var rules := BlockRules.new(grid, water)
	var changed := rules.update()
	var groundwater := grid.get_state(soil, SoilBlock.GROUNDWATER_STATE)
	_expect(changed and grid.get_block(soil) == BlockType.GREEN, "wet brown turns green")
	_expect(groundwater == SoilBlock.RIVERSIDE_GROUNDWATER, "green has groundwater %d (%d)" % [SoilBlock.RIVERSIDE_GROUNDWATER, groundwater])
	_expect(is_equal_approx(water.get_amount(puddle), 50.0), "the water keeps its amount (%.1f)" % water.get_amount(puddle))


## A green block away from water with groundwater
## [constant SoilBlock.RIVERSIDE_GROUNDWATER] stays green one update less than
## that and turns brown on the
## next.
func _check_dry_green() -> void:
	var grid := _floor_grid(GRID_SIZE)
	var plant := Vector3i(2, 2, 1)
	grid.set_block(plant, BlockType.GREEN)
	grid.set_state(plant, SoilBlock.GROUNDWATER_STATE, SoilBlock.RIVERSIDE_GROUNDWATER)
	var rules := BlockRules.new(grid, grid.get_water())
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
	var water := grid.get_water()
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
	var water := grid.get_water()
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
	var levels := BrownBlock.new()._find_neighbour_groundwater(neighbours, grid)
	_expect(levels == PackedInt32Array([4, 5, 4]), "groundwater beside, below, above a 5: %s" % [levels])


## A water bundle on a brown block soaks in at the next update; the block is
## then green at groundwater [constant SoilBlock.WATERED_GROUNDWATER] for
## [constant SoilBlock.WATERING_TICKS] updates, its side neighbour green at 1
## and the block beyond that brown; after that it dries and turns brown.
func _check_water_bundle() -> void:
	var grid := _floor_grid(Vector3i(5, 1, 3))
	var soil := Vector3i(1, 0, 1)
	grid.fill_box(Vector3i(0, 0, 1), Vector3i(5, 1, 2), BlockType.BROWN)
	grid.set_block(soil + Vector3i(0, 0, 1), BlockType.WATER_BUNDLE)
	var rules := BlockRules.new(grid, grid.get_water())
	rules.update()
	_expect(grid.get_block(soil + Vector3i(0, 0, 1)) == BlockType.EMPTY, "water bundle soaks in")
	_expect(grid.get_state(soil, SoilBlock.WATERING_STATE) == SoilBlock.WATERING_TICKS, "soil watered for %d ticks" % SoilBlock.WATERING_TICKS)
	for t in SoilBlock.WATERING_TICKS:
		rules.update()
	var strip := [grid.get_block(Vector3i(0, 0, 1)), grid.get_block(soil), grid.get_block(Vector3i(2, 0, 1)), grid.get_block(Vector3i(3, 0, 1))]
	var expected := [BlockType.GREEN, BlockType.GREEN, BlockType.GREEN, BlockType.BROWN]
	_expect(grid.find_blocks(BlockType.WOOD).is_empty(), "no tree without green on all four sides")
	_expect(strip == expected and grid.get_state(soil, SoilBlock.GROUNDWATER_STATE) == SoilBlock.WATERED_GROUNDWATER and grid.get_state(Vector3i(2, 0, 1), SoilBlock.GROUNDWATER_STATE) == 1, "watered block green at %d, neighbours at 1, then brown (%s)" % [SoilBlock.WATERED_GROUNDWATER, strip])
	for t in SoilBlock.WATERED_GROUNDWATER + 1:
		rules.update()
	_expect(grid.get_block(soil) == BlockType.BROWN and grid.get_block(Vector3i(2, 0, 1)) == BlockType.BROWN, "dries and turns brown after the watering")


## A water bundle on stone becomes [constant WaterBundleBlock.WATER_UNITS] of
## water in its cell.
func _check_bundle_off_soil() -> void:
	var grid := _floor_grid(GRID_SIZE)
	var bundle := Vector3i(2, 2, 1)
	grid.set_block(bundle, BlockType.WATER_BUNDLE)
	var water := grid.get_water()
	BlockRules.new(grid, water).update()
	_expect(grid.get_block(bundle) == BlockType.EMPTY and is_equal_approx(water.get_amount(bundle), WaterBundleBlock.WATER_UNITS), "water bundle on stone becomes water (%.1f units)" % water.get_amount(bundle))


## Soil two blocks deep around a 3 x 3 pond in its top layer grows a bush on
## the green block in the middle of each side of the pond, which has 3 water
## neighbours, and nowhere else.
func _check_bushes() -> void:
	var grid := _floor_grid(Vector3i(7, 7, 4))
	grid.fill_box(Vector3i(0, 0, 1), Vector3i(7, 7, 3), BlockType.BROWN)
	grid.fill_box(Vector3i(2, 2, 2), Vector3i(5, 5, 3), BlockType.EMPTY)
	var water := grid.get_water()
	for y in range(2, 5):
		for x in range(2, 5):
			water.add(Vector3i(x, y, 2), 100.0)
	var rules := BlockRules.new(grid, water)
	for t in 5:
		rules.update()
	var bushes := grid.find_blocks(BlockType.LEAF)
	bushes.sort()
	var expected: Array[Vector3i] = [Vector3i(3, 1, 3), Vector3i(1, 3, 3), Vector3i(5, 3, 3), Vector3i(3, 5, 3)]
	expected.sort()
	_expect(bushes == expected, "bushes beside the pond %s" % [bushes])
	_expect(grid.find_blocks(BlockType.WOOD).is_empty(), "no trees beside the pond")


## A water bundle on flat soil makes a plus sign of green blocks, which plants
## a small tree: a trunk of 4 wood blocks, no branches, and leaves on top.
func _check_tree() -> void:
	var grid := _floor_grid(Vector3i(11, 11, 12))
	grid.fill_box(Vector3i(0, 0, 1), Vector3i(11, 11, 2), BlockType.BROWN)
	var base := Vector3i(5, 5, 2)
	grid.set_block(base, BlockType.WATER_BUNDLE)
	var rules := BlockRules.new(grid, grid.get_water())
	for t in 30:
		rules.update()
	var trunk_height := 0
	while grid.get_block(base + Vector3i(0, 0, trunk_height)) == BlockType.WOOD:
		trunk_height += 1
	var wood_count := grid.find_blocks(BlockType.WOOD).size()
	_expect(trunk_height == WoodBlock.SMALL_TRUNK_GROWTH + 1 and wood_count == trunk_height, "small tree: trunk %d blocks high, %d wood in all" % [trunk_height, wood_count])
	_expect(grid.get_block(base + Vector3i(0, 0, trunk_height)) == BlockType.LEAF, "small tree: leaves on the trunk (%d leaves in all)" % grid.find_blocks(BlockType.LEAF).size())


## A branching tree planted on flat soil grows a trunk of 6 wood blocks with
## leaves on top, and 1 to 4 branches from one trunk block, each as long as
## the trunk above that block less 1 and climbing: all its blocks but the
## first, which is beside the trunk, are above the branch point.
func _check_branching_tree() -> void:
	var grid := _floor_grid(Vector3i(11, 11, 12))
	var base := Vector3i(5, 5, 1)
	var rules := BlockRules.new(grid, grid.get_water())
	WoodBlock.plant_branching(base, rules)
	for t in 30:
		rules.update()
	var trunk_height := 0
	while grid.get_block(base + Vector3i(0, 0, trunk_height)) == BlockType.WOOD:
		trunk_height += 1
	var wood_count := grid.find_blocks(BlockType.WOOD).size()
	var branch_height := -1
	var branch_count := 0
	for z in trunk_height:
		var side_wood := grid.count_neighbours(base + Vector3i(0, 0, z), BlockType.WOOD, BlockGrid.SIDE_NEIGHBOURS)
		if side_wood > 0 and branch_height < 0:
			branch_height = z
			branch_count = side_wood
	var branch_length := trunk_height - branch_height - 2
	var raised_wood := 0
	for wood_cell in grid.find_blocks(BlockType.WOOD):
		if Vector2i(wood_cell.x, wood_cell.y) != Vector2i(base.x, base.y) and wood_cell.z > base.z + branch_height:
			raised_wood += 1
	_expect(raised_wood == branch_count * (branch_length - 1), "branches climb: %d of their blocks above the branch point" % raised_wood)
	_expect(trunk_height == WoodBlock.TRUNK_GROWTH + 1, "trunk %d blocks high" % trunk_height)
	_expect(branch_count >= 1 and branch_count <= WoodBlock.MAX_BRANCHES and wood_count == trunk_height + branch_count * branch_length, "%d branches of %d from trunk block %d (%d wood in all)" % [branch_count, branch_length, branch_height + 1, wood_count])
	_expect(grid.get_block(base + Vector3i(0, 0, trunk_height)) == BlockType.LEAF and grid.find_blocks(BlockType.LEAF).size() > 10, "leaves on the trunk (%d leaves in all)" % grid.find_blocks(BlockType.LEAF).size())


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
	_expect(not generator._river_bed.has(Vector2i(centre.x, centre.y)), "supply area is off the river bed")
