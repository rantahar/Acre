## River: routes water downhill over a height map to the map edge.
class_name River
extends RefCounted


## Route water takes from `start` until it reaches the map edge.
##
## Water always moves on from the lowest column it has reached so far, picking
## at random among equally low ones. It runs downhill where it can; in a pit
## it fills up and spills over the lowest point of the rim, and on flat ground
## it wanders at random. This always reaches an edge.
##
## Args:
##   heights: Surface heights.
##   start: Column where the water starts.
##   rng: Random source for ties.
##
## Returns:
##   The columns of the route, in order, from `start` to an edge column.
static func find_route(heights: HeightMap, start: Vector2i, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var came_from := {start: start}
	var waiting := {}  # height -> Array of reached columns not yet moved on from
	waiting[heights.get_height(start)] = [start]
	var column := start
	while not heights.is_edge(column):
		var lowest: int = waiting.keys().min()
		var columns: Array = waiting[lowest]
		var i := rng.randi_range(0, columns.size() - 1)
		column = columns[i]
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
