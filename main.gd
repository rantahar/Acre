## Main scene: connects the modules, one child node each, and has the light and
## the sky.
##
## Changes made by the stewards and the player are announced by the world, so
## everything that shows or follows the map listens to the world only.
extends Node3D

@onready var _world: World = $World
@onready var _stewards: Stewards = $Stewards
@onready var _map_renderer: MapRenderer = $MapRenderer
@onready var _ui: UI = $UI


## Makes the map, connects the modules and places a steward mid-map.
func _ready() -> void:
	_world.generate()
	_map_renderer.follow(_world)
	_ui.control(_world)
	_ui.orders_changed.connect(_world.orders_changed.emit)
	_ui.preview_changed.connect(_map_renderer.show_preview)
	_stewards.blocks_changed.connect(_world.blocks_changed.emit)
	_stewards.add_steward(_world.grid, Vector2i(_world.centre.x, _world.centre.y), _world.supply_centre)
