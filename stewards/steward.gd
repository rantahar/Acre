## Steward: a figure that walks the map and carries blocks and water.
##
## A steward stands in one grid cell and glides from cell to cell at
## [constant SPEED] cells per second. Work is given as errands
## ([method run_errand]): search a path in a worker thread to a cell from which
## a target cell is in reach, walk it, then act on the target if it still
## matches. With a [member job] set, an idle steward asks it for errands. It
## carries up to [constant MAX_BLOCKS] blocks, or one load of water, and shows
## the most common type it carries.
class_name Steward
extends Node3D

## Emitted after the steward has changed blocks in the grid.
signal blocks_changed

## Walking speed on level ground, in cells per second. A step up takes
## [constant CLIMB_TIME] times as long as a level step.
const SPEED := 2.0
## Time of a step up relative to a level step, the same as in path costs.
const CLIMB_TIME := float(BlockGrid.CLIMB_COST) / BlockGrid.STEP_COST
## Size of a carried block relative to a map block.
const CARRIED_SCALE := 0.6
## Water units carried in one load: one water bundle.
const WATER_LOAD := WaterBundleBlock.WATER_UNITS
## Most blocks carried at once.
const MAX_BLOCKS := 5
## Seconds an idle steward waits to ask for work again after an ask that led to
## nothing.
const RETRY_SECONDS := 1.0
## Seconds a steward leaves targets alone that it found no path to.
const UNREACHABLE_SECONDS := 30.0
## Seconds a steward thinks before it undoes a change.
const RECONSIDER_SECONDS := 2.0
## Empty cells the steward needs, counted up from the cell it stands in.
const CLEARANCE := ceili(StewardModel.HEIGHT / BlockType.BLOCK_HEIGHT)

## The cell the steward stands in, or last left while walking.
var cell: Vector3i
## Types of the blocks carried, in the order taken; only BlockType.BLUE while it
## carries water. Empty when hands are free.
var carried_types: Array[int] = []
## Whether it is bringing out its load rather than still filling it; kept for
## [member job].
var is_delivering := false
## Water units carried.
var _carried_water := 0.0
## Gives errands when idle: any object with next(steward: Steward) -> void.
var job: Object

var _grid: BlockGrid
var _water: Water
## Cells still to walk to, next one first. Empty when idle.
var _path: Array[Vector3i] = []
## Cells the current errand searches a path to.
var _targets: Array = []
## Cells it found no path to, with the time on [member _clock] to try again.
var _retry_times := {}
## Seconds since the steward was created.
var _clock := 0.0
## Time on [member _clock] when it last had a player order to work on.
var _idle_since := 0.0
## Undoes the last change; valid while the steward thinks about it.
var _undo: Callable
## Seconds left to think before [member _undo].
var _until_undo := 0.0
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
	position = _floor_of(start)
	add_child(StewardModel.new())


## Floor centre of a cell: the centre of its bottom face.
##
## [param grid_cell]: The cell.
##
## Returns: The floor centre in Godot coordinates.
static func _floor_of(grid_cell: Vector3i) -> Vector3:
	return CellSpace.to_world(grid_cell) - Vector3(0.0, BlockType.BLOCK_HEIGHT / 2.0, 0.0)


## Starts an errand: find a path to where a target is in reach, walk it, then
## call the action on that target if it still matches. If there
## is no path to any of them, [method can_try] is false for them for a while.
## Call only while idle.
##
## [param targets]: Cells to reach; the nearest by walking distance is chosen.
## [param is_target]: Callable(Vector3i) -> bool, checked again on arrival.
## [param action]: Callable(Vector3i), such as [method pick_up] or [method pour].
##
## Returns: False when there are no targets.
func run_errand(targets: Array, is_target: Callable, action: Callable) -> bool:
	if targets.is_empty():
		return false
	_targets = targets
	_is_target = is_target
	_action = action
	_thinking = WorkerThreadPool.add_task(_think.bind(cell, targets), false, "steward thinking")
	return true


## Whether a cell is worth an errand: it was not marked with [method avoid], for
## example after a failed path search, in the last
## [constant UNREACHABLE_SECONDS].
##
## [param target]: The cell.
##
## Returns: True if it is.
func can_try(target: Vector3i) -> bool:
	return _retry_times.get(target, 0.0) <= _clock


## Leaves a cell alone for [constant UNREACHABLE_SECONDS].
##
## [param target]: The cell.
func avoid(target: Vector3i) -> void:
	_retry_times[target] = _clock + UNREACHABLE_SECONDS


## Stands thinking for [constant RECONSIDER_SECONDS], then undoes a change.
##
## [param undo]: Callable() that undoes it.
func reconsider(undo: Callable) -> void:
	_undo = undo
	_until_undo = RECONSIDER_SECONDS


## How long the steward has had no player order to work on. Automatic work, such
## as watering, does not end its idle time.
##
## Returns: The time in seconds.
func idle_seconds() -> float:
	return _clock - _idle_since


## Starts the idle time from 0; called by the job while there are player orders.
func restart_idle() -> void:
	_idle_since = _clock


## Whether the steward is on an errand.
##
## Returns: True while thinking or walking an errand.
func _is_busy() -> bool:
	return _action.is_valid()


