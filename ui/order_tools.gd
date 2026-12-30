## Order tools: the buttons and menus for giving orders, and what the mouse and
## keys do with the chosen tool.
##
## Remove, Build, Shape and Recipes buttons sit in the top left corner. Build
## opens a menu over itself listing the block types available now
## ([method Orders.available_types]). One type is always chosen, first
## [constant DEFAULT_TYPE], and stays chosen when it runs out. Shape lists the
## shapes a drag makes ([Shapes]). Choosing a type or a shape starts building,
## but a shape Remove can make keeps the remove tool on. Both show icons
## ([BlockIcons]), with the names as tooltips. Recipes lists the recipes
## ([method Recipe.all]).
## The left button goes to the tool that is on, [DragTool] or [RecipeTool], and C
## turns a recipe. Escape or a right click turns the tool off, as does the Remove
## button or the chosen recipe again; a right drag moves the view and keeps the
## tool.
class_name OrderTools
extends HBoxContainer

## Emitted after an order was added or cleared.
signal orders_changed
## Emitted when the cells a drag or a recipe click would change have changed.
##
## [param cells]: The cells; empty when there is nothing to show.
## [param order]: The order they would get; [constant BlockGrid.ORDER_NONE] when
## orders are deleted.
## [param type]: Block type of a build order.
signal preview_changed(cells: Array[Vector3i], order: int, type: int)

## Width of the icons on the buttons, in pixels.
const BUTTON_ICON_WIDTH := 24
## Pixels the mouse may move during a right click before it counts as a drag.
const CLICK_MOVE := 4.0
## Block type chosen at the start.
const DEFAULT_TYPE := BlockType.WHITE

## Block type to build.
var _build_type := DEFAULT_TYPE
## Whether the build tool is on.
var _is_building := false
## Shape a drag makes, a [enum Shapes.Kind].
var _shape := Shapes.Kind.AREA

var _grid: BlockGrid
var _drag_tool: DragTool
var _recipe_tool: RecipeTool
var _remove_button: Button
var _build_button: MenuButton
var _shape_button: MenuButton
var _recipe_button: MenuButton
## The recipes in the menu, by menu id.
var _recipes := Recipe.all()
## Pixels the mouse has moved since the right button was pressed.
var _right_moved := 0.0


## Creates the tools.
##
## [param grid]: The block grid.
## [param camera]: The camera the clicks are seen through.
## [param supply_centre]: Centre cell of the supply area's top layer.
func _init(grid: BlockGrid, camera: Camera3D, supply_centre: Vector3i) -> void:
	_grid = grid
	_drag_tool = DragTool.new(grid, camera)
	_recipe_tool = RecipeTool.new(grid, camera, supply_centre)
	for tool: RefCounted in [_drag_tool, _recipe_tool]:
		tool.orders_changed.connect(orders_changed.emit)
		tool.preview_changed.connect(preview_changed.emit)
	position = Vector2(8, 8)
	_remove_button = Button.new()
	_remove_button.text = "Remove"
	_remove_button.toggle_mode = true
	_remove_button.toggled.connect(_on_remove_toggled)
	add_child(_remove_button)
	_build_button = MenuButton.new()
	_build_button.text = "Build"
	_build_button.flat = false
	_build_button.add_theme_constant_override("icon_max_width", BUTTON_ICON_WIDTH)
	_build_button.about_to_popup.connect(_fill_build_menu)
	_build_button.get_popup().id_pressed.connect(_on_build_type_chosen)
	add_child(_build_button)
	_shape_button = MenuButton.new()
	_shape_button.text = "Shape"
	_shape_button.flat = false
	_shape_button.add_theme_constant_override("icon_max_width", BUTTON_ICON_WIDTH)
	_shape_button.about_to_popup.connect(_fill_shape_menu)
	_shape_button.get_popup().id_pressed.connect(_on_shape_chosen)
	add_child(_shape_button)
	_recipe_button = MenuButton.new()
	_recipe_button.text = "Recipes"
	_recipe_button.flat = false
	_recipe_button.about_to_popup.connect(_fill_recipe_menu)
	_recipe_button.get_popup().id_pressed.connect(_on_recipe_chosen)
	add_child(_recipe_button)
	_show_choices()


## Whether the remove tool is on.
##
## Returns: True if a click orders a removal.
func _is_removing() -> bool:
	return _remove_button.button_pressed


