## Grid consistency check: the drawn blocks always match the grid.
##
## Runs a steward's first job on a generated map with water flowing. After
## every block change it checks that the BlockRenderer draws exactly the
## grid's blocks, and that blocks are only moved: the grid's blocks plus the
## one the steward carries add up to the starting count of every type. Exits
## with code 1 on the first mismatch.
##   godot --headless --path . --script res://tests/check_grid_consistency.gd
extends SceneTree

const MAP_SEED := 11
const STEP_SECONDS := 0.125
const MAX_SECONDS := 300.0

var _grid: BlockGrid
var _water: Water
var _renderer: BlockRenderer
var _steward: Steward
var _job: FirstJob
var _start_counts: Dictionary
var _changes := 0
var _pending := false
var _seconds := 0.0
var _failed := false


func _init() -> void:
	var generator := TerrainGenerator.new()
	generator.map_seed = MAP_SEED
	_grid = generator.generate()
	_grid.clearance = Steward.CLEARANCE
	_water = Water.new(_grid)
	_renderer = BlockRenderer.new()
	root.add_child(_renderer)
	_renderer.show_grid(_grid)
	var column := Vector2i(_grid.size.x / 2, _grid.size.y / 2)
	var start := Vector3i(column.x, column.y, _grid.size.z - 1)
	while start.z > 0 and _grid.get_block(start - Vector3i(0, 0, 1)) == BlockType.EMPTY:
		start.z -= 1
	_steward = Steward.new(_grid, _water, start)
	_job = FirstJob.new(_grid, _water, column)
	_steward.job = _job
	_steward.blocks_changed.connect(_on_blocks_changed)
	_start_counts = _counts()


func _on_blocks_changed() -> void:
	_renderer.show_grid(_grid)
	_changes += 1
	_pending = true


## Steps the simulation once per frame; the check runs a frame after a
## change, once the replaced meshes are freed.
func _process(_delta: float) -> bool:
	if _failed:
		return true
	if _pending:
		_pending = false
		_check()
	if _job.step == FirstJob.Step.DONE:
		print("OK: %d block changes checked, job done after %.1f s" % [_changes, _seconds])
		_steward.free()
		return true
	if _seconds > MAX_SECONDS:
		_fail("job not done after %.0f s (step %d)" % [MAX_SECONDS, _job.step])
	_steward._process(STEP_SECONDS)
	_water.tick()
	_seconds += STEP_SECONDS
	return false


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
	if _steward.carrying != BlockType.EMPTY and _steward.carrying != BlockType.BLUE:
		counts[_steward.carrying] = counts.get(_steward.carrying, 0) + 1
	if counts != _start_counts:
		_fail("block counts changed: %s, at start %s" % [counts, _start_counts])


## Number of blocks of each type in the grid.
func _counts() -> Dictionary:
	var counts := {}
	for z in _grid.size.z:
		for y in _grid.size.y:
			for x in _grid.size.x:
				var type := _grid.get_block(Vector3i(x, y, z))
				if type != BlockType.EMPTY:
					counts[type] = counts.get(type, 0) + 1
	return counts


func _fail(message: String) -> void:
	if not _failed:
		printerr("FAIL: " + message)
	_failed = true
	quit(1)
