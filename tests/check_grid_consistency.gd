## Grid consistency check: the drawn blocks always match the grid.
##
## Runs a steward working the patch orders on a generated map with water
## flowing.
## After every block change, checks that the renderer draws exactly the grid's
## blocks and that the block counts, with the carried block and leaving out
## water bundles (made from carried water), stay the same. Succeeds when the
## patch is first watered; exits with code 1 on a mismatch or if that does not
## happen within [constant MAX_SECONDS].
##
## Run with:
## godot --headless --path . --script res://tests/check_grid_consistency.gd
extends SceneTree

## Seed of the generated map.
const MAP_SEED := 11
## Simulated seconds per frame.
const STEP_SECONDS := 0.125
## Simulated seconds after which an unfinished job fails the check.
const MAX_SECONDS := 300.0

var _grid: BlockGrid
var _water: Water
var _renderer: BlockRenderer
var _steward: Steward
var _patch: PatchOrders
## Blocks of each type at the start.
var _start_counts: Dictionary
## Number of block changes seen.
var _changes := 0
## Whether a block change waits to be checked.
var _pending := false
## Simulated seconds so far.
var _seconds := 0.0
var _failed := false


## Sets up the map, water, renderer and a steward with its job.
func _init() -> void:
	var generator := TerrainGenerator.new()
	generator.map_seed = MAP_SEED
	_grid = generator.generate()
	_grid.clearance = Steward.CLEARANCE
	_water = _grid.get_water()
	_renderer = BlockRenderer.new()
	root.add_child(_renderer)
	_renderer.show_grid(_grid)
	# The steward starts on the ground in the middle column.
	var column := Vector2i(_grid.size.x / 2, _grid.size.y / 2)
	var start := Vector3i(column.x, column.y, _grid.size.z - 1)
	while start.z > 0 and _grid.get_block(start - Vector3i(0, 0, 1)) == BlockType.EMPTY:
		start.z -= 1
	_steward = Steward.new(_grid, _water, start)
	_patch = PatchOrders.new(_grid, column)
	var job := OrderJob.new(_grid, generator.supply_centre)
	job.planners.append(_patch)
	_steward.job = job
	_steward.blocks_changed.connect(_on_blocks_changed)
	_start_counts = _counts()


## Redraws the grid and marks the change for checking in the next frame.
func _on_blocks_changed() -> void:
	_renderer.show_grid(_grid)
	_changes += 1
	_pending = true


## Steps the steward and the water by [constant STEP_SECONDS]. A change is
## checked in the frame after it, once the replaced meshes are freed.
##
## [param _delta]: Unused.
##
## Returns: True, ending the run, after a failure or when the job is done.
func _process(_delta: float) -> bool:
	if _failed:
		return true
	if _pending:
		_pending = false
		_check()
	if _patch.is_watered():
		print("OK: %d block changes checked, patch watered after %.1f s" % [_changes, _seconds])
		_steward.free()
		return true
	if _seconds > MAX_SECONDS:
		_fail("patch not watered after %.0f s (%d orders open)" % [MAX_SECONDS, _grid.find_orders().size()])
	_steward._process(STEP_SECONDS)
	_water.tick()
	_seconds += STEP_SECONDS
	return false


## Checks that the drawn blocks equal the grid's, and the block counts with a
## carried block equal the starting counts.
func _check() -> void:
	var drawn := _renderer.drawn_blocks()
	var blocks := 0
	for z in _grid.size.z:
		for y in _grid.size.y:
			for x in _grid.size.x:
				var cell := Vector3i(x, y, z)
				var type := _grid.get_block(cell)
				if type == BlockType.EMPTY:
					continue
				blocks += 1
				if drawn.get(cell, BlockType.EMPTY) != type:
					_fail("cell %s is %d in the grid but drawn as %d" % [cell, type, drawn.get(cell, 0)])
	if drawn.size() != blocks:
		_fail("%d blocks drawn, %d in the grid" % [drawn.size(), blocks])
	var counts := _counts()
	# BLUE in the hands is carried water, not a block; water bundles are made
	# from carried water.
	if _steward.carrying != BlockType.EMPTY and _steward.carrying != BlockType.BLUE:
		counts[_steward.carrying] = counts.get(_steward.carrying, 0) + 1
	counts.erase(BlockType.WATER_BUNDLE)
	if counts != _start_counts:
		_fail("block counts changed: %s, at start %s" % [counts, _start_counts])


## Counts the grid's blocks by type.
##
## Returns: Type to count of the grid's blocks.
func _counts() -> Dictionary:
	var counts := {}
	for z in _grid.size.z:
		for y in _grid.size.y:
			for x in _grid.size.x:
				var type := _grid.get_block(Vector3i(x, y, z))
				if type != BlockType.EMPTY:
					counts[type] = counts.get(type, 0) + 1
	return counts


## Prints the first failure and quits with code 1.
##
## [param message]: What went wrong.
func _fail(message: String) -> void:
	if not _failed:
		printerr("FAIL: " + message)
	_failed = true
	quit(1)
