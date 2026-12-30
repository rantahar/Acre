## Recipes check: the recipes' shapes, placing them with the tools, and the
## automatic house.
##
## Checks the walls, doorway, windows and roof of the houses, that the doorway faces
## the supply area on every side, that a click with the recipe tool orders the
## recipe, that C turns it, that a watered dirt plus grows a tree, that generated maps have
## ground for the house, and that an idle steward orders the house after
## [constant HouseOrders.IDLE_SECONDS] and builds it, and that a
## steward finishes the good house, roof too, with a stairway beside it. Exits with code 1 if any
## check fails.
##   godot --headless --path . --script res://tests/check_recipes.gd
extends SceneTree

## Size of the generated maps.
const MAP_SIZE := Vector3i(64, 64, 80)
## Seeds of the maps searched for house ground.
const SITE_SEEDS := 12
## Fewest of those maps that must have ground for the house; on some the steward
## starts on a narrow strip between a cliff and the river.
const MIN_SITES := 10
## Simulated seconds per step.
const STEP_SECONDS := 0.125
## Simulated seconds the steward gets to order and build the house.
const MAX_SECONDS := 700.0

var _failures := 0


## Runs every check in the first frame, once the tree is ready, and quits.
##
## [param _delta]: Unused.
##
## Returns: True, ending the run.
func _process(_delta: float) -> bool:
	_check_houses()
	_check_facing()
	_check_recipe_tool()
	_check_recipe_turning()
	_check_tree_recipe()
	_check_sites()
	_check_automatic_house()
	_check_good_house_with_stairs()
	print("recipes: %s" % ("all checks passed" if _failures == 0 else "%d checks failed" % _failures))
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


## Draws one wall of a recipe, top row first.
##
## [param recipe]: The recipe.
## [param quarter_turns]: Turns that bring the wall to the -y side.
##
## Returns: Rows of # for a block and . for none.
func _wall(recipe: Recipe, quarter_turns: int) -> Array[String]:
	var placed_blocks := recipe.placed_at(Vector3i.ZERO, quarter_turns)
	var low := Vector3i.ZERO
	var high := Vector3i.ZERO
	for cell in placed_blocks:
		low = low.min(cell)
		high = high.max(cell)
	var rows: Array[String] = []
	for z in range(high.z, -1, -1):
		var row := ""
		for x in range(low.x, high.x + 1):
			row += "#" if placed_blocks.has(Vector3i(x, low.y, z)) else "."
		rows.append(row)
	return rows


## Both houses have the right walls, doorway, windows and roof.
func _check_houses() -> void:
	var basic := HouseRecipe.basic()
	_expect(_wall(basic, 0) == ["####", "####", "#..#", "#..#"], "basic house front %s" % [_wall(basic, 0)])
	var plain_sides := [1, 2, 3].filter(func(turns: int) -> bool: return _wall(basic, turns) == ["####", "####", "####", "####"]).size()
	_expect(plain_sides == 3 and basic.blocks.size() == 48, "basic house: %d plain walls, %d blocks" % [plain_sides, basic.blocks.size()])
	var good := HouseRecipe.good()
	_expect(_wall(good, 0) == ["#####", "#####", "#####", "#..##", "#..##"], "good house front %s" % [_wall(good, 0)])
	var window_sides := [1, 2, 3].filter(func(turns: int) -> bool:
		return _wall(good, turns) == ["#####", "#####", "#####", "##.##", "#####"]).size()
	var roof_blocks := good.blocks.keys().filter(func(cell: Vector3i) -> bool: return cell.z == 4).size()
	_expect(window_sides == 3 and roof_blocks == 25 and good.blocks.size() == 82, "good house: %d walls with a window, %d roof blocks, %d blocks" % [window_sides, roof_blocks, good.blocks.size()])


## The doorway is on the side toward the target, whichever side that is.
func _check_facing() -> void:
	var house := HouseRecipe.basic()
	var right_sides := 0
	for direction in Block.SIDE_OFFSETS:
		var placed_blocks := house.placed_at(Vector3i.ZERO, Recipe.turns_toward(Vector3i.ZERO, direction * 20))
		var ground_layer := placed_blocks.keys().filter(func(cell: Vector3i) -> bool: return cell.z == 0)
		# The side with the doorway has only its two corners on the ground layer.
		var farthest := -100
		for cell: Vector3i in ground_layer:
			farthest = maxi(farthest, cell.x * direction.x + cell.y * direction.y)
		if ground_layer.filter(func(cell: Vector3i) -> bool: return cell.x * direction.x + cell.y * direction.y == farthest).size() == 2:
			right_sides += 1
	_expect(right_sides == 4, "doorway faces the target on %d of 4 sides" % right_sides)


