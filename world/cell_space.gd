## Cell space: converts between grid cells and positions in the 3D scene.
##
## A cell (x, y, z), z up, has its centre at (x, z * [constant BlockType.BLOCK_HEIGHT], y)
## in Godot coordinates.
class_name CellSpace
extends RefCounted


## Centre of a grid cell in Godot coordinates.
##
## [param cell]: The grid cell.
##
## Returns: The centre.
static func to_world(cell: Vector3i) -> Vector3:
	return Vector3(cell.x, cell.z * BlockType.BLOCK_HEIGHT, cell.y)


## Converts a Godot position or direction to grid coordinates, the inverse
## of [method to_world].
##
## [param world_vector]: The position or direction in Godot coordinates.
##
## Returns: (x, z, y / [constant BlockType.BLOCK_HEIGHT]).
static func to_grid(world_vector: Vector3) -> Vector3:
	return Vector3(world_vector.x, world_vector.z, world_vector.y / BlockType.BLOCK_HEIGHT)
