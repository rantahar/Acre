## Order drag: the line or rectangle of cells between the cell where the mouse
## was pressed and the cell it points at now.
##
## The rectangle is always flat along the axes: the cell pointed at is
## projected onto the closest of the three axis-aligned planes through the
## start cell.
class_name OrderDrag
extends RefCounted

## The cell the drag started in.
var start_cell: Vector3i
## The opposite corner, on one axis-aligned plane with [member start_cell].
var end_cell: Vector3i


## Starts a drag of one cell.
##
## [param cell]: The cell.
func _init(cell: Vector3i) -> void:
	start_cell = cell
	end_cell = cell


## Stretches the drag to a cell, projected onto the closest plane.
##
## [param pointed_cell]: The cell the mouse points at.
##
## Returns: True if [member end_cell] changed.
func stretch_to(pointed_cell: Vector3i) -> bool:
	var offset := pointed_cell - start_cell
	# The horizontal plane first, so it wins a tie.
	var closest_axis := Vector3i.AXIS_Z
	for axis: int in [Vector3i.AXIS_X, Vector3i.AXIS_Y]:
		if absi(offset[axis]) < absi(offset[closest_axis]):
			closest_axis = axis
	offset[closest_axis] = 0
	var old_end := end_cell
	end_cell = start_cell + offset
	return end_cell != old_end


## Lists the cells of the line or rectangle.
##
## Returns: The cells, both corners included.
func cells() -> Array[Vector3i]:
	var low := start_cell.min(end_cell)
	var high := start_cell.max(end_cell)
	var covered_cells: Array[Vector3i] = []
	for z in range(low.z, high.z + 1):
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				covered_cells.append(Vector3i(x, y, z))
	return covered_cells