## Moving with a recipe chosen previews it, a click orders it, and Escape turns
## it off.
func _check_recipe_tool() -> void:
	var grid := BlockGrid.create(Vector3i(12, 12, 8))
	grid.fill_box(Vector3i.ZERO, Vector3i(12, 12, 1), BlockType.GRAY)
	var camera := Camera3D.new()
	root.add_child(camera)
	var tools := OrderTools.new(grid, camera, Vector3i(6, 0, 1))
	root.add_child(tools)
	var previews := []
	tools.preview_changed.connect(func(cells: Array[Vector3i], _order: int, _type: int) -> void: previews.append(cells.size()))
	var ground := CellSpace.to_world(Vector3i(6, 6, 1)) - Vector3(0.0, BlockType.BLOCK_HEIGHT / 2.0, 0.0)
	camera.look_at_from_position(ground + Vector3(0.5, 15.0, 6.0), ground)
	tools._fill_recipe_menu()
	var listed: int = tools._recipe_button.get_popup().item_count
	tools._on_recipe_chosen(0)
	var motion := InputEventMouseMotion.new()
	motion.position = camera.unproject_position(ground)
	tools._unhandled_input(motion)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = motion.position
	tools._unhandled_input(press)
	var ordered := grid.find_orders().size()
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	tools._unhandled_input(escape)
	_expect(listed == 3 and previews == [48, 0] and ordered == 48 and tools._recipe_tool.recipe == null, "recipe tool: %d listed, previews %s, %d orders, off by Escape %s" % [listed, previews, ordered, tools._recipe_tool.recipe == null])
	tools.free()
	camera.free()


## C turns the previewed recipe a quarter each time, all the way round, and it
## keeps that turn when the pointer moves.
func _check_recipe_turning() -> void:
	var grid := BlockGrid.create(Vector3i(16, 16, 8))
	grid.fill_box(Vector3i.ZERO, Vector3i(16, 16, 1), BlockType.GRAY)
	var camera := Camera3D.new()
	root.add_child(camera)
	# The supply area is on the -y side, so the recipe starts with 0 turns.
	var tools := OrderTools.new(grid, camera, Vector3i(8, 0, 1))
	root.add_child(tools)
	var ground := CellSpace.to_world(Vector3i(8, 8, 1)) - Vector3(0.0, BlockType.BLOCK_HEIGHT / 2.0, 0.0)
	camera.look_at_from_position(ground + Vector3(0.5, 15.0, 6.0), ground)
	var shown := []
	tools.preview_changed.connect(func(cells: Array[Vector3i], _order: int, _type: int) -> void: shown.assign(cells))
	tools._on_recipe_chosen(0)
	var motion := InputEventMouseMotion.new()
	motion.position = camera.unproject_position(ground)
	tools._unhandled_input(motion)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_C
	key.pressed = true
	var right_turns := 0
	for turns in [1, 2, 3, 0, 1]:
		tools._unhandled_input(key)
		right_turns += int(shown == HouseRecipe.basic().placed_at(Vector3i(8, 8, 1), turns).keys())
	motion.position = camera.unproject_position(ground + Vector3(1.0, 0.0, 0.0))
	tools._unhandled_input(motion)
	var is_kept: bool = shown == HouseRecipe.basic().placed_at(Vector3i(9, 8, 1), 1).keys()
	_expect(right_turns == 5 and is_kept, "C turns the recipe: %d of 5 right, kept when moved %s" % [right_turns, is_kept])
	tools.free()
	camera.free()


## The tree recipe's plus, on stone and watered in the middle, grows a tree.
func _check_tree_recipe() -> void:
	var grid := BlockGrid.create(Vector3i(11, 11, 12))
	grid.fill_box(Vector3i.ZERO, Vector3i(11, 11, 1), BlockType.GRAY)
	var middle := Vector3i(5, 5, 1)
	var placed_blocks := TreeRecipe.new().placed_at(middle, 0)
	for cell in placed_blocks:
		grid.set_block(cell, placed_blocks[cell])
	grid.set_block(middle + Block.UP, BlockType.WATER_BUNDLE)
	var rules := BlockRules.new(grid, grid.get_water())
	for tick in 20:
		rules.update()
	_expect(placed_blocks.size() == 5 and grid.find_blocks(BlockType.WOOD).size() == 4, "a watered plus of %d dirt blocks grows a trunk of %d" % [placed_blocks.size(), grid.find_blocks(BlockType.WOOD).size()])


## Generates a map.
##
## [param map_seed]: Its seed.
##
## Returns: The generator, with "grid" set as metadata.
func _generate(map_seed: int) -> TerrainGenerator:
	var generator := TerrainGenerator.new()
	generator.size = MAP_SIZE
	generator.map_seed = map_seed
	var grid := generator.generate()
	grid.clearance = Steward.CLEARANCE
	generator.set_meta("grid", grid)
	return generator


