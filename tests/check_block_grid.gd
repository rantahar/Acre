## Block grid check: cell states and neighbour queries.
##
## Checks that a cell's states are kept, and set to 0 when its block type
## changes, that neighbour counts see the right cells in each neighbourhood,
## for one cell and for many, that the highest, lowest and summed neighbour state
## look only at neighbours of the given type, and that neighbour water counts
## only visible water while the water sum adds all of it, and that the grid
## creates and owns its water, and keeps its sources current, and that the path
## search counts steps up as dearer, and that reach is two levels down and up. Exits with code 1 if any check fails.
##   godot --headless --path . --script res://tests/check_block_grid.gd
extends SceneTree

var _failures := 0


## Runs every check and quits with the exit code.
func _init() -> void:
	_check_states()
	_check_neighbour_counts()
	_check_max_neighbour_state()
	_check_min_neighbour_state()
	_check_sum_neighbour_state()
	_check_neighbour_water()
	_check_grid_water()
	_check_climb_cost()
	_check_reach()
	print("block grid: %s" % ("all checks passed" if _failures == 0 else "%d checks failed" % _failures))
	quit(1 if _failures > 0 else 0)


## Prints the result of a check and counts a failure.
##
## [param ok]: Whether the check passed.
## [param what]: What was checked.
func _expect(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failures += 1


## A state is kept when the same type is set again, and becomes 0 when the
## type changes, also by fill_box.
func _check_states() -> void:
	var grid := BlockGrid.create(Vector3i(3, 3, 3))
	var cell := Vector3i(1, 1, 1)
	grid.set_block(cell, BlockType.GREEN)
	grid.set_state(cell, 0, 7)
	grid.set_block(cell, BlockType.GREEN)
	_expect(grid.get_state(cell, 0) == 7, "state kept when the type stays")
	grid.set_block(cell, BlockType.BROWN)
	_expect(grid.get_state(cell, 0) == 0, "state 0 when the type changes")
	grid.set_state(cell, 0, 5)
	grid.fill_box(Vector3i.ZERO, Vector3i(3, 3, 3), BlockType.GRAY)
	_expect(grid.get_state(cell, 0) == 0, "state 0 when fill_box changes the type")
	_expect(BlockGrid.CELL_STATES >= 1, "%d states per cell" % BlockGrid.CELL_STATES)


## A full 3 x 3 x 3 cube of white around an empty middle has 6 face, 8 layer,
## 26 in all, 4 side, 1 above and 1 below neighbours; a corner cell sees
## only the neighbours inside the grid.
func _check_neighbour_counts() -> void:
	var grid := BlockGrid.create(Vector3i(3, 3, 3))
	grid.fill_box(Vector3i.ZERO, Vector3i(3, 3, 3), BlockType.WHITE)
	var middle := Vector3i(1, 1, 1)
	grid.set_block(middle, BlockType.EMPTY)
	var counts := [
		grid.count_neighbours(middle, BlockType.WHITE, BlockGrid.FACE_NEIGHBOURS),
		grid.count_neighbours(middle, BlockType.WHITE, BlockGrid.LAYER_NEIGHBOURS),
		grid.count_neighbours(middle, BlockType.WHITE, BlockGrid.ALL_NEIGHBOURS),
	]
	_expect(counts == [6, 8, 26], "middle: face, layer, all neighbours %s" % [counts])
	var single_counts := [
		grid.count_neighbours(middle, BlockType.WHITE, BlockGrid.SIDE_NEIGHBOURS),
		grid.count_neighbours(middle, BlockType.WHITE, BlockGrid.ABOVE_NEIGHBOUR),
		grid.count_neighbours(middle, BlockType.WHITE, BlockGrid.BELOW_NEIGHBOUR),
	]
	_expect(single_counts == [4, 1, 1], "middle: side, above, below neighbours %s" % [single_counts])
	var corner := Vector3i(0, 0, 0)
	var corner_counts := grid.count_neighbours_each([middle, corner], BlockType.WHITE, BlockGrid.ALL_NEIGHBOURS)
	_expect(corner_counts == PackedInt32Array([26, 6]), "each: middle and corner %s" % [corner_counts])
	_expect(grid.count_neighbours(corner, BlockType.EMPTY, BlockGrid.FACE_NEIGHBOURS) == 0, "corner touches the empty middle only diagonally")


## The highest state among green face neighbours ignores other types and
## diagonal cells; a cell with no green neighbour gets 0.
func _check_max_neighbour_state() -> void:
	var grid := BlockGrid.create(Vector3i(3, 3, 1))
	var middle := Vector3i(1, 1, 0)
	grid.set_block(Vector3i(0, 1, 0), BlockType.GREEN)
	grid.set_state(Vector3i(0, 1, 0), 0, 4)
	grid.set_block(Vector3i(2, 1, 0), BlockType.GREEN)
	grid.set_state(Vector3i(2, 1, 0), 0, 6)
	grid.set_block(Vector3i(1, 0, 0), BlockType.BROWN)
	grid.set_state(Vector3i(1, 0, 0), 0, 9)
	grid.set_block(Vector3i(0, 0, 0), BlockType.GREEN)
	grid.set_state(Vector3i(0, 0, 0), 0, 8)
	var highest_state := grid.max_neighbour_state(middle, BlockType.GREEN, 0, BlockGrid.FACE_NEIGHBOURS)
	_expect(highest_state == 6, "highest green face neighbour state (%d)" % highest_state)
	var highest_states := grid.max_neighbour_state_each([middle, Vector3i(2, 2, 0)], BlockType.GREEN, 0, BlockGrid.FACE_NEIGHBOURS)
	_expect(highest_states == PackedInt32Array([6, 6]), "each: %s" % [highest_states])
	_expect(grid.max_neighbour_state(Vector3i(2, 0, 0), BlockType.WHITE, 0, BlockGrid.FACE_NEIGHBOURS) == 0, "no neighbour of the type gives 0")


## Builds a 3 x 3 x 1 grid with green blocks of state 4 and 6 left and right
## of the middle, a brown block of state 9 below it and a green block of state
## 8 on a diagonal.
##
## Returns: The grid.
func _states_grid() -> BlockGrid:
	var grid := BlockGrid.create(Vector3i(3, 3, 1))
	grid.set_block(Vector3i(0, 1, 0), BlockType.GREEN)
	grid.set_state(Vector3i(0, 1, 0), 0, 4)
	grid.set_block(Vector3i(2, 1, 0), BlockType.GREEN)
	grid.set_state(Vector3i(2, 1, 0), 0, 6)
	grid.set_block(Vector3i(1, 0, 0), BlockType.BROWN)
	grid.set_state(Vector3i(1, 0, 0), 0, 9)
	grid.set_block(Vector3i(0, 0, 0), BlockType.GREEN)
	grid.set_state(Vector3i(0, 0, 0), 0, 8)
	return grid


## The lowest state among green face neighbours ignores other types and
## diagonal cells; a cell with no green neighbour gets 0.
func _check_min_neighbour_state() -> void:
	var grid := _states_grid()
	var middle := Vector3i(1, 1, 0)
	var lowest_state := grid.min_neighbour_state(middle, BlockType.GREEN, 0, BlockGrid.FACE_NEIGHBOURS)
	_expect(lowest_state == 4, "lowest green face neighbour state (%d)" % lowest_state)
	var lowest_states := grid.min_neighbour_state_each([middle, Vector3i(2, 2, 0)], BlockType.GREEN, 0, BlockGrid.FACE_NEIGHBOURS)
	_expect(lowest_states == PackedInt32Array([4, 6]), "each: %s" % [lowest_states])
	_expect(grid.min_neighbour_state(Vector3i(2, 0, 0), BlockType.WHITE, 0, BlockGrid.FACE_NEIGHBOURS) == 0, "no neighbour of the type gives 0 as the lowest")


## The sum of states over green face neighbours ignores other types and
## diagonal cells; a cell with no green neighbour gets 0.
func _check_sum_neighbour_state() -> void:
	var grid := _states_grid()
	var middle := Vector3i(1, 1, 0)
	var state_sum := grid.sum_neighbour_state(middle, BlockType.GREEN, 0, BlockGrid.FACE_NEIGHBOURS)
	_expect(state_sum == 10, "sum of green face neighbour states (%d)" % state_sum)
	var state_sums := grid.sum_neighbour_state_each([middle, Vector3i(2, 2, 0)], BlockType.GREEN, 0, BlockGrid.FACE_NEIGHBOURS)
	_expect(state_sums == PackedInt32Array([10, 6]), "each: %s" % [state_sums])
	_expect(grid.sum_neighbour_state(Vector3i(2, 0, 0), BlockType.WHITE, 0, BlockGrid.FACE_NEIGHBOURS) == 0, "no neighbour of the type sums to 0")


## Around the middle of a 3 x 3 x 1 grid with 5 units on a face, 0.5 (not
## visible) on another face and 3 on a diagonal: 1 visible face neighbour, 2
## in all; the water sums are 5.5 over faces and 8.5 over all neighbours.
func _check_neighbour_water() -> void:
	var grid := BlockGrid.create(Vector3i(3, 3, 1))
	var water := grid.get_water()
	water.add(Vector3i(0, 1, 0), 5.0)
	water.add(Vector3i(2, 1, 0), 0.5)
	water.add(Vector3i(0, 0, 0), 3.0)
	var middle := Vector3i(1, 1, 0)
	var face_count := grid.count_water_neighbours(middle, BlockGrid.FACE_NEIGHBOURS)
	var all_counts := grid.count_water_neighbours_each([middle], BlockGrid.ALL_NEIGHBOURS)
	_expect(face_count == 1 and all_counts == PackedInt32Array([2]), "visible water neighbours: %d on faces, %s in all" % [face_count, all_counts])
	var face_sum := grid.sum_neighbour_water(middle, BlockGrid.FACE_NEIGHBOURS)
	var all_sums := grid.sum_neighbour_water_each([middle], BlockGrid.ALL_NEIGHBOURS)
	_expect(is_equal_approx(face_sum, 5.5) and is_equal_approx(all_sums[0], 8.5), "neighbour water: %.1f on faces, %.1f in all" % [face_sum, all_sums[0]])


## A grid has its water from creation and owns it: the water stays when
## GDScript lets go of it, a source block set after creation becomes a source,
## and a water kept after its grid is freed finds no cells.
func _check_grid_water() -> void:
	var grid := BlockGrid.create(Vector3i(3, 3, 3))
	var water := grid.get_water()
	var has_water := water != null
	water.add(Vector3i(0, 1, 0), 5.0)
	water = null
	var kept := grid.count_water_neighbours(Vector3i(1, 1, 0), BlockGrid.FACE_NEIGHBOURS) == 1
	grid.set_block(Vector3i(1, 1, 2), BlockType.SOURCE)
	water = grid.get_water()
	var before_source := _total_water(water, grid.size)
	water.tick()
	var source_runs := _total_water(water, grid.size) > before_source
	grid.set_block(Vector3i(2, 2, 2), BlockType.SOURCE)
	grid.set_block(Vector3i(2, 2, 2), BlockType.EMPTY)
	water.take(Vector3i(2, 2, 2), 1000.0)
	water.tick()
	var removed_stops := water.get_amount(Vector3i(2, 2, 2)) < 1.0
	grid = null
	var detached := water.get_amount(Vector3i(0, 1, 0)) == 0.0
	water.tick()
	_expect(has_water and kept and source_runs and removed_stops and detached, "grid water: created %s, kept %s, new source runs %s, removed source stops %s, detached after the grid %s" % [has_water, kept, source_runs, removed_stops, detached])


## Adds up the water in every cell of a grid.
##
## [param water]: The grid's water.
## [param size]: The grid's size.
##
## Returns: The units of water in the grid.
func _total_water(water: Water, size: Vector3i) -> float:
	var total_units := 0.0
	for z in size.z:
		for y in size.y:
			for x in size.x:
				total_units += water.get_amount(Vector3i(x, y, z))
	return total_units


## A path goes around a hill of four steps up (cost 32), though the way around
## has two more steps (cost 30).
func _check_climb_cost() -> void:
	var grid := BlockGrid.create(Vector3i(10, 2, 10))
	grid.fill_box(Vector3i.ZERO, Vector3i(10, 2, 1), BlockType.GRAY)
	for x in range(1, 8):
		grid.fill_box(Vector3i(x, 0, 1), Vector3i(x + 1, 1, 1 + mini(x, 8 - x)), BlockType.GRAY)
	var path: Array = grid.find_path(Vector3i(0, 0, 1), [Vector3i(9, 0, 1)]).get("path", [])
	var is_level := path.all(func(cell: Vector3i) -> bool: return cell.z == 1)
	_expect(path.size() == 11 and is_level, "path goes around a hill: %s" % [path])


## On flat ground with the standing cells at z = 5, cells 2 levels below to 2
## above that are in reach.
func _check_reach() -> void:
	var grid := BlockGrid.create(Vector3i(3, 3, 12))
	grid.fill_box(Vector3i.ZERO, Vector3i(3, 3, 5), BlockType.GRAY)
	var levels := range(12).filter(func(z: int) -> bool: return grid.is_in_reach(Vector3i(1, 1, z)))
	_expect(levels == [3, 4, 5, 6, 7], "levels in reach from level 5: %s" % [levels])