## Whether it can take another block: not carrying water or a full load.
##
## Returns: True if it can.
func has_room() -> bool:
	return carried_types.size() < MAX_BLOCKS and not carried_types.has(BlockType.BLUE)


## Takes a solid block into its hands, which must have room.
##
## [param target]: The cell holding the block.
func pick_up(target: Vector3i) -> void:
	carried_types.append(_grid.get_block(target))
	_show_carried()
	_grid.set_block(target, BlockType.EMPTY)
	blocks_changed.emit()


## Puts a carried block into a cell as a placed block, which is not loose;
## the water there and above it moves up by one cell.
##
## [param target]: The cell to place into.
## [param type]: The block type, one it carries.
func place(target: Vector3i, type: int) -> void:
	BlockType.place(_grid, _water, target, type)
	carried_types.erase(type)
	_show_carried()
	blocks_changed.emit()


## Sets a carried block down in a cell as a loose block, free to take
## again; the water there and above it moves up by one cell.
##
## [param target]: The cell to set it down in.
## [param type]: The block type, one it carries.
func put_down(target: Vector3i, type: int) -> void:
	place(target, type)
	_grid.set_loose(target, true)


## Takes up to [constant WATER_LOAD] units of water from a cell, with empty
## hands.
##
## [param target]: The cell to take water from.
func take_water(target: Vector3i) -> void:
	_carried_water = _water.take(target, WATER_LOAD)
	carried_types.append(BlockType.BLUE)
	_show_carried()


## Binds the carried water into a water bundle and puts it in a cell; the
## water there and above it moves up by one cell.
##
## [param target]: The cell to put the bundle in.
func pour(target: Vector3i) -> void:
	BlockType.place(_grid, _water, target, BlockType.WATER_BUNDLE)
	_carried_water = 0.0
	carried_types.erase(BlockType.BLUE)
	_show_carried()
	blocks_changed.emit()


## Thinks about undoing a change, collects a finished path search and walks the errand, or while idle asks
## [member job] for work.
##
## [param delta]: Seconds since the last frame.
func _process(delta: float) -> void:
	_clock += delta
	if _undo.is_valid():
		_until_undo -= delta
		if _until_undo <= 0.0:
			var undo := _undo
			_undo = Callable()
			undo.call()
		return
	if _thinking >= 0:
		if not WorkerThreadPool.is_task_completed(_thinking):
			return
		_finish_thinking()
	if _is_busy():
		_walk(SPEED * delta)
	elif job != null:
		_until_retry -= delta
		if _until_retry <= 0.0:
			_until_retry = RETRY_SECONDS
			job.next(self)


## Moves along the path and acts on arrival. Drops the errand if the next cell
## can no longer be stood in.
##
## [param travel]: Level cells it has time to move.
func _walk(travel: float) -> void:
	while travel > 0.0 and not _path.is_empty():
		if not _grid.can_stand(_path[0]):
			_end_errand()
			return
		var goal := _floor_of(_path[0])
		_face(goal)
		var gap := position.distance_to(goal)
		var distance_per_travel := 1.0
		if _path[0].z > cell.z:
			distance_per_travel = _floor_of(cell).distance_to(goal) / CLIMB_TIME
		if gap > travel * distance_per_travel:
			position = position.move_toward(goal, travel * distance_per_travel)
			return
		position = goal
		cell = _path.pop_front()
		travel -= gap / distance_per_travel
	if _path.is_empty():
		# End the errand before acting, so the action may start the next one.
		var action := _action
		var target := _target
		var matches: bool = _is_target.call(target)
		_end_errand()
		if matches:
			_face(CellSpace.to_world(target))
			action.call(target)
			_until_retry = 0.0


## Finds the path for the current errand into [member _found]. Runs on a worker thread.
##
## [param from]: Start cell.
## [param targets]: Target cells.
func _think(from: Vector3i, targets: Array) -> void:
	_found = _grid.find_path(from, targets)


## Takes the search result; if no path was found, drops the errand, notes its
## targets as out of reach for now and asks for other work at once.
func _finish_thinking() -> void:
	WorkerThreadPool.wait_for_task_completion(_thinking)
	_thinking = -1
	if _found.is_empty():
		# A steward that cannot stand where it is finds no path to anything.
		if _grid.can_stand(cell):
			for target: Vector3i in _targets:
				avoid(target)
			_until_retry = 0.0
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


## Shows a small block of the most common carried type in the hands, the one
## taken first in a tie; none with empty hands.
func _show_carried() -> void:
	if _carried != null:
		_carried.queue_free()
		_carried = null
	if carried_types.is_empty():
		return
	var shown_type := carried_types[0]
	for type in carried_types:
		if carried_types.count(type) > carried_types.count(shown_type):
			shown_type = type
	_carried = MeshInstance3D.new()
	_carried.mesh = load(BlockType.mesh_path(shown_type))
	_carried.scale = Vector3.ONE * CARRIED_SCALE
	var half_depth := CARRIED_SCALE / 2.0
	_carried.position = Vector3(0.0, StewardModel.BODY_MIDDLE, StewardModel.BODY_FRONT + half_depth + 0.05)
	add_child(_carried)
