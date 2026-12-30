## Way back: keeps a steward from cutting itself off from the supply area.
##
## A steward changes a block through [method try_change]. If that takes away its
## last path to the supply area, it thinks for a moment
## ([method Steward.reconsider]), puts the block back as it was and cancels the
## order for it. A steward that had no path before the change is left alone.
class_name WayBack
extends RefCounted

var _grid: BlockGrid
## Cells above the supply platform, any of which counts as the supply area.
var _supply_cells: Array[Vector3i] = []


## Creates the check.
##
## [param grid]: The block grid.
## [param supply_centre]: Centre cell of the supply area's top layer.
func _init(grid: BlockGrid, supply_centre: Vector3i) -> void:
	_grid = grid
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			_supply_cells.append(supply_centre + Vector3i(dx, dy, 1))


## Whether a steward can walk to the supply area.
##
## [param steward]: The steward.
##
## Returns: True if there is a path.
func _has_way(steward: Steward) -> bool:
	return not _grid.find_path(steward.cell, _supply_cells).is_empty()


## Lets a steward take or put a block, and undo it if that cuts it off.
##
## [param target]: The cell to change.
## [param steward]: The steward.
## [param change]: Callable(Vector3i) that takes the block from the cell or puts
## a carried one there, such as [method Steward.pick_up].
func try_change(target: Vector3i, steward: Steward, change: Callable) -> void:
	var had_way := _has_way(steward)
	var old_type := _grid.get_block(target)
	var was_loose := _grid.is_loose(target)
	var old_states: Array[int] = []
	for state_index in BlockGrid.CELL_STATES:
		old_states.append(_grid.get_state(target, state_index))
	change.call(target)
	if had_way and not _has_way(steward):
		steward.reconsider(_undo.bind(target, steward, old_type, was_loose, old_states))


## Puts a changed cell back as it was, cancels its order and has the steward
## leave the cell alone for a while.
##
## [param target]: The changed cell.
## [param steward]: The steward that changed it.
## [param old_type]: Block type before the change; EMPTY if a block was put there.
## [param was_loose]: Whether the old block was loose.
## [param old_states]: The old block's states.
func _undo(target: Vector3i, steward: Steward, old_type: int, was_loose: bool, old_states: Array[int]) -> void:
	_grid.set_order(target, BlockGrid.ORDER_NONE, 0, 0)
	steward.avoid(target)
	if old_type == BlockType.EMPTY:
		if _grid.get_block(target) != BlockType.EMPTY:
			steward.pick_up(target)
	elif _grid.get_block(target) == BlockType.EMPTY:
		steward.place(target, old_type)
		_grid.set_loose(target, was_loose)
		for state_index in old_states.size():
			_grid.set_state(target, state_index, old_states[state_index])
