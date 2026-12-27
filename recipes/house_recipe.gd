## House recipe: four white walls with a doorway in front, and maybe windows.
##
## The house is square. There is no roof: it would be out of a steward's reach.
class_name HouseRecipe
extends Recipe

## Width and height of the doorway and the windows.
const OPENING_SIZE := 2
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
	for z in wall_height:
		for y in wall_length:
			for x in wall_length:
				var is_wall := x == 0 or y == 0 or x == last or y == last
				var along := x if y == 0 or y == last else y
				var bottom := 0 if y == 0 else WINDOW_HEIGHT
				var is_open := (y == 0 or has_windows) and _is_in_opening(along, z, wall_length, bottom)
				if is_wall and not is_open:
					blocks[Vector3i(x, y, z) - middle] = BlockType.WHITE


## The basic house: walls 4 long and 3 high, with a doorway.
##
## Returns: The recipe.
static func basic() -> HouseRecipe:
	return HouseRecipe.new("Basic house", 4, 3, false)


## The good house: walls 5 long and 4 high, with a doorway and a window on each
## other side.
##
## Returns: The recipe.
static func good() -> HouseRecipe:
	return HouseRecipe.new("Good house", 5, 4, true)


## Whether a place on a wall is in its opening, which is in the middle of the
## wall, or half a block off it when the wall's length is odd.
##
## [param along]: Position along the wall.
## [param z]: Height on the wall.
## [param wall_length]: Length of the wall.
## [param bottom]: Height of the bottom of the opening.
##
## Returns: True if it is in the opening.
func _is_in_opening(along: int, z: int, wall_length: int, bottom: int) -> bool:
	var first := (wall_length - OPENING_SIZE) / 2
	return along >= first and along < first + OPENING_SIZE and z >= bottom and z < bottom + OPENING_SIZE
