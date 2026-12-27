## Orders check: orders and loose blocks on the grid, picking, and a steward
## working orders.
##
## Checks that the grid keeps an order until it is met, that only blocks
## marked loose are found as loose and a new type is not loose, that a
## generated map's rocks and supply blocks are loose and its dirt is not, that
## the picker finds the block and face under a screen point, and that a
## steward on a flat map removes an ordered block to storage beside the supply
## area, builds an ordered block from a loose supply block, places it not
## loose, and does player orders before automatic ones. Exits with code 1 if
## any check fails.
##   godot --headless --path . --script res://tests/check_orders.gd
extends SceneTree

## Size of the flat test map.
const MAP_SIZE := Vector3i(24, 24, 8)
## Centre cell of the test map's supply area's top layer.
const SUPPLY_CENTRE := Vector3i(4, 12, 1)
## Simulated seconds per step.
const STEP_SECONDS := 0.125
## Simulated seconds a steward gets for its orders.
const MAX_SECONDS := 120.0

var _failures := 0


## Runs every check in the first frame, once the tree is ready, and quits
## with the exit code.
##
## [param _delta]: Unused.
##
## Returns: True, ending the run.
func _process(_delta: float) -> bool:
	_check_grid_orders()
	_check_loose_flag()
	_check_generated_loose()
	_check_picker()
	_check_steward_orders()
	print("orders: %s" % ("all checks passed" if _failures == 0 else "%d checks failed" % _failures))
	quit(1 if _failures > 0 else 0)
	return true


