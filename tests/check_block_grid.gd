## Block grid check: cell states and neighbour counts.
##
## Checks that a cell's states are kept, and set to 0 when its block type
## changes, that neighbour counts see the right cells in each neighbourhood,
## for one cell and for many, and that the highest neighbour state looks only
## at neighbours of the given type. Exits with code 1 if any check fails.
##   godot --headless --path . --script res://tests/check_block_grid.gd
extends SceneTree

var _failures := 0


## Runs every check and quits with the exit code.
func _init() -> void:
	_check_states()
	_check_neighbour_counts()
	_check_max_neighbour_state()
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