## Passes the left button and mouse moves to the tool that is on, turns a recipe
## with C, and turns the tool off with Escape or a right click.
##
## [param event]: The input event.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_turn_off()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_C and _recipe_tool.recipe != null:
		_recipe_tool.turn()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_right_moved = 0.0
		elif _right_moved <= CLICK_MOVE:
			_turn_off()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _recipe_tool.recipe != null:
			_recipe_tool.order(event.position)
			get_viewport().set_input_as_handled()
		elif event.pressed and (_is_removing() or _is_building):
			_drag_tool.press(event.position)
			get_viewport().set_input_as_handled()
		elif not event.pressed and _drag_tool.is_dragging():
			_drag_tool.release(event.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		_right_moved += event.relative.length()
		if _recipe_tool.recipe != null:
			_recipe_tool.preview(event.position)
		else:
			_drag_tool.move(event.position)


## Lists the block types available now in the build menu, with the chosen one
## checked.
func _fill_build_menu() -> void:
	var menu := _build_button.get_popup()
	menu.clear()
	for type in Orders.available_types(_grid):
		menu.add_icon_radio_check_item(_type_icon(type), "", type)
		menu.set_item_checked(-1, type == _build_type)
		menu.set_item_tooltip(-1, _type_name(type))
	if menu.get_item_count() == 0:
		menu.add_item("No blocks available")
		menu.set_item_disabled(0, true)


## Lists the shapes in the shape menu, with the chosen one checked.
func _fill_shape_menu() -> void:
	var menu := _shape_button.get_popup()
	menu.clear()
	for i in Shapes.NAMES.size():
		menu.add_icon_radio_check_item(Shapes.icon(i, _build_type), "", i)
		menu.set_item_checked(i, i == _shape)
		menu.set_item_tooltip(i, Shapes.NAMES[i])


## Lists the recipes in the recipe menu, with the chosen one checked.
func _fill_recipe_menu() -> void:
	var menu := _recipe_button.get_popup()
	menu.clear()
	for i in _recipes.size():
		menu.add_check_item(_recipes[i].recipe_name, i)
		menu.set_item_checked(i, _recipes[i] == _recipe_tool.recipe)


## Turns the remove tool on or off; on turns the other tools off, and sets a
## shape it cannot make back to an area.
##
## [param is_on]: Whether the Remove button is pressed.
func _on_remove_toggled(is_on: bool) -> void:
	if is_on:
		if not Shapes.can_remove(_shape):
			_shape = Shapes.Kind.AREA
		_set_tool(true, false)
	else:
		_turn_off()


## Chooses a block type and starts building it.
##
## [param type]: The block type chosen in the menu.
func _on_build_type_chosen(type: int) -> void:
	_build_type = type
	_set_tool(false, true)


## Chooses the shape a drag makes and starts building, unless the remove tool is
## on and can make the shape.
##
## [param chosen_shape]: The [enum Shapes.Kind] chosen in the menu.
func _on_shape_chosen(chosen_shape: int) -> void:
	_shape = chosen_shape as Shapes.Kind
	var stays_removing := _is_removing() and Shapes.can_remove(chosen_shape)
	_set_tool(stays_removing, not stays_removing)


## Chooses a recipe, or turns the recipe tool off if it was the chosen one.
##
## [param index]: Index of the recipe chosen in the menu.
func _on_recipe_chosen(index: int) -> void:
	_set_tool(false, false, null if _recipes[index] == _recipe_tool.recipe else _recipes[index])


## Turns every tool off and sets the shape back to an area. The block type
## stays chosen.
func _turn_off() -> void:
	_shape = Shapes.Kind.AREA
	_set_tool(false, false)


## Sets which tool is on and shows it on the buttons; a drag or a recipe
## preview is cancelled.
##
## [param is_removing_on]: Whether the remove tool is on.
## [param is_building_on]: Whether the build tool is on.
## [param chosen_recipe]: The recipe to place, or null for none.
func _set_tool(is_removing_on: bool, is_building_on: bool, chosen_recipe: Recipe = null) -> void:
	_drag_tool.cancel()
	_drag_tool.is_removing = is_removing_on
	_drag_tool.build_type = _build_type
	_drag_tool.shape = _shape
	_recipe_tool.choose(chosen_recipe)
	_remove_button.set_pressed_no_signal(is_removing_on)
	_is_building = is_building_on
	_show_choices()


## Shows the chosen block type and recipe on their buttons, and the shape on the
## shape button while a tool is on that uses it.
func _show_choices() -> void:
	_build_button.icon = _type_icon(_build_type)
	_build_button.tooltip_text = _type_name(_build_type)
	var is_shape_used := _is_building or _is_removing()
	_shape_button.icon = Shapes.icon(_shape, _build_type) if is_shape_used else null
	_shape_button.tooltip_text = Shapes.NAMES[_shape] if is_shape_used else ""
	var recipe := _recipe_tool.recipe
	_recipe_button.text = "Recipes" if recipe == null else "Recipe: %s" % recipe.recipe_name


## Draws a block type's icon, one block.
##
## [param type]: The block type.
##
## Returns: The icon.
func _type_icon(type: int) -> Texture2D:
	return BlockIcons.draw([Vector3i.ZERO], BlockType.block(type).color)


## Name of a block type for display.
##
## [param type]: The block type.
##
## Returns: The name.
func _type_name(type: int) -> String:
	return BlockType.block(type).block_name.capitalize()
