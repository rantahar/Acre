## Steward: a figure that walks the map and carries blocks and water.
##
## A steward has no collisions; it stands in one grid cell and glides from
## cell to cell at SPEED cells per second, facing where it goes. Its node
## position is the floor centre of the cell it is in or passing through.
##
## Work is given as errands: walk to where one of some target cells is in
## reach (see BlockGrid.find_path), then act on the target. The steward
## thinks (searches the path) on a worker thread, so the game goes on
## meanwhile; it starts walking once the path is found. When the next cell of
## the path can no longer be stood in, or the target no longer matches on
## arrival, the errand is dropped. With a job
## set, an idle steward asks it for the next errand every RETRY_SECONDS.
## Actions take no time yet.
class_name Steward
extends Node3D

## Emitted after the steward has changed blocks in the grid.
signal blocks_changed

## Walking speed in cells per second.
const SPEED := 2.0
## Size of a carried block relative to a map block.
const CARRIED_SCALE := 0.6
## Water units carried in one load.
const WATER_LOAD := 10.0
## Seconds between asks for work while idle.
const RETRY_SECONDS := 1.0
## Empty cells the steward needs above its floor.
const CLEARANCE := ceili(StewardModel.HEIGHT / BlockType.BLOCK_HEIGHT)

## The cell the steward stands in, or last left while walking.
var cell: Vector3i
## Block type carried (BlockType.BLUE for water), EMPTY when hands are free.
var carrying := BlockType.EMPTY
## Water units carried while `carrying` is BlockType.BLUE.
var carried_water := 0.0
## Gives errands when idle: any object with next(steward: Steward) -> void.
var job: Object

var _grid: BlockGrid
var _water: Water
var _path: Array[Vector3i] = []
var _target: Vector3i
var _is_target: Callable
var _action: Callable
var _carried: MeshInstance3D
var _until_retry := 0.0
var _thinking := -1  # WorkerThreadPool task id while searching, else -1
var _found := {}  # the search result, written by the thinking task


## A steward standing in `start`. The grid's clearance must be CLEARANCE.
func _init(grid: BlockGrid, water: Water, start: Vector3i) -> void:
	_grid = grid
	_water = water
	cell = start
	position = floor_of(start)
	add_child(StewardModel.new())


## Godot position of the floor centre of a grid cell.
static func floor_of(grid_cell: Vector3i) -> Vector3:
	return BlockRenderer.to_world(grid_cell) - Vector3(0.0, BlockType.BLOCK_HEIGHT / 2.0, 0.0)


## Starts an errand: think of a path to where one of `targets` is in reach,
## walk it, then call `action` with that target if it still matches.
##
## Args:
##   targets: Cells to reach (Array of Vector3i); the nearest is chosen.
##   is_target: Callable(Vector3i) -> bool, checked again on arrival.
##   action: Callable(Vector3i), one of the actions below or a wrapper.
##
## Returns:
##   False, leaving the steward idle, when there are no targets. When no
##   path is found, the steward becomes idle after thinking.
func run_errand(targets: Array, is_target: Callable, action: Callable) -> bool:
	if targets.is_empty():
		return false
	_is_target = is_target
	_action = action
	_thinking = WorkerThreadPool.add_task(_think.bind(cell, targets), false, "steward thinking")
	return true


## Whether the steward is on an errand, thinking or walking.
func is_busy() -> bool:
	return _action.is_valid()


## Takes the solid block in `target` into its hands.
func pick_up(target: Vector3i) -> void:
	_hold(_grid.get_block(target))
	_grid.set_block(target, BlockType.EMPTY)
	blocks_changed.emit()


## Puts the carried block into `target`; water there is lost.
func place(target: Vector3i) -> void:
	_water.take(target, _water.amount(target))
	_grid.set_block(target, carrying)
	_hold(BlockType.EMPTY)
	blocks_changed.emit()


## Takes up to WATER_LOAD units of water from `target`.
func take_water(target: Vector3i) -> void:
	carried_water = _water.take(target, WATER_LOAD)
	_hold(BlockType.BLUE)


## Pours the carried water into `target`.
func pour(target: Vector3i) -> void:
	_water.add(target, carried_water)
	carried_water = 0.0
	_hold(BlockType.EMPTY)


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


## Moves `travel` cells along the path; acts on arrival.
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
		var action := _action
		var target := _target
		var matches: bool = _is_target.call(target)
		_end_errand()
		if matches:
			_face(BlockRenderer.to_world(target))
			action.call(target)


## Runs on a worker thread: finds the path for the current errand.
func _think(from: Vector3i, targets: Array) -> void:
	_found = _grid.find_path(from, targets)


## Takes the thinking task's result; drops the errand if no path was found.
func _finish_thinking() -> void:
	WorkerThreadPool.wait_for_task_completion(_thinking)
	_thinking = -1
	if _found.is_empty():
		_end_errand()
		return
	_path.assign(_found["path"])
	_path.pop_front()
	_target = _found["target"]
	_found = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _thinking >= 0:
		WorkerThreadPool.wait_for_task_completion(_thinking)


func _end_errand() -> void:
	_path.clear()
	_action = Callable()
	_is_target = Callable()


## Turns to face a point, around the vertical axis only.
func _face(point: Vector3) -> void:
	var direction := point - position
	if Vector2(direction.x, direction.z).length() > 0.01:
		rotation.y = atan2(direction.x, direction.z)


## Shows a small block of `type` in front of the body, or none for EMPTY.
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
