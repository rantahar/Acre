## Cell picker: finds the block or order under a point on the screen.
##
## Follows the camera ray through the grid cell by cell (a voxel walk in grid
## coordinates, where every cell is a unit cube) to the first cell that counts as
## a hit, and
## reports the face it entered through.
class_name CellPicker
extends RefCounted

## No cell.
const NO_CELL := Vector3i(-1, -1, -1)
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
	var origin := CellSpace.to_grid(camera.project_ray_origin(screen_point)) + Vector3(0.5, 0.5, 0.5)
	var direction := CellSpace.to_grid(camera.project_ray_normal(screen_point)).normalized()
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


## Finds the cell an order goes to under the pointer: the block or order
## pointed at when removing, the empty cell on its face when building.
##
## [param grid]: The block grid.
## [param camera]: The camera.
## [param screen_point]: The pointer, in viewport pixels.
## [param is_removing]: Whether the order removes a block.
##
## Returns: The cell, or [constant NO_CELL].
static func pick_order_cell(grid: BlockGrid, camera: Camera3D, screen_point: Vector2, is_removing: bool) -> Vector3i:
	var hit := pick(grid, camera, screen_point, func(cell: Vector3i) -> bool: return grid.get_order(cell) != BlockGrid.ORDER_NONE)
	if hit.is_empty():
		return NO_CELL
	if is_removing:
		return hit["cell"]
	var face_cell: Vector3i = hit["cell"] + hit["normal"]
	return face_cell if grid.contains(face_cell) and grid.get_block(face_cell) == BlockType.EMPTY else NO_CELL
