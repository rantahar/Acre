## Block grid: the world as a 3D array of block types.
##
## Pure data with no nodes, so rules can run and be tested without a scene.
## Coordinates are (x, y, z) with z up. Cells outside the grid read as
## BlockType.EMPTY.
class_name BlockGrid
extends RefCounted

## Number of cells along x, y and z.
var size: Vector3i

var _cells := PackedByteArray()


func _init(grid_size: Vector3i) -> void:
	size = grid_size
	_cells.resize(size.x * size.y * size.z)
	_cells.fill(BlockType.EMPTY)


## Whether a cell lies inside the grid.
func contains(cell: Vector3i) -> bool:
	return (
		cell.x >= 0 and cell.x < size.x
		and cell.y >= 0 and cell.y < size.y
		and cell.z >= 0 and cell.z < size.z
	)


## Block type at a cell; EMPTY outside the grid.
func get_block(cell: Vector3i) -> int:
	if not contains(cell):
		return BlockType.EMPTY
	return _cells[_index(cell)]


## Sets the block type at a cell inside the grid.
func set_block(cell: Vector3i, type: int) -> void:
	_cells[_index(cell)] = type


## Sets every cell in the box from `start` (inclusive) to `end` (exclusive),
## clipped to the grid.
func fill_box(start: Vector3i, end: Vector3i, type: int) -> void:
	var lo := start.clamp(Vector3i.ZERO, size)
	var hi := end.clamp(Vector3i.ZERO, size)
	for z in range(lo.z, hi.z):
		for y in range(lo.y, hi.y):
			for x in range(lo.x, hi.x):
				_cells[_index(Vector3i(x, y, z))] = type


func _index(cell: Vector3i) -> int:
	return (cell.z * size.y + cell.y) * size.x + cell.x
