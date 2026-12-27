## House recipe: four white walls with a doorway in front, a flat roof and maybe
## windows.
##
## The house is square. The roof covers the walls too. It is out of a steward's
## reach from the ground, so it needs stairs beside the house.
class_name HouseRecipe
extends Recipe

## Width and height of the doorway.
const DOORWAY_SIZE := 2
## Width and height of a window.
const WINDOW_SIZE := 1
## Height of the bottom of the windows above the floor.
const WINDOW_HEIGHT := 1


## Creates a house recipe.
##
## [param house_name]: Name shown in the menu.
## [param wall_length]: Length of each wall, corners included.
## [param wall_height]: Height of the walls.
## [param has_windows]: Whether the sides without the doorway have a window.
func _init(house_name: String, wall_length: int, wall_height: int, has_windows: bool) -> void:
	recipe_name = house_name
	var last := wall_length - 1
	var middle := Vector3i(wall_length / 2, wall_length / 2, 0)
	for y in wall_length:
		for x in wall_length:
			blocks[Vector3i(x, y, wall_height) - middle] = BlockType.WHITE
			for z in wall_height:
				var is_wall := x == 0 or y == 0 or x == last or y == last
				var along := x if y == 0 or y == last else y
				var bottom := 0 if y == 0 else WINDOW_HEIGHT
				var opening_size := DOORWAY_SIZE if y == 0 else WINDOW_SIZE
				var is_open := (y == 0 or has_windows) and _is_in_opening(along, z, wall_length, bottom, opening_size)
				if is_wall and not is_open:
					blocks[Vector3i(x, y, z) - middle] = BlockType.WHITE


## The basic house: walls 4 long and 3 high, with a doorway and a roof.
##
## Returns: The recipe.
static func basic() -> HouseRecipe:
	return HouseRecipe.new("Basic house", 4, 3, false)


## The basic house with stairs up to its roof, along the wall to the right of the
## doorway seen from inside, the lowest step in front.
##
## Returns: The recipe.
static func basic_with_stairs() -> HouseRecipe:
	var house := basic()
	house._add_stairs(4, 3)
	return house


## The good house: walls 5 long and 4 high, with a doorway, a window on each
## other side and a roof.
##
## Returns: The recipe.
static func good() -> HouseRecipe:
	return HouseRecipe.new("Good house", 5, 4, true)


## Adds solid stairs along the wall on the +x side, one step per level of wall,
## rising from the front.
##
## [param wall_length]: Length of each wall.
## [param wall_height]: Height of the walls.
func _add_stairs(wall_length: int, wall_height: int) -> void:
	var middle := Vector3i(wall_length / 2, wall_length / 2, 0)
	for step in wall_height:
		for z in step + 1:
			blocks[Vector3i(wall_length, step, z) - middle] = BlockType.WHITE


## Whether a place on a wall is in its opening, which is in the middle of the
## wall, or half a block off it when only one of their lengths is odd.
##
## [param along]: Position along the wall.
## [param z]: Height on the wall.
## [param wall_length]: Length of the wall.
## [param bottom]: Height of the bottom of the opening.
## [param size]: Width and height of the opening.
##
## Returns: True if it is in the opening.
func _is_in_opening(along: int, z: int, wall_length: int, bottom: int, size: int) -> bool:
	var first := (wall_length - size) / 2
	return along >= first and along < first + size and z >= bottom and z < bottom + size
