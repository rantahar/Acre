## Height map: one integer per map column, such as a surface height or a layer depth.
##
## Columns are addressed by Vector2i(x, y), matching the x and y of BlockGrid.
class_name HeightMap
extends RefCounted

const _DIRECTIONS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## Number of columns along x and y.
var size: Vector2i

var _heights := PackedInt32Array()


func _init(map_size: Vector2i) -> void:
	size = map_size
	_heights.resize(size.x * size.y)
	_heights.fill(0)


## Whether a column lies inside the map.
func contains(column: Vector2i) -> bool:
	return column.x >= 0 and column.x < size.x and column.y >= 0 and column.y < size.y


## Whether a column lies on the outer edge of the map.
func is_edge(column: Vector2i) -> bool:
	return column.x == 0 or column.y == 0 or column.x == size.x - 1 or column.y == size.y - 1


## Value of a column.
func get_height(column: Vector2i) -> int:
	return _heights[column.y * size.x + column.x]


## Sets the value of a column.
func set_height(column: Vector2i, height: int) -> void:
	_heights[column.y * size.x + column.x] = height


## The four side neighbours of a column that lie inside the map.
func neighbours(column: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for direction in _DIRECTIONS:
		if contains(column + direction):
			result.append(column + direction)
	return result


## Sum of this map and `other`, column by column.
func plus(other: HeightMap) -> HeightMap:
	var result := HeightMap.new(size)
	for i in _heights.size():
		result._heights[i] = _heights[i] + other._heights[i]
	return result


## Highest column at least `inset` columns away from every edge.
func highest(inset: int) -> Vector2i:
	var best := Vector2i(inset, inset)
	for y in range(inset, size.y - inset):
		for x in range(inset, size.x - inset):
			if get_height(Vector2i(x, y)) > get_height(best):
				best = Vector2i(x, y)
	return best
