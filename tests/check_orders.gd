## Orders check: orders and loose blocks on the grid, picking, and a steward
## working orders.
##
## Checks that the grid keeps an order until it is met, that only blocks
## marked loose are found as loose and a new type is not loose, that a
## generated map's rocks are loose and its dirt and supply platform are not, that
## the platform makes loose white blocks, that the picker finds the block and
## face under a screen point, that clicks and drags give flat, stackable orders,
## that a step up takes a steward 1.67 times as long as a level step, and that a
## steward on a flat map removes an ordered block to storage beside the supply
## area, builds an ordered block from a loose supply block, places it not
## loose, and does player orders before automatic ones, and
## that it builds and removes five blocks in one trip and passes over
## orders it cannot reach, and that it undoes a change that would trap it. Exits with code 1 if
## any check fails.
##   godot --headless --path . --script res://tests/check_orders.gd
extends SceneTree

## Size of the flat test map.
const MAP_SIZE := Vector3i(24, 24, 8)
## Centre cell of the test map's supply area's top layer.
const SUPPLY_CENTRE := Vector3i(4, 12, 1)
## Centre cell of the supply area on the dirt map.
const DIRT_SUPPLY_CENTRE := Vector3i(4, 12, 5)
## Simulated seconds a steward gets to dig the deep hole.
const DIG_SECONDS := 120.0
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
	_check_order_tools()
	_check_climb_time()
	_check_steward_orders()
	_check_full_loads()
	_check_unreachable_orders()
	_check_way_back()
	_check_deep_hole()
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


## On a generated map the rocks are loose, the dirt and the supply platform are
## not; the platform makes nine loose white blocks, and a new one after one is
## taken.
func _check_generated_loose() -> void:
	var generator := TerrainGenerator.new()
	generator.map_seed = 11
	generator.size = Vector3i(64, 64, 80)
	var grid := generator.generate()
	grid.clearance = Steward.CLEARANCE
	var loose_rocks := grid.find_loose_blocks(PackedByteArray([BlockType.GRAY])).size()
	var rules := BlockRules.new(grid, grid.get_water())
	# The middle supply block is out of reach, so count the flag itself.
	var loose_platform := grid.find_blocks(BlockType.WHITE).filter(grid.is_loose).size()
	rules.update()
	var loose_whites := grid.find_blocks(BlockType.WHITE).filter(grid.is_loose)
	var taken: Vector3i = generator.supply_centre + Block.UP
	grid.set_block(taken, BlockType.EMPTY)
	for tick in WhiteBlock.SUPPLY_TICKS:
		rules.update()
	var is_early := grid.get_block(taken) != BlockType.EMPTY
	rules.update()
	var is_refilled := grid.is_loose(taken) and grid.find_blocks(BlockType.WHITE).size() == 18
	_expect(loose_platform == 0 and loose_whites.size() == 9 and not is_early and is_refilled, "supply: %d loose platform blocks, %d made, refilled %s" % [loose_platform, loose_whites.size(), is_refilled])
	var loose_dirt := grid.find_loose_blocks(PackedByteArray([BlockType.BROWN])).size()
	_expect(loose_rocks > 0 and loose_dirt == 0, "generated map: %d loose rocks, %d loose dirt" % [loose_rocks, loose_dirt])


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


