## Order tools: buttons for giving orders and the clicks that place them.
##
## A Remove button and a Build button sit in the top left corner. With Remove
## on, a left click on a block orders it removed. Build opens a menu over
## itself listing the block types available now
## ([method OrderJob.available_types]); with a type chosen, a left click on a
## block's face orders a block of that type built in the empty cell on that
## face. Clicking a cell that already has the same player order clears it.
## The Remove button or the chosen menu entry again, or Escape, turns the
## tool off. Orders get priority [constant OrderJob.PLAYER_PRIORITY].
class_name OrderTools
extends HBoxContainer

## Emitted after an order was added or cleared.
signal orders_changed

## Block type a build click orders; [constant BlockType.EMPTY] when the build
## tool is off.
var build_type := BlockType.EMPTY

var _grid: BlockGrid
var _camera: Camera3D
var _remove_button: Button
var _build_button: MenuButton


## Creates the tools.
##
## [param grid]: The block grid.
## [param camera]: The camera the clicks are seen through.
func _init(grid: BlockGrid, camera: Camera3D) -> void:
	_grid = grid
	_camera = camera
	position = Vector2(8, 8)
	_remove_button = Button.new()
	_remove_button.text = "Remove"
	_remove_button.toggle_mode = true
	_remove_button.toggled.connect(_on_remove_toggled)
	add_child(_remove_button)
	_build_button = MenuButton.new()
	_build_button.text = "Build"
	_build_button.flat = false
	_build_button.about_to_popup.connect(_fill_build_menu)
	_build_button.get_popup().id_pressed.connect(_on_build_type_chosen)
	add_child(_build_button)


## Whether the remove tool is on.
##
## Returns: True if a click orders a removal.
func is_removing() -> bool:
	return _remove_button.button_pressed


## Places or clears an order on a left click, and turns the tool off on Escape.
##
## [param event]: The input event.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_set_tool(false, BlockType.EMPTY)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_removing() or build_type != BlockType.EMPTY:
			var hit := CellPicker.pick(_grid, _camera, event.position)
			if not hit.is_empty():
				_order_at(hit["cell"], hit["normal"])
				get_viewport().set_input_as_handled()


## Orders a removal of a clicked block, or a build in the cell on its clicked
## face; clears the same player order if the cell has it.
##
## [param cell]: The clicked block.
## [param normal]: Offset from it to the cell on the clicked face.
func _order_at(cell: Vector3i, normal: Vector3i) -> void:
	var order := BlockGrid.ORDER_REMOVE
	var target := cell
	if not is_removing():
		order = BlockGrid.ORDER_BUILD
		target = cell + normal
		if not _grid.contains(target) or _grid.get_block(target) != BlockType.EMPTY:
			return
	var has_same := _grid.get_order(target) == order and _grid.get_order_type(target) == (build_type if order == BlockGrid.ORDER_BUILD else 0) \
		and _grid.get_order_priority(target) == OrderJob.PLAYER_PRIORITY
	if has_same:
		_grid.set_order(target, BlockGrid.ORDER_NONE, 0, 0)
	else:
		_grid.set_order(target, order, build_type, OrderJob.PLAYER_PRIORITY)
	orders_changed.emit()


## Lists the block types available now in the build menu, with the chosen one
## checked.
func _fill_build_menu() -> void:
	var menu := _build_button.get_popup()
	menu.clear()
	for type in OrderJob.available_types(_grid):
		menu.add_check_item(BlockType.block(type).block_name.capitalize(), type)
		menu.set_item_checked(menu.get_item_count() - 1, type == build_type)
	if menu.get_item_count() == 0:
		menu.add_item("No blocks available")
		menu.set_item_disabled(0, true)


## Turns the remove tool on or off; on turns the build tool off.
##
## [param is_on]: Whether the Remove button is pressed.
func _on_remove_toggled(is_on: bool) -> void:
	if is_on:
		_set_tool(true, BlockType.EMPTY)


## Chooses a block type to build, or turns the build tool off if it was the
## chosen one.
##
## [param type]: The block type chosen in the menu.
func _on_build_type_chosen(type: int) -> void:
	_set_tool(false, BlockType.EMPTY if type == build_type else type)


## Sets which tool is on and shows it on the buttons.
##
## [param is_removing_on]: Whether the remove tool is on.
## [param type]: The block type to build, [constant BlockType.EMPTY] for none.
func _set_tool(is_removing_on: bool, type: int) -> void:
	_remove_button.set_pressed_no_signal(is_removing_on)
	build_type = type
	_build_button.text = "Build" if type == BlockType.EMPTY else "Build: %s" % BlockType.block(type).block_name.capitalize()
