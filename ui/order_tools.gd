## Order tools: buttons for giving orders and the mouse drags that place them.
##
## Remove, Build and Recipes buttons sit in the top left corner. Build opens
## a menu over itself listing the block types available now
## ([method OrderJob.available_types]). With a tool on, pressing the left
## button starts a line or rectangle of cells ([OrderDrag]), dragging stretches
## it to the block pointed at and releasing gives the orders; a click without a
## drag orders one cell.
## Build starts in the empty cell on the face under the pointer, of a block or
## of a build order, so orders can be stacked. Remove orders blocks removed;
## started on an order it deletes the orders in the rectangle instead.
## Recipes opens a menu of the recipes ([method Recipe.all]); with one
## chosen, it is previewed under the pointer with its front toward the supply
## area, and a click orders all its blocks that go into empty cells. Escape or
## a right click turns the tool off and cancels a drag, as does the Remove
## button or the chosen menu entry again; a right drag moves the view and keeps
## the tool. Orders get priority
## [constant OrderJob.PLAYER_PRIORITY].
class_name OrderTools
extends HBoxContainer

## Emitted after an order was added or cleared.
signal orders_changed
## Emitted when the cells a drag or a recipe click would change have changed.
##
## [param cells]: The cells; empty when there is nothing to show.
## [param color]: Colour to show them in.
signal preview_changed(cells: Array[Vector3i], color: Color)

## No cell.
const NO_CELL := Vector3i(-1, -1, -1)
## Pixels the mouse may move during a right click before it counts as a drag.
const CLICK_MOVE := 4.0
## Colour of the preview of deleting orders.
const CLEAR_COLOR := Color(1.0, 1.0, 1.0, 0.45)

## Block type a build click orders; [constant BlockType.EMPTY] when the build
## tool is off.
var build_type := BlockType.EMPTY
## Recipe a click orders, or null when the recipe tool is off.
var recipe: Recipe

var _grid: BlockGrid
var _camera: Camera3D
var _remove_button: Button
var _build_button: MenuButton
var _recipe_button: MenuButton
## The recipes in the menu, by menu id.
var _recipes := Recipe.all()
## Centre cell of the supply area's top layer, which recipes face.
var _supply_centre: Vector3i
## The cell the recipe is previewed in, or [constant NO_CELL].
var _recipe_cell := NO_CELL
## The drag going on, or null.
var _drag: OrderDrag
## Whether the drag deletes orders instead of giving them.
var _is_clearing := false
## Pixels the mouse has moved since the right button was pressed.
var _right_moved := 0.0


## Creates the tools.
##
## [param grid]: The block grid.
## [param camera]: The camera the clicks are seen through.
## [param supply_centre]: Centre cell of the supply area's top layer.
func _init(grid: BlockGrid, camera: Camera3D, supply_centre: Vector3i) -> void:
	_supply_centre = supply_centre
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
	_recipe_button = MenuButton.new()
	_recipe_button.text = "Recipes"
	_recipe_button.flat = false
	_recipe_button.about_to_popup.connect(_fill_recipe_menu)
	_recipe_button.get_popup().id_pressed.connect(_on_recipe_chosen)
	add_child(_recipe_button)


## Whether the remove tool is on.
##
## Returns: True if a click orders a removal.
func is_removing() -> bool:
	return _remove_button.button_pressed


## Starts, stretches and finishes a drag with the left mouse button; Escape or
## a right click turns the tool off. With a recipe chosen, moving previews it
## and pressing the left button orders it.
##
## [param event]: The input event.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_set_tool(false, BlockType.EMPTY)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_right_moved = 0.0
		elif _right_moved <= CLICK_MOVE:
			_set_tool(false, BlockType.EMPTY)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and recipe != null:
			_preview_recipe(event.position)
			_order_recipe()
			get_viewport().set_input_as_handled()
		elif event.pressed and (is_removing() or build_type != BlockType.EMPTY):
			_start_drag(event.position)
			get_viewport().set_input_as_handled()
		elif not event.pressed and _drag != null:
			_stretch_drag(event.position)
			_give_orders(_changed_cells())
			_end_drag()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		_right_moved += event.relative.length()
		if _drag != null:
			_stretch_drag(event.position)
		elif recipe != null:
			_preview_recipe(event.position)


## Starts a drag at the cell under the pointer, if there is one to order in.
##
## [param screen_point]: The pointer, in viewport pixels.
func _start_drag(screen_point: Vector2) -> void:
	var start := _pointed_cell(screen_point)
	if start == NO_CELL:
		return
	_is_clearing = is_removing() and _has_order(start)
	_drag = OrderDrag.new(start)
	_show_preview()


## Stretches the drag to the cell under the pointer; it stays as it is while
## the pointer is on none.
##
## [param screen_point]: The pointer, in viewport pixels.
func _stretch_drag(screen_point: Vector2) -> void:
	var pointed_cell := _pointed_cell(screen_point)
	if pointed_cell != NO_CELL and _drag.stretch_to(pointed_cell):
		_show_preview()


