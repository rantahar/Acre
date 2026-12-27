## Steward: a figure that walks the map and carries blocks and water.
##
## A steward stands in one grid cell and glides from cell to cell at
## [constant SPEED] cells per second. Work is given as errands
## ([method run_errand]): search a path in a worker thread to a cell from which
## a target cell is in reach, walk it, then act on the target if it still
## matches. With a [member job] set, an idle steward asks it for errands.
class_name Steward
extends Node3D

## Emitted after the steward has changed blocks in the grid.
signal blocks_changed

## Walking speed in cells per second.
const SPEED := 2.0
## Size of a carried block relative to a map block.
const CARRIED_SCALE := 0.6
## Water units carried in one load: one water bundle.
const WATER_LOAD := WaterBundleBlock.WATER_UNITS
## Seconds between asks for work while idle.
const RETRY_SECONDS := 1.0
## Empty cells the steward needs, counted up from the cell it stands in.
const CLEARANCE := ceili(StewardModel.HEIGHT / BlockType.BLOCK_HEIGHT)

## The cell the steward stands in, or last left while walking.
var cell: Vector3i
## Block type carried (BlockType.BLUE for water), BlockType.EMPTY when hands are free.
var carrying := BlockType.EMPTY
## Water units carried.
var carried_water := 0.0
## Gives errands when idle: any object with next(steward: Steward) -> void.
var job: Object

var _grid: BlockGrid
var _water: Water
## Cells still to walk to, next one first. Empty when idle.
var _path: Array[Vector3i] = []
## Target of the current errand.
var _target: Vector3i
## The current errand's test, Callable(Vector3i) -> bool.
var _is_target: Callable
## The current errand's action, Callable(Vector3i); valid while on an errand.
var _action: Callable
## The block shown in the steward's hands, or null.
var _carried: MeshInstance3D
## Seconds until an idle steward next asks [member job] for an errand.
var _until_retry := 0.0
## [WorkerThreadPool] task id while searching a path, else -1.
var _thinking := -1
## The search result from [method BlockGrid.find_path].
var _found := {}


## Creates a steward standing in a cell. The grid's clearance must be [constant CLEARANCE].
##
## [param grid]: The block grid.
## [param water]: The water.
## [param start]: The starting cell.
func _init(grid: BlockGrid, water: Water, start: Vector3i) -> void:
	_grid = grid
	_water = water
	cell = start
	position = floor_of(start)
	add_child(StewardModel.new())


## Floor centre of a cell: the centre of its bottom face.
##
## [param grid_cell]: The cell.
##
## Returns: The floor centre in Godot coordinates.
static func floor_of(grid_cell: Vector3i) -> Vector3:
	return BlockRenderer.to_world(grid_cell) - Vector3(0.0, BlockType.BLOCK_HEIGHT / 2.0, 0.0)


## Starts an errand: find a path to where a target is in reach, walk it, then
## call the action on that target if it still matches. Call only while idle.
##
## [param targets]: Cells to reach; the nearest by walking distance is chosen.
## [param is_target]: Callable(Vector3i) -> bool, checked again on arrival.
## [param action]: Callable(Vector3i), such as [method pick_up] or [method pour].
##
## Returns: False when there are no targets.
func run_errand(targets: Array, is_target: Callable, action: Callable) -> bool:
	if targets.is_empty():
		return false
	_is_target = is_target
	_action = action
	_thinking = WorkerThreadPool.add_task(_think.bind(cell, targets), false, "steward thinking")
	return true


## Whether the steward is on an errand.
##
## Returns: True while thinking or walking an errand.
func is_busy() -> bool:
	return _action.is_valid()


## Takes a solid block into its hands.
##
## [param target]: The cell holding the block.
func pick_up(target: Vector3i) -> void:
	_hold(_grid.get_block(target))
	_grid.set_block(target, BlockType.EMPTY)
	blocks_changed.emit()


## Puts the carried block into a cell as a placed block, which is not loose;
## the water there and above it moves up by one cell.
##
## [param target]: The cell to place into.
func place(target: Vector3i) -> void:
	BlockType.place(_grid, _water, target, carrying)
	_hold(BlockType.EMPTY)
	blocks_changed.emit()


