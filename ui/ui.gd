## UI: the player's view of a world and the tools for giving orders in it.
class_name UI
extends Node

## Emitted after an order was added or cleared.
signal orders_changed
## Emitted when the cells a click would change have changed.
##
## [param cells]: The cells; empty when there is nothing to show.
## [param order]: The order they would get; [constant BlockGrid.ORDER_NONE] when
## orders are deleted.
## [param type]: Block type of a build order.
signal preview_changed(cells: Array[Vector3i], order: int, type: int)

@onready var _camera: OrbitCamera = $Camera
@onready var _overlay: CanvasLayer = $Overlay


## Aims the camera at the middle of a world and adds the order tools for it.
##
## [param world]: The world, with its map made.
func control(world: World) -> void:
	_camera.focus_on(CellSpace.to_world(world.centre))
	var tools := OrderTools.new(world.grid, _camera, world.supply_centre)
	tools.orders_changed.connect(orders_changed.emit)
	tools.preview_changed.connect(preview_changed.emit)
	_overlay.add_child(tools)