## Finds the cell the tool would order in under the pointer: the block or order
## pointed at when removing, the empty cell on its face when building.
##
## [param screen_point]: The pointer, in viewport pixels.
##
## Returns: The cell, or [constant NO_CELL].
func _pointed_cell(screen_point: Vector2) -> Vector3i:
	var hit := CellPicker.pick(_grid, _camera, screen_point, _has_order)
	if hit.is_empty():
		return NO_CELL
	if is_removing():
		return hit["cell"]
	var face_cell: Vector3i = hit["cell"] + hit["normal"]
	return face_cell if _grid.contains(face_cell) and _grid.get_block(face_cell) == BlockType.EMPTY else NO_CELL


## Ends the drag and its preview.
func _end_drag() -> void:
	_drag = null
	var no_cells: Array[Vector3i] = []
	preview_changed.emit(no_cells, CLEAR_COLOR)


## Whether a cell has an order. An order in an empty cell stops the pointer.
##
## [param cell]: The cell.
##
## Returns: True if it has one.
func _has_order(cell: Vector3i) -> bool:
	return _grid.get_order(cell) != BlockGrid.ORDER_NONE


## Lists the cells of the drag that its orders apply to: orders when
## deleting, blocks when removing, empty cells when building.
##
## Returns: The cells.
func _changed_cells() -> Array[Vector3i]:
	return _drag.cells().filter(func(cell: Vector3i) -> bool:
		if _is_clearing:
			return _has_order(cell)
		return (_grid.get_block(cell) != BlockType.EMPTY) == is_removing())


## Emits the cells the drag would change now, in the colour of the tool.
func _show_preview() -> void:
	var color := CLEAR_COLOR
	if not _is_clearing:
		color = OrderRenderer.REMOVE_COLOR if is_removing() else OrderRenderer.build_color(build_type)
	preview_changed.emit(_changed_cells(), color)


## Gives the drag's order to cells, or deletes their orders.
##
## [param cells]: The cells, from [method _changed_cells].
func _give_orders(cells: Array[Vector3i]) -> void:
	var order := BlockGrid.ORDER_REMOVE if is_removing() else BlockGrid.ORDER_BUILD
	if _is_clearing:
		order = BlockGrid.ORDER_NONE
	for cell in cells:
		_grid.set_order(cell, order, build_type, OrderJob.PLAYER_PRIORITY)
	orders_changed.emit()


## Shows the chosen recipe in the cell under the pointer, or nothing when the
## pointer is on none.
##
## [param screen_point]: The pointer, in viewport pixels.
func _preview_recipe(screen_point: Vector2) -> void:
	var pointed_cell := _pointed_cell(screen_point)
	if pointed_cell == _recipe_cell:
		return
	_recipe_cell = pointed_cell
	var cells: Array[Vector3i] = []
	var placed_blocks := _placed_recipe()
	for cell in placed_blocks:
		if _grid.contains(cell) and _grid.get_block(cell) == BlockType.EMPTY:
			cells.append(cell)
	# A recipe is made of one block type so far, so one colour shows it.
	preview_changed.emit(cells, OrderRenderer.build_color(recipe.blocks.values()[0]))


## The chosen recipe placed where it is previewed, its front toward the supply
## area.
##
## Returns: Cell to block type; empty when it is previewed nowhere.
func _placed_recipe() -> Dictionary[Vector3i, int]:
	if _recipe_cell == NO_CELL:
		return {}
	return recipe.placed_at(_recipe_cell, Recipe.turns_toward(_recipe_cell, _supply_centre))


## Orders the chosen recipe built where it is previewed.
func _order_recipe() -> void:
	Recipe.order(_grid, _placed_recipe(), OrderJob.PLAYER_PRIORITY)
	orders_changed.emit()


## Lists the recipes in the recipe menu, with the chosen one checked.
func _fill_recipe_menu() -> void:
	var menu := _recipe_button.get_popup()
	menu.clear()
	for i in _recipes.size():
		menu.add_check_item(_recipes[i].recipe_name, i)
		menu.set_item_checked(i, _recipes[i] == recipe)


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


## Turns the remove tool on or off; on turns the other tools off.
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


## Chooses a recipe, or turns the recipe tool off if it was the chosen one.
##
## [param index]: Index of the recipe chosen in the menu.
func _on_recipe_chosen(index: int) -> void:
	_set_tool(false, BlockType.EMPTY, null if _recipes[index] == recipe else _recipes[index])


## Sets which tool is on and shows it on the buttons; a drag or a recipe
## preview is cancelled.
##
## [param is_removing_on]: Whether the remove tool is on.
## [param type]: The block type to build, [constant BlockType.EMPTY] for none.
## [param chosen_recipe]: The recipe to place, or null for none.
func _set_tool(is_removing_on: bool, type: int, chosen_recipe: Recipe = null) -> void:
	if _drag != null or recipe != null:
		_end_drag()
	_recipe_cell = NO_CELL
	recipe = chosen_recipe
	_recipe_button.text = "Recipes" if recipe == null else "Recipe: %s" % recipe.recipe_name
	_remove_button.set_pressed_no_signal(is_removing_on)
	build_type = type
	_build_button.text = "Build" if type == BlockType.EMPTY else "Build: %s" % BlockType.block(type).block_name.capitalize()
