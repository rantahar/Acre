## Order drag: the line, rectangle, box or stairway of cells between the cell where
## the mouse was pressed and the cell it points at now.
##
## The rectangle is always flat along the axes: the cell pointed at is
## projected onto the closest of the three axis-aligned planes through the
## start cell. A box is a level rectangle with a [member height].
class_name OrderDrag
extends RefCounted

## The cell the drag started in.
var start_cell: Vector3i
## The opposite corner, on one axis-aligned plane with [member start_cell].
var end_cell: Vector3i
## Levels a box goes above the rectangle, or below it if negative; 0 for a flat
## rectangle.
var height := 0


## Starts a drag of one cell.
##
## [param cell]: The cell.
func _init(cell: Vector3i) -> void:
	start_cell = cell
	end_cell = cell


## Stretches the drag to a cell, projected onto the closest plane.
##
## [param pointed_cell]: The cell the mouse points at.
## [param is_level]: Whether to use the horizontal plane even if another is
## closer.
##
## Returns: True if [member end_cell] changed.
func stretch_to(pointed_cell: Vector3i, is_level := false) -> bool:
	var offset := pointed_cell - start_cell
	# The horizontal plane first, so it wins a tie.
	var closest_axis := Vector3i.AXIS_Z
	for axis: int in [Vector3i.AXIS_X, Vector3i.AXIS_Y]:
		if not is_level and absi(offset[axis]) < absi(offset[closest_axis]):
			closest_axis = axis
	offset[closest_axis] = 0
	var old_end := end_cell
	end_cell = start_cell + offset
	return end_cell != old_end


## Lists the cells of the line, rectangle or box.
##
## Returns: The cells, both corners included.
func cells() -> Array[Vector3i]:
	var top_corner := end_cell + Vector3i(0, 0, height)
	var low := start_cell.min(top_corner)
	var high := start_cell.max(top_corner)
	var covered_cells: Array[Vector3i] = []
	for z in range(low.z, high.z + 1):
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				covered_cells.append(Vector3i(x, y, z))
	return covered_cells


## Lists the cells of a straight line from the start cell, along the axis the end
## cell is farthest away on.
##
## Returns: The cells.
func line_cells() -> Array[Vector3i]:
	var offset := end_cell - start_cell
	var axis := offset.abs().max_axis_index()
	var step := Vector3i.ZERO
	step[axis] = signi(offset[axis])
	var covered_cells: Array[Vector3i] = []
	for step_index in absi(offset[axis]) + 1:
		covered_cells.append(start_cell + step * step_index)
	return covered_cells


## Lists the cells of an empty box: the walls around the rectangle and a roof,
## which is the box's top layer, but no floor. Without a height it is only the
## outline of the rectangle.
##
## Returns: The cells.
func hollow_cells() -> Array[Vector3i]:
	var low := start_cell.min(end_cell)
	var high := start_cell.max(end_cell)
	var top := maxi(start_cell.z, start_cell.z + height)
	return cells().filter(func(cell: Vector3i) -> bool:
		var is_wall := cell.x == low.x or cell.x == high.x or cell.y == low.y or cell.y == high.y
		return is_wall or (height != 0 and cell.z == top))


## Lists the cells of a stairway from the start cell toward the end cell, along
## the side axis it is farther away on. Each block of distance rises one level,
## and the space under the steps is filled down to the start cell's level.
##
## Returns: The cells.
func stair_cells() -> Array[Vector3i]:
	var offset := end_cell - start_cell
	var axis := Vector3i.AXIS_X if absi(offset.x) >= absi(offset.y) else Vector3i.AXIS_Y
	var step := Vector3i.ZERO
	step[axis] = signi(offset[axis])
	var covered_cells: Array[Vector3i] = []
	for step_index in absi(offset[axis]) + 1:
		for z in step_index + 1:
			covered_cells.append(start_cell + step * step_index + Vector3i(0, 0, z))
	return covered_cells