## Clicks and drags with the order tools: build clicks stack, a drag seen from
## above or from low down stays on the ground pointed at, one along a wall
## orders a wall, the preview shows
## the same cells, the remove tool deletes orders, automatic ones too, and a
## right click or Escape turns the tool off, but a right drag does not.
func _check_order_tools() -> void:
	var grid := BlockGrid.create(Vector3i(12, 12, 12))
	grid.fill_box(Vector3i.ZERO, Vector3i(12, 12, 3), BlockType.GRAY)
	var camera := Camera3D.new()
	root.add_child(camera)
	var tools := OrderTools.new(grid, camera, SUPPLY_CENTRE)
	root.add_child(tools)
	var previews := []
	tools.preview_changed.connect(func(cells: Array[Vector3i], _color: Color) -> void: previews.append(cells.size()))
	var start := Vector3i(5, 5, 3)
	var ground := BlockRenderer.to_world(start) - Vector3(0.0, BlockType.BLOCK_HEIGHT / 2.0, 0.0)

	camera.look_at_from_position(ground + Vector3(0.5, 15.0, 6.0), ground)
	tools._set_tool(false, BlockType.WHITE)
	var pressed := camera.unproject_position(ground)
	_drag(tools, pressed, pressed)
	_drag(tools, pressed, pressed)
	_expect(grid.find_orders() == [start, start + Block.UP], "two build clicks stack: %s" % [grid.find_orders()])
	tools._set_tool(true, BlockType.EMPTY)
	_drag(tools, pressed, pressed)
	_expect(grid.find_orders() == [start], "a remove click clears the top order: %s" % [grid.find_orders()])
	_drag(tools, pressed, pressed)

	tools._set_tool(false, BlockType.WHITE)
	previews.clear()
	_drag(tools, pressed, camera.unproject_position(ground + Vector3(3.0, 0.0, 2.0)))
	var floor_orders := grid.find_orders()
	_expect(floor_orders.size() == 12 and floor_orders[0] == start and floor_orders[-1] == start + Vector3i(3, 2, 0) and previews == [1, 12, 0],
		"a drag from above orders a 4 x 3 floor: %d orders, previews %s" % [floor_orders.size(), previews])
	tools._set_tool(true, BlockType.EMPTY)
	_drag(tools, pressed, camera.unproject_position(ground + Vector3(3.0, 0.0, 2.0)))
	_expect(grid.find_orders().is_empty(), "a remove drag from an order clears the floor, %d left" % grid.find_orders().size())

	# A low view: a remove drag stays on the ground it points at.
	camera.look_at_from_position(ground + Vector3(0.5, 4.0, 15.0), ground)
	pressed = camera.unproject_position(ground)
	_drag(tools, pressed, camera.unproject_position(ground + Vector3(3.0, 0.0, 4.0)))
	var removals := grid.find_orders()
	_expect(removals.size() == 20 and removals.all(func(cell: Vector3i) -> bool: return cell.z == start.z - 1), "a low remove drag marks 4 x 5 of the ground: %d orders" % removals.size())
	_drag(tools, pressed, camera.unproject_position(ground + Vector3(3.0, 0.0, 4.0)))

	# A wall behind the start cell.
	grid.fill_box(Vector3i(0, 4, start.z), Vector3i(12, 5, start.z + 5), BlockType.GRAY)
	tools._set_tool(false, BlockType.WHITE)
	var wall_point := ground + Vector3(0.0, BlockType.BLOCK_HEIGHT / 2.0, -0.5)
	_drag(tools, camera.unproject_position(wall_point), camera.unproject_position(wall_point + Vector3(3.0, 2.0 * BlockType.BLOCK_HEIGHT, 0.0)))
	var wall_orders := grid.find_orders()
	_expect(wall_orders.size() == 12 and wall_orders[0] == start and wall_orders[-1] == start + Vector3i(3, 0, 2), "a drag along a wall orders a 4 x 3 wall: %d orders" % wall_orders.size())
	for cell in wall_orders:
		grid.set_order(cell, BlockGrid.ORDER_NONE, 0, 0)

	grid.set_order(start, BlockGrid.ORDER_BUILD, BlockType.WHITE, OrderJob.AUTOMATIC_PRIORITY)
	tools._set_tool(true, BlockType.EMPTY)
	_drag(tools, pressed, pressed)
	_expect(grid.get_order(start) == BlockGrid.ORDER_NONE and grid.get_order(start - Block.UP) == BlockGrid.ORDER_NONE, "a remove click deletes an automatic order and leaves the block below")
	_drag(tools, pressed, pressed + Vector2(30.0, 0.0), MOUSE_BUTTON_RIGHT)
	var kept_by_drag := tools.is_removing()
	_drag(tools, pressed, pressed, MOUSE_BUTTON_RIGHT)
	var off_by_click := not tools.is_removing()
	tools._set_tool(false, BlockType.WHITE)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	tools._unhandled_input(escape)
	_expect(kept_by_drag and off_by_click and tools.build_type == BlockType.EMPTY, "tool kept by a right drag %s, off by a right click %s and Escape %s" % [kept_by_drag, off_by_click, tools.build_type == BlockType.EMPTY])
	tools.free()
	camera.free()


