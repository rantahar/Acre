## River: routes water downhill over a height map to the map edge.
##
## A priority flood from the start column: it always moves on from the lowest
## reached column, so a pit fills before the water spills over its rim. The
## route is the chain of links back from the first edge column reached.
class_name River
extends RefCounted


## Route water takes from a column to the map edge.
##
## [param heights]: Surface heights.
## [param start]: Start column.
## [param rng]: Breaks ties between equally low columns.
##
## Returns: Columns from [param start] to an edge column.
static func find_route(heights: HeightMap, start: Vector2i, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var came_from := {start: start}  # reached column -> column it was reached from
	var waiting := {}  # height -> Array of reached columns not yet moved on from
	waiting[heights.get_height(start)] = [start]
	var column := start
	while not heights.is_edge(column):
		var lowest: int = waiting.keys().min()
		var columns: Array = waiting[lowest]
		var i := rng.randi_range(0, columns.size() - 1)
		column = columns[i]
		# Removes the pick by moving the last entry into its slot, which is
		# cheaper than erasing from the middle; the order does not matter.
		columns[i] = columns[-1]
		columns.pop_back()
		if columns.is_empty():
			waiting.erase(lowest)
		for neighbour in heights.neighbours(column):
			if not came_from.has(neighbour):
				came_from[neighbour] = column
				var h := heights.get_height(neighbour)
				if not waiting.has(h):
					waiting[h] = []
				waiting[h].append(neighbour)
	var route: Array[Vector2i] = [column]
	while column != start:
		column = came_from[column]
		route.push_front(column)
	return route
