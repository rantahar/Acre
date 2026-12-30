## Stewards: all stewards on the map, one child node each.
class_name Stewards
extends Node3D

## Emitted after a steward has changed blocks in the grid.
signal blocks_changed


## Adds a steward on top of a column. It works through the orders on the grid,
## and adds orders of its own: the patch of soil at that column and a house.
## Sets the grid's clearance.
##
## [param grid]: The block grid.
## [param column]: The column (x, y).
## [param supply_centre]: Centre cell of the supply area's top layer.
func add_steward(grid: BlockGrid, column: Vector2i, supply_centre: Vector3i) -> void:
	grid.clearance = Steward.CLEARANCE
	var job := OrderJob.new(grid, supply_centre)
	job.planners.append(PatchOrders.new(grid, column))
	job.planners.append(HouseOrders.new(grid, supply_centre))
	var steward := Steward.new(grid, grid.get_water(), OrderJob.ground_cell(grid, column))
	steward.job = job
	steward.blocks_changed.connect(blocks_changed.emit)
	add_child(steward)
