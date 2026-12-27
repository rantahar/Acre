## Cell picker: finds the block or order under a point on the screen.
##
## Follows the camera ray through the grid cell by cell (a voxel walk in grid
## coordinates, where every cell is a unit cube) to the first cell that counts as
## a hit, and
## reports the face it entered through.
class_name CellPicker
extends RefCounted

## Most cells the ray walks through before giving up.
const MAX_STEPS := 1000


## Finds the first hit cell along the camera ray through a screen point.
##
## [param grid]: The block grid.
## [param camera]: The camera.
## [param screen_point]: The point, in viewport pixels.
## [param is_hit]: Callable(Vector3i) -> bool, whether an empty cell inside the
## grid counts as a hit too; by default only blocks do.
##
## Returns: {"cell": the hit cell, "normal": the offset from it to the cell
## the ray came from}, or an empty Dictionary if nothing is hit.
static func pick(grid: BlockGrid, camera: Camera3D, screen_point: Vector2, is_hit := Callable()) -> Dictionary:
	var origin := _to_grid(camera.project_ray_origin(screen_point)) + Vector3(0.5, 0.5, 0.5)
	var direction := _to_grid(camera.project_ray_normal(screen_point)).normalized()
	var cell := Vector3i(floori(origin.x), floori(origin.y), floori(origin.z))
	var step := Vector3i(int(signf(direction.x)), int(signf(direction.y)), int(signf(direction.z)))
	var next_crossing := Vector3.ZERO
	var crossing_gap := Vector3.ZERO
	for axis in 3:
		if direction[axis] == 0.0:
			next_crossing[axis] = INF
			crossing_gap[axis] = INF
		else:
			var boundary := cell[axis] + (1.0 if step[axis] > 0 else 0.0)
			next_crossing[axis] = (boundary - origin[axis]) / direction[axis]
			crossing_gap[axis] = absf(1.0 / direction[axis])
	var normal := Vector3i.ZERO
	for step_index in MAX_STEPS:
		if grid.contains(cell) and (grid.get_block(cell) != BlockType.EMPTY or (is_hit.is_valid() and is_hit.call(cell))):
			return {"cell": cell, "normal": normal}
		var axis := 0
		if next_crossing.y < next_crossing[axis]:
			axis = 1
		if next_crossing.z < next_crossing[axis]:
			axis = 2
		cell[axis] += step[axis]
		normal = Vector3i.ZERO
		normal[axis] = -step[axis]
		next_crossing[axis] += crossing_gap[axis]
	return {}


## Converts a Godot position or direction to grid coordinates, the inverse
## of [method BlockRenderer.grid_to_world].
##
## [param world_vector]: The position or direction in Godot coordinates.
##
## Returns: (x, z, y / [constant BlockType.BLOCK_HEIGHT]).
static func _to_grid(world_vector: Vector3) -> Vector3:
	return Vector3(world_vector.x, world_vector.z, world_vector.y / BlockType.BLOCK_HEIGHT)
