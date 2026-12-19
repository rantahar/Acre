## Soil: dirt settling on bedrock.
##
## Each pass adds one layer of dirt to every column whose new top would be at
## most max_step above its lowest neighbour, judged against the surface at the
## start of the pass. Steep slopes stay bare rock.
class_name Soil
extends RefCounted


## Settles dirt on a rock surface.
##
## [param rock]: Rock surface heights.
## [param passes]: Number of passes, the most layers a column can get.
## [param max_step]: Largest height above the lowest neighbour after a layer.
##
## Returns: Dirt depth of each column.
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