## Sets the carried block down in a cell as a loose block, free to take
## again; the water there and above it moves up by one cell.
##
## [param target]: The cell to set it down in.
func put_down(target: Vector3i) -> void:
	BlockType.place(_grid, _water, target, carrying)
	_grid.set_loose(target, true)
	_hold(BlockType.EMPTY)
	blocks_changed.emit()


## Takes up to [constant WATER_LOAD] units of water from a cell.
##
## [param target]: The cell to take water from.
func take_water(target: Vector3i) -> void:
	carried_water = _water.take(target, WATER_LOAD)
	_hold(BlockType.BLUE)


## Binds the carried water into a water bundle and puts it in a cell; the
## water there and above it moves up by one cell.
##
## [param target]: The cell to put the bundle in.
func pour(target: Vector3i) -> void:
	BlockType.place(_grid, _water, target, BlockType.WATER_BUNDLE)
	carried_water = 0.0
	_hold(BlockType.EMPTY)
	blocks_changed.emit()


## Collects a finished path search and walks the errand, or while idle asks
## [member job] for work.
##
## [param delta]: Seconds since the last frame.
func _process(delta: float) -> void:
	if _thinking >= 0:
		if not WorkerThreadPool.is_task_completed(_thinking):
			return
		_finish_thinking()
	if is_busy():
		_walk(SPEED * delta)
	elif job != null:
		_until_retry -= delta
		if _until_retry <= 0.0:
			_until_retry = RETRY_SECONDS
			job.next(self)


## Moves along the path and acts on arrival. Drops the errand if the next cell
## can no longer be stood in.
##
## [param travel]: Cells to move.
func _walk(travel: float) -> void:
	while travel > 0.0 and not _path.is_empty():
		if not _grid.can_stand(_path[0]):
			_end_errand()
			return
		var goal := floor_of(_path[0])
		_face(goal)
		var gap := position.distance_to(goal)
		if gap > travel:
			position = position.move_toward(goal, travel)
			return
		position = goal
		cell = _path.pop_front()
		travel -= gap
	if _path.is_empty():
		# End the errand before acting, so the action may start the next one.
		var action := _action
		var target := _target
		var matches: bool = _is_target.call(target)
		_end_errand()
		if matches:
			_face(BlockRenderer.to_world(target))
			action.call(target)


## Finds the path for the current errand into [member _found]. Runs on a worker thread.
##
## [param from]: Start cell.
## [param targets]: Target cells.
func _think(from: Vector3i, targets: Array) -> void:
	_found = _grid.find_path(from, targets)


## Takes the search result; drops the errand if no path was found.
func _finish_thinking() -> void:
	WorkerThreadPool.wait_for_task_completion(_thinking)
	_thinking = -1
	if _found.is_empty():
		_end_errand()
		return
	_path.assign(_found["path"])
	# The path starts with the cell the steward stands in.
	_path.pop_front()
	_target = _found["target"]
	_found = {}


## Waits for a running path search before the steward is freed.
##
## [param what]: The notification.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _thinking >= 0:
		WorkerThreadPool.wait_for_task_completion(_thinking)


## Drops the current errand, leaving the steward idle.
func _end_errand() -> void:
	_path.clear()
	_action = Callable()
	_is_target = Callable()


## Turns to face a point, around the vertical axis only.
##
## [param point]: The point, in Godot coordinates.
func _face(point: Vector3) -> void:
	var direction := point - position
	if Vector2(direction.x, direction.z).length() > 0.01:
		rotation.y = atan2(direction.x, direction.z)


## Sets [member carrying] and shows a small block of that type in the hands.
##
## [param type]: The block type; BlockType.EMPTY shows none.
func _hold(type: int) -> void:
	carrying = type
	if _carried != null:
		_carried.queue_free()
		_carried = null
	if type == BlockType.EMPTY:
		return
	_carried = MeshInstance3D.new()
	_carried.mesh = load(BlockType.mesh_path(type))
	_carried.scale = Vector3.ONE * CARRIED_SCALE
	var half_depth := CARRIED_SCALE / 2.0
	_carried.position = Vector3(0.0, StewardModel.BODY_MIDDLE, StewardModel.BODY_FRONT + half_depth + 0.05)
	add_child(_carried)