## Prints the result of a check and counts a failure.
##
## [param ok]: Whether the check passed.
## [param what]: What was checked.
func _expect(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failures += 1


## A flat map: gray at z = 0, a 3 x 3 area of loose white blocks at
## [constant SUPPLY_CENTRE] and one loose rock.
##
## Returns: The grid.
func _flat_map() -> BlockGrid:
	var grid := BlockGrid.create(MAP_SIZE, Steward.CLEARANCE)
	grid.fill_box(Vector3i.ZERO, Vector3i(MAP_SIZE.x, MAP_SIZE.y, 1), BlockType.GRAY)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var cell := SUPPLY_CENTRE + Vector3i(dx, dy, 0)
			grid.set_block(cell, BlockType.WHITE)
			grid.set_loose(cell, true)
	var rock := Vector3i(20, 20, 1)
	grid.set_block(rock, BlockType.GRAY)
	grid.set_loose(rock, true)
	return grid


## An order stays until met: a remove order until the cell is empty, a build
## order until the cell has the wanted type; other changes keep it.
func _check_grid_orders() -> void:
	var grid := BlockGrid.create(Vector3i(3, 3, 3))
	var block := Vector3i(1, 1, 0)
	var spot := Vector3i(1, 1, 1)
	grid.set_block(block, BlockType.GRAY)
	grid.set_order(block, BlockGrid.ORDER_REMOVE, 0, OrderJob.PLAYER_PRIORITY)
	grid.set_order(spot, BlockGrid.ORDER_BUILD, BlockType.WHITE, OrderJob.AUTOMATIC_PRIORITY)
	var listed := grid.find_orders().size() == 2 and grid.get_order_type(spot) == BlockType.WHITE \
		and grid.get_order_priority(spot) == OrderJob.AUTOMATIC_PRIORITY
	grid.set_block(block, BlockType.BROWN)
	grid.set_block(spot, BlockType.GRAY)
	var kept := grid.get_order(block) == BlockGrid.ORDER_REMOVE and grid.get_order(spot) == BlockGrid.ORDER_BUILD
	grid.set_block(block, BlockType.EMPTY)
	grid.set_block(spot, BlockType.WHITE)
	var met := grid.find_orders().is_empty()
	_expect(listed and kept and met, "orders: listed %s, kept by other changes %s, cleared when met %s" % [listed, kept, met])


## Only blocks marked loose are found as loose; a new type is not loose.
func _check_loose_flag() -> void:
	var grid := BlockGrid.create(Vector3i(3, 3, 3), Steward.CLEARANCE)
	grid.fill_box(Vector3i.ZERO, Vector3i(3, 3, 1), BlockType.GRAY)
	var rock := Vector3i(1, 1, 1)
	grid.set_block(rock, BlockType.GRAY)
	var unmarked := grid.find_loose_blocks(PackedByteArray([BlockType.GRAY])).size()
	grid.set_loose(rock, true)
	var marked := grid.find_loose_blocks(PackedByteArray([BlockType.GRAY]))
	grid.set_block(rock, BlockType.WHITE)
	var retyped := grid.is_loose(rock)
	_expect(unmarked == 0 and marked == [rock] and not retyped, "loose: %d unmarked found, marked %s, loose after a new type %s" % [unmarked, marked, retyped])


## On a generated map the rocks and supply blocks are loose, the dirt is not.
func _check_generated_loose() -> void:
	var generator := TerrainGenerator.new()
	generator.map_seed = 11
	var grid := generator.generate()
	grid.clearance = Steward.CLEARANCE
	var loose_rocks := grid.find_loose_blocks(PackedByteArray([BlockType.GRAY])).size()
	# The middle supply block is out of reach, so count the flag itself.
	var loose_whites := grid.find_blocks(BlockType.WHITE).filter(grid.is_loose).size()
	var loose_dirt := grid.find_loose_blocks(PackedByteArray([BlockType.BROWN])).size()
	_expect(loose_rocks > 0 and loose_whites == 9 and loose_dirt == 0, "generated map: %d loose rocks, %d loose whites, %d loose dirt" % [loose_rocks, loose_whites, loose_dirt])


## A camera looking straight down at a block finds that block and its top face.
func _check_picker() -> void:
	var grid := BlockGrid.create(Vector3i(5, 5, 5))
	var block := Vector3i(2, 2, 1)
	grid.set_block(block, BlockType.GRAY)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(BlockRenderer.to_world(Vector3i(2, 2, 4)), BlockRenderer.to_world(block), Vector3.FORWARD)
	var screen_centre := root.get_visible_rect().size / 2.0
	var hit := CellPicker.pick(grid, camera, screen_centre)
	camera.free()
	_expect(not hit.is_empty() and hit["cell"] == block and hit["normal"] == Block.UP, "picker: %s" % [hit])


## A steward with a remove order, a player build order and the patch orders:
## the removed block ends up loose beside the supply area, the white block is
## built from the supply and placed not loose, both before the patch's
## automatic stone order is done.
func _check_steward_orders() -> void:
	var grid := _flat_map()
	var removed := Vector3i(16, 16, 1)
	grid.set_block(removed, BlockType.BROWN)
	grid.set_order(removed, BlockGrid.ORDER_REMOVE, 0, OrderJob.PLAYER_PRIORITY)
	var built := Vector3i(12, 6, 1)
	grid.set_order(built, BlockGrid.ORDER_BUILD, BlockType.WHITE, OrderJob.PLAYER_PRIORITY)
	var job := OrderJob.new(grid, SUPPLY_CENTRE)
	var patch := PatchOrders.new(grid, Vector2i(18, 6))
	job.planners.append(patch)
	var steward := Steward.new(grid, grid.get_water(), Vector3i(12, 12, 1))
	steward.job = job
	root.add_child(steward)
	var player_done_at := -1.0
	var stone_done_at := -1.0
	var seconds := 0.0
	while seconds < MAX_SECONDS and (player_done_at < 0.0 or stone_done_at < 0.0):
		steward._process(STEP_SECONDS)
		OS.delay_usec(200)
		seconds += STEP_SECONDS
		if player_done_at < 0.0 and grid.get_block(removed) == BlockType.EMPTY and grid.get_block(built) == BlockType.WHITE:
			player_done_at = seconds
		if stone_done_at < 0.0 and grid.get_block(patch.dirt_cell() - Block.UP) == BlockType.GRAY:
			stone_done_at = seconds
	var stored := grid.find_loose_blocks(PackedByteArray([BlockType.BROWN]))
	var stored_near := stored.size() == 1 and maxi(absi(stored[0].x - SUPPLY_CENTRE.x), absi(stored[0].y - SUPPLY_CENTRE.y)) <= OrderJob.STORE_RADIUS
	steward.free()
	_expect(stored_near, "removed block stored beside the supply area %s" % [stored])
	_expect(grid.get_block(built) == BlockType.WHITE and not grid.is_loose(built), "white block built, not loose (%d whites left loose)" % grid.find_loose_blocks(PackedByteArray([BlockType.WHITE])).size())
	_expect(player_done_at > 0.0 and stone_done_at > player_done_at, "player orders done at %.1f s, before the patch stone at %.1f s" % [player_done_at, stone_done_at])