## Presses, moves and releases a mouse button on the order tools.
##
## [param tools]: The order tools.
## [param from]: Where it is pressed, in viewport pixels.
## [param to]: Where it is released.
## [param button]: The button.
func _drag(tools: OrderTools, from: Vector2, to: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = button
	press.pressed = true
	press.position = from
	tools._unhandled_input(press)
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.relative = to - from
	tools._unhandled_input(motion)
	var release := InputEventMouseButton.new()
	release.button_index = button
	release.position = to
	tools._unhandled_input(release)


## A step up takes [constant Steward.CLIMB_TIME] times as long as a level step.
func _check_climb_time() -> void:
	var start := Vector3i(1, 1, 1)
	var level_seconds := _step_seconds(start, start + Vector3i(1, 0, 0))
	var climb_seconds := _step_seconds(start, start + Vector3i(1, 0, 1))
	_expect(absf(climb_seconds / level_seconds - Steward.CLIMB_TIME) < 0.02, "level step %.3f s, step up %.3f s" % [level_seconds, climb_seconds])


## Walks a steward one step.
##
## [param from]: The cell it starts in.
## [param to]: The cell it walks to; a block is put below it.
##
## Returns: Seconds the step took.
func _step_seconds(from: Vector3i, to: Vector3i) -> float:
	var grid := BlockGrid.create(Vector3i(4, 4, 8), Steward.CLEARANCE)
	grid.fill_box(Vector3i.ZERO, Vector3i(4, 4, 1), BlockType.GRAY)
	grid.set_block(to - Block.UP, BlockType.GRAY)
	var steward := Steward.new(grid, grid.get_water(), from)
	steward._path.assign([to])
	steward._is_target = func(_cell: Vector3i) -> bool: return false
	var seconds := 0.0
	while steward.cell != to and seconds < 5.0:
		steward._walk(Steward.SPEED * 0.001)
		seconds += 0.001
	steward.free()
	return seconds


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


## A steward takes five blocks for five build orders before building any, and
## five removed blocks before storing any; every order is met.
func _check_full_loads() -> void:
	for is_build: bool in [true, false]:
		var grid := _flat_map()
		for x in Steward.MAX_BLOCKS:
			var cell := Vector3i(12 + x, 4, 1)
			if is_build:
				grid.set_order(cell, BlockGrid.ORDER_BUILD, BlockType.WHITE, OrderJob.PLAYER_PRIORITY)
			else:
				grid.set_block(cell, BlockType.BROWN)
				grid.set_order(cell, BlockGrid.ORDER_REMOVE, 0, OrderJob.PLAYER_PRIORITY)
		var steward := Steward.new(grid, grid.get_water(), Vector3i(12, 12, 1))
		steward.job = OrderJob.new(grid, SUPPLY_CENTRE)
		root.add_child(steward)
		var load_sizes: Array[int] = [0]
		var seconds := 0.0
		while seconds < MAX_SECONDS and not (grid.find_orders().is_empty() and steward.carried_types.is_empty()):
			steward._process(STEP_SECONDS)
			OS.delay_usec(200)
			seconds += STEP_SECONDS
			if steward.carried_types.size() != load_sizes[-1]:
				load_sizes.append(steward.carried_types.size())
		steward.free()
		var is_stored := is_build or grid.find_loose_blocks(PackedByteArray([BlockType.BROWN])).size() == Steward.MAX_BLOCKS
		_expect(load_sizes == [0, 1, 2, 3, 4, 5, 4, 3, 2, 1, 0] and is_stored, "%s five blocks in one trip, %.1f s: loads %s" % ["builds" if is_build else "removes", seconds, load_sizes])


## Player orders with no place to stand beside them, and on a tower with no way
## up, do not keep a steward from an automatic order.
func _check_unreachable_orders() -> void:
	var grid := _flat_map()
	var floating := Vector3i(8, 20, 6)
	var tower_top := Vector3i(17, 17, 6)
	grid.fill_box(Vector3i(16, 16, 1), Vector3i(19, 19, 6), BlockType.GRAY)
	var automatic := Vector3i(12, 6, 1)
	grid.set_order(floating, BlockGrid.ORDER_BUILD, BlockType.WHITE, OrderJob.PLAYER_PRIORITY)
	grid.set_order(tower_top, BlockGrid.ORDER_BUILD, BlockType.WHITE, OrderJob.PLAYER_PRIORITY)
	grid.set_order(automatic, BlockGrid.ORDER_BUILD, BlockType.WHITE, OrderJob.AUTOMATIC_PRIORITY)
	var steward := Steward.new(grid, grid.get_water(), Vector3i(12, 12, 1))
	steward.job = OrderJob.new(grid, SUPPLY_CENTRE)
	root.add_child(steward)
	var seconds := 0.0
	while seconds < MAX_SECONDS and grid.get_block(automatic) != BlockType.WHITE:
		steward._process(STEP_SECONDS)
		OS.delay_usec(200)
		seconds += STEP_SECONDS
	steward.free()
	_expect(grid.is_in_reach(tower_top) and not grid.is_in_reach(floating), "a place to stand beside the tower top, none beside the floating order")
	_expect(grid.get_block(automatic) == BlockType.WHITE and grid.find_orders().size() == 2, "automatic order built past two unreachable player orders in %.1f s" % seconds)


## A map with 5 layers of dirt, so a steward stands at z = 5, and a supply area
## of loose white blocks on it.
##
## Returns: The grid.
func _dirt_map() -> BlockGrid:
	var grid := BlockGrid.create(Vector3i(24, 24, 12), Steward.CLEARANCE)
	grid.fill_box(Vector3i.ZERO, Vector3i(24, 24, 5), BlockType.BROWN)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var cell := DIRT_SUPPLY_CENTRE + Vector3i(dx, dy, 0)
			grid.set_block(cell, BlockType.WHITE)
			grid.set_loose(cell, true)
	return grid


## In a hole 2 deep with one step out, a steward ordered to remove the step, or
## to build on it, undoes that after thinking and the order is cancelled.
func _check_way_back() -> void:
	for is_build: bool in [false, true]:
		var grid := _dirt_map()
		grid.fill_box(Vector3i(14, 10, 3), Vector3i(16, 11, 5), BlockType.EMPTY)
		grid.set_block(Vector3i(16, 10, 4), BlockType.EMPTY)
		var target := Vector3i(16, 10, 4 if is_build else 3)
		var old_type := grid.get_block(target)
		grid.set_state(target, 0, 0 if is_build else 7)
		var steward := Steward.new(grid, grid.get_water(), Vector3i(15, 10, 3))
		if is_build:
			steward.carried_types = [BlockType.WHITE]
			steward.is_delivering = true
			grid.set_order(target, BlockGrid.ORDER_BUILD, BlockType.WHITE, OrderJob.PLAYER_PRIORITY)
		else:
			grid.set_order(target, BlockGrid.ORDER_REMOVE, 0, OrderJob.PLAYER_PRIORITY)
		var job := OrderJob.new(grid, DIRT_SUPPLY_CENTRE)
		steward.job = job
		root.add_child(steward)
		var changed_at := -1.0
		var undone_at := -1.0
		var seconds := 0.0
		while seconds < 10.0 and undone_at < 0.0:
			steward._process(STEP_SECONDS)
			OS.delay_usec(200)
			seconds += STEP_SECONDS
			if changed_at < 0.0 and grid.get_block(target) != old_type:
				changed_at = seconds
			elif changed_at >= 0.0 and grid.get_block(target) == old_type:
				undone_at = seconds
		var is_restored := grid.get_state(target, 0) == (0 if is_build else 7) and steward.carried_types.size() == int(is_build)
		_expect(changed_at > 0.0 and is_equal_approx(undone_at - changed_at, Steward.RECONSIDER_SECONDS) and is_restored and grid.find_orders().is_empty() and job._way_back.has_way(steward),
			"%s the only step out is undone after %.1f s, order cancelled" % ["building on" if is_build else "removing", undone_at - changed_at])
		steward.free()


## A steward ordered to dig a hole 4 x 4 and 4 deep is never cut off for longer
## than it thinks. It does not finish the hole: the middle ends up out of reach.
func _check_deep_hole() -> void:
	var grid := _dirt_map()
	for z in range(1, 5):
		for y in range(10, 14):
			for x in range(14, 18):
				grid.set_order(Vector3i(x, y, z), BlockGrid.ORDER_REMOVE, 0, OrderJob.PLAYER_PRIORITY)
	var steward := Steward.new(grid, grid.get_water(), Vector3i(13, 12, 5))
	var job := OrderJob.new(grid, DIRT_SUPPLY_CENTRE)
	steward.job = job
	root.add_child(steward)
	var trapped_seconds := 0.0
	var longest_trapped := 0.0
	var seconds := 0.0
	while seconds < DIG_SECONDS and not (grid.find_orders().is_empty() and steward.carried_types.is_empty()):
		steward._process(STEP_SECONDS)
		OS.delay_usec(200)
		seconds += STEP_SECONDS
		trapped_seconds = 0.0 if job._way_back.has_way(steward) else trapped_seconds + STEP_SECONDS
		longest_trapped = maxf(longest_trapped, trapped_seconds)
	var left := 0
	for z in range(1, 5):
		for y in range(10, 14):
			for x in range(14, 18):
				left += int(grid.get_block(Vector3i(x, y, z)) != BlockType.EMPTY)
	_expect(job._way_back.has_way(steward) and longest_trapped <= Steward.RECONSIDER_SECONDS + STEP_SECONDS and left < 64,
		"deep hole: %d of 64 blocks left and %d orders open after %.0f s, cut off for at most %.1f s" % [left, grid.find_orders().size(), seconds, longest_trapped])
	steward.free()
