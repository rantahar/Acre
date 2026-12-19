## Height map: one integer per map column, such as a surface height or a layer depth.
##
## Columns are Vector2i(x, y), matching the x and y of BlockGrid. Methods
## expect columns inside the map unless they say otherwise.
class_name HeightMap
extends RefCounted

## Offsets to the four side neighbours of a column.
const _DIRECTIONS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## Number of columns along x and y.
var size: Vector2i

## Value of each column, at index y * size.x + x.
var _heights := PackedInt32Array()


## Creates a map with all columns 0.
##
## [param map_size]: Number of columns along x and y.
func _init(map_size: Vector2i) -> void:
	size = map_size
	_heights.resize(size.x * size.y)
	_heights.fill(0)


## Whether a column lies inside the map. Any column may be given.
##
## [param column]: The column.
##
## Returns: True if the column is inside the map.
func contains(column: Vector2i) -> bool:
	return column.x >= 0 and column.x < size.x and column.y >= 0 and column.y < size.y


## Whether a column lies on the edge of the map.
##
## [param column]: The column.
##
## Returns: True if the column is on the map edge.
func is_edge(column: Vector2i) -> bool:
	return column.x == 0 or column.y == 0 or column.x == size.x - 1 or column.y == size.y - 1


## Value of a column.
##
## [param column]: The column.
##
## Returns: Its value.
func get_height(column: Vector2i) -> int:
	return _heights[column.y * size.x + column.x]


## Sets the value of a column.
##
## [param column]: The column.
## [param height]: New value.
func set_height(column: Vector2i, height: int) -> void:
	_heights[column.y * size.x + column.x] = height


## Side neighbours of a column inside the map.
##
## [param column]: The column.
##
## Returns: Up to four neighbours.
func neighbours(column: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for direction in _DIRECTIONS:
		if contains(column + direction):
			result.append(column + direction)
	return result


## Sum of this map and another, column by column.
##
## [param other]: Map of the same [member size].
##
## Returns: The sum as a new map.
func plus(other: HeightMap) -> HeightMap:
	var result := HeightMap.new(size)
	for i in _heights.size():
		result._heights[i] = _heights[i] + other._heights[i]
	return result


## Highest column at least [param inset] columns from every edge, first in row
## order on ties.
##
## [param inset]: Distance from the edges.
##
## Returns: The column, or Vector2i(inset, inset) if none is that far in.
func highest(inset: int) -> Vector2i:
	var best := Vector2i(inset, inset)
	for y in range(inset, size.y - inset):
		for x in range(inset, size.x - inset):
			if get_height(Vector2i(x, y)) > get_height(best):
				best = Vector2i(x, y)
	return best
