## Soil: dirt settling on bedrock like a sticky substance.
##
## Dirt is laid one layer per pass over all columns at once. A column gets a
## layer only if its new top would be at most `max_step` above its lowest
## neighbour, so dirt covers flat and gently sloping ground and leaves steep
## slopes and the edges of cliffs as bare rock.
class_name Soil
extends RefCounted


## Dirt depth on each column after `passes` passes over the rock.
##
## Args:
##   rock: Rock surface heights.
##   passes: Number of layers laid at most.
##   max_step: Largest height a column may stand above its lowest neighbour
##     after a layer is added.
##
## Returns:
##   A HeightMap of dirt depths.
static func settle(rock: HeightMap, passes: int, max_step: int) -> HeightMap:
	var dirt := HeightMap.new(rock.size)
	for pass_index in passes:
		var surface := rock.plus(dirt)
		for y in rock.size.y:
			for x in rock.size.x:
				var column := Vector2i(x, y)
				var lowest := surface.get_height(column)
				for neighbour in surface.neighbours(column):
					lowest = mini(lowest, surface.get_height(neighbour))
				if surface.get_height(column) + 1 - lowest <= max_step:
					dirt.set_height(column, dirt.get_height(column) + 1)
	return dirt
