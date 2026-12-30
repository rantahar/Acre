## Map renderer: draws what is on the grid: blocks, water and orders.
##
## Things that are nodes, such as stewards, draw themselves.
class_name MapRenderer
extends Node3D

@onready var _blocks: BlockRenderer = $Blocks
@onready var _water: WaterRenderer = $Water
@onready var _orders: OrderRenderer = $Orders
@onready var _preview: OrderRenderer = $Preview


## Draws a world now and again whenever it changes.
##
## [param world]: The world, with its map made.
func follow(world: World) -> void:
	world.blocks_changed.connect(_blocks.show_grid.bind(world.grid))
	world.blocks_changed.connect(_orders.show_orders.bind(world.grid))
	world.orders_changed.connect(_orders.show_orders.bind(world.grid))
	world.water_changed.connect(_water.show_water.bind(world.grid.get_water(), world.grid))
	_blocks.show_grid(world.grid)


## Draws orders that are not given yet, in place of the last preview.
##
## [param cells]: The cells; empty to draw none.
## [param order]: The order; [constant BlockGrid.ORDER_NONE] for deleting orders.
## [param type]: Block type of a build order.
func show_preview(cells: Array[Vector3i], order: int, type: int) -> void:
	_preview.show_preview(cells, order, type)