## Most generated maps have level ground for the house within walking reach.
func _check_sites() -> void:
	var found := 0
	var slowest_ms := 0.0
	for map_seed in SITE_SEEDS:
		var generator := _generate(map_seed)
		var grid: BlockGrid = generator.get_meta("grid")
		var plan := HouseOrders.new(grid, generator.supply_centre)
		var start := OrderJob.ground_cell(grid, Vector2i(MAP_SIZE.x / 2, MAP_SIZE.y / 2))
		var started_at := Time.get_ticks_usec()
		if not plan._find_site(start).is_empty():
			found += 1
		slowest_ms = maxf(slowest_ms, (Time.get_ticks_usec() - started_at) / 1000.0)
	_expect(found >= MIN_SITES, "house ground on %d of %d maps, slowest search %.0f ms" % [found, SITE_SEEDS, slowest_ms])


## An idle steward that also waters its patch orders the house after the idle
## time and builds all of it, with the roof and the stairs.
func _check_automatic_house() -> void:
	var generator := _generate(11)
	var grid: BlockGrid = generator.get_meta("grid")
	var rules := BlockRules.new(grid, grid.get_water())
	var column := Vector2i(MAP_SIZE.x / 2, MAP_SIZE.y / 2)
	var steward := Steward.new(grid, grid.get_water(), OrderJob.ground_cell(grid, column))
	var job := OrderJob.new(grid, generator.supply_centre)
	var house := HouseOrders.new(grid, generator.supply_centre)
	job.planners.append(PatchOrders.new(grid, column))
	job.planners.append(house)
	steward.job = job
	root.add_child(steward)
	var ordered_at := -1.0
	var white_orders := -1
	var seconds := 0.0
	while seconds < MAX_SECONDS and white_orders != 0:
		steward._process(STEP_SECONDS)
		OS.delay_usec(200)
		grid.get_water().tick()
		seconds += STEP_SECONDS
		if is_zero_approx(fmod(seconds, 1.0)):
			rules.update()
		if house._is_ordered:
			if ordered_at < 0.0:
				ordered_at = seconds
			white_orders = Array(grid.find_orders()).filter(func(cell: Vector3i) -> bool: return grid.get_order_type(cell) == BlockType.WHITE).size()
	steward.free()
	_expect(ordered_at >= HouseOrders.IDLE_SECONDS and ordered_at < HouseOrders.IDLE_SECONDS + 60.0 and white_orders == 0, "house ordered at %.0f s, built by %.0f s, %d blocks left" % [ordered_at, seconds, white_orders])


## With a stairway of 4 steps beside it, a steward builds all of the good house
## on flat ground, and can walk back to the supply area.
func _check_good_house_with_stairs() -> void:
	var grid := BlockGrid.create(Vector3i(28, 28, 14), Steward.CLEARANCE)
	grid.fill_box(Vector3i.ZERO, Vector3i(28, 28, 1), BlockType.GRAY)
	var supply_centre := Vector3i(14, 3, 1)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var cell := supply_centre + Vector3i(dx, dy, 0)
			grid.set_block(cell, BlockType.WHITE)
			WhiteBlock.mark_supply(grid, cell)
	var house_cell := Vector3i(14, 16, 1)
	Recipe.order(grid, HouseRecipe.good().placed_at(house_cell, Recipe.turns_toward(house_cell, supply_centre)), Orders.PLAYER_PRIORITY)
	var stairs := OrderDrag.new(house_cell + Vector3i(3, -2, 0))
	stairs.stretch_to(stairs.start_cell + Vector3i(0, 3, 0))
	for cell in stairs.stair_cells():
		grid.set_order(cell, BlockGrid.ORDER_BUILD, BlockType.WHITE, Orders.PLAYER_PRIORITY)
	var rules := BlockRules.new(grid, grid.get_water())
	var steward := Steward.new(grid, grid.get_water(), Vector3i(14, 8, 1))
	var job := OrderJob.new(grid, supply_centre)
	steward.job = job
	root.add_child(steward)
	var seconds := 0.0
	while seconds < MAX_SECONDS and not grid.find_orders().is_empty():
		steward._process(STEP_SECONDS)
		OS.delay_usec(200)
		seconds += STEP_SECONDS
		if is_zero_approx(fmod(seconds, 1.0)):
			rules.update()
	var placed := grid.find_blocks(BlockType.WHITE).filter(func(cell: Vector3i) -> bool: return cell.y > 10).size()
	_expect(grid.find_orders().is_empty() and placed == 92 and job._way_back._has_way(steward), "good house with stairs: %d of 92 blocks in %.0f s, %d orders left, way back %s" % [placed, seconds, grid.find_orders().size(), job._way_back._has_way(steward)])
	steward.free()
