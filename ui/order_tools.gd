## Order tools: buttons for giving orders and the mouse drags that place them.
##
## Remove, Build, Shape and Recipes buttons sit in the top left corner. Build
## opens a menu over itself listing the block types available now
## ([method OrderJob.available_types]). One type is always chosen, first
## [constant DEFAULT_TYPE], and stays chosen when it runs out. Shape lists the
## shapes a drag makes ([enum Shape]). Choosing a type or a shape starts
## building, but a shape Remove can make keeps the remove tool on. Both show
## icons ([BlockIcons]), with the names as tooltips.
## Pressing the left button starts a drag ([OrderDrag]), moving stretches it to
## the block pointed at and releasing gives the orders. For a cube the drag marks
## the level base; after the release moving the mouse up or down sets the height
## or depth, and a click gives the orders.
## Build starts in the empty cell on the face under the pointer, of a block or
## of a build order, so orders can be stacked. Remove orders blocks removed;
## started on an order it deletes the orders in the shape instead.
## Recipes opens a menu of the recipes ([method Recipe.all]); with one chosen, it
## is previewed under the pointer with its front toward the supply area, C turns it
## a quarter and keeps it that way, and a click orders all its blocks that go
## into empty cells. Escape or a right click
## turns the tool off and cancels a drag, as does the Remove button or the
## chosen recipe again; a right drag moves the view and keeps the tool.
## Orders get priority [constant OrderJob.PLAYER_PRIORITY].
class_name OrderTools
extends HBoxContainer

## Emitted after an order was added or cleared.
signal orders_changed
## Emitted when the cells a drag or a recipe click would change have changed.
##
## [param cells]: The cells; empty when there is nothing to show.
## [param color]: Colour to show them in.
signal preview_changed(cells: Array[Vector3i], color: Color)

## Shapes a drag makes: one block where it starts, a straight line, a flat
## rectangle, a stairway, a filled box, or the walls and roof of a box.
enum Shape { SINGLE, LINE, AREA, STAIRS, CUBE, HOLLOW_CUBE }

## Opposite corner of the shape in its icon, from the start cell, and its height,
## by [enum Shape] value. Stairs climb away from the viewer.
const ICON_CORNERS: Array[Vector3i] = [
	Vector3i.ZERO, Vector3i(3, 0, 0), Vector3i(2, 2, 0),
	Vector3i(-3, 0, 0), Vector3i(2, 2, 2), Vector3i(3, 3, 3),
]
## Width of the icons on the buttons, in pixels.
const BUTTON_ICON_WIDTH := 24

## No cell.
const NO_CELL := Vector3i(-1, -1, -1)
## Pixels the mouse may move during a right click before it counts as a drag.
const CLICK_MOVE := 4.0
## Block type chosen at the start.
const DEFAULT_TYPE := BlockType.WHITE
## Names of the shapes, by [enum Shape] value.
const SHAPE_NAMES: Array[String] = ["Single", "Line", "Area", "Stairs", "Cube", "Hollow cube"]
## Colour of the preview of deleting orders.
const CLEAR_COLOR := Color(1.0, 1.0, 1.0, 0.45)

## Block type to build.
var build_type := DEFAULT_TYPE
## Whether the build tool is on.
var is_building := false
## Shape a drag makes.
var shape := Shape.AREA
## Recipe a click orders, or null when the recipe tool is off.
var recipe: Recipe

var _grid: BlockGrid
var _camera: Camera3D
var _remove_button: Button
var _build_button: MenuButton
var _shape_button: MenuButton
var _recipe_button: MenuButton
## The recipes in the menu, by menu id.
var _recipes := Recipe.all()
## Centre cell of the supply area's top layer, which recipes face.
var _supply_centre: Vector3i
## The cell the recipe is previewed in, or [constant NO_CELL].
var _recipe_cell := NO_CELL
## Quarter turns of the recipe set with C, or -1 to face the supply area.
var _recipe_turns := -1
## The drag going on, or null.
var _drag: OrderDrag
## Whether the drag's base is done and the mouse now sets its height.
var _is_raising := false
## Level the mouse pointed at beside the box when its base was done.
var _raise_start := 0.0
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
func is_removing() -> bool:
	return _remove_button.button_pressed


## Whether a drag makes a box, which needs a second click.
##
## Returns: True for a cube and a hollow cube.
func is_making_box() -> bool:
	return shape == Shape.CUBE or shape == Shape.HOLLOW_CUBE


## Starts, stretches and finishes a drag with the left mouse button; Escape or
## a right click turns the tool off. With a recipe chosen, moving previews it
## pressing the left button orders it and C turns it.
##
## [param event]: The input event.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_turn_off()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_C and recipe != null:
		_recipe_turns = (_current_turns() + 1) % 4
		_show_recipe()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_right_moved = 0.0
		elif _right_moved <= CLICK_MOVE:
			_turn_off()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _is_raising:
			_give_orders(_changed_cells())
			_end_drag()
			get_viewport().set_input_as_handled()
		elif event.pressed and recipe != null:
			_preview_recipe(event.position)
			_order_recipe()
			get_viewport().set_input_as_handled()
		elif event.pressed and (is_removing() or is_building):
			_start_drag(event.position)
			get_viewport().set_input_as_handled()
		elif not event.pressed and _drag != null:
			_stretch_drag(event.position)
			if is_making_box():
				_is_raising = true
				_raise_start = _pointed_level(event.position)
			else:
				_give_orders(_changed_cells())
				_end_drag()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		_right_moved += event.relative.length()
		if _is_raising:
			_raise_drag(event.position)
		elif _drag != null:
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
	if pointed_cell != NO_CELL and _drag.stretch_to(pointed_cell, is_making_box()):
		_show_preview()


## Sets the box's height from how far the mouse has moved up or down since its
## base was done, within the grid.
##
## [param screen_point]: The pointer, in viewport pixels.
func _raise_drag(screen_point: Vector2) -> void:
	var base_level := _drag.start_cell.z
	var height := clampi(roundi(_pointed_level(screen_point) - _raise_start), -base_level, _grid.size.z - 1 - base_level)
	if height != _drag.height:
		_drag.height = height
		_show_preview()


## Finds the level the mouse points at on an upright plane through the drag's
## end cell, facing the camera.
##
## [param screen_point]: The pointer, in viewport pixels.
##
## Returns: The level, in blocks; the drag's own while it points past the plane.
func _pointed_level(screen_point: Vector2) -> float:
	var facing := _camera.global_basis.z
	facing.y = 0.0
	var plane := Plane(facing.normalized(), BlockRenderer.to_world(_drag.end_cell))
	var point: Variant = plane.intersects_ray(_camera.project_ray_origin(screen_point), _camera.project_ray_normal(screen_point))
	return point.y / BlockType.BLOCK_HEIGHT if point != null else float(_drag.start_cell.z + _drag.height)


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
	_is_raising = false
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
	return _shape_cells(_drag, shape).filter(func(cell: Vector3i) -> bool:
		if not _grid.contains(cell):
			return false
		if _is_clearing:
			return _has_order(cell)
		return (_grid.get_block(cell) != BlockType.EMPTY) == is_removing())


## Lists the cells of a shape.
##
## [param drag]: The drag that sets its corners.
## [param drawn_shape]: The [enum Shape].
##
## Returns: The cells.
func _shape_cells(drag: OrderDrag, drawn_shape: int) -> Array[Vector3i]:
	match drawn_shape:
		Shape.SINGLE:
			return [drag.start_cell]
		Shape.LINE:
			return drag.line_cells()
		Shape.STAIRS:
			return drag.stair_cells()
		Shape.HOLLOW_CUBE:
			return drag.hollow_cells()
	return drag.cells()


## Draws a shape's icon in the colour of the chosen block type. The hollow cube
## is drawn without its two near walls, to show that it is empty.
##
## [param drawn_shape]: The [enum Shape].
##
## Returns: The icon.
func _shape_icon(drawn_shape: int) -> Texture2D:
	var corner := ICON_CORNERS[drawn_shape]
	var drag := OrderDrag.new(Vector3i.ZERO)
	drag.end_cell = Vector3i(corner.x, corner.y, 0)
	drag.height = corner.z
	var cells := _shape_cells(drag, drawn_shape)
	if drawn_shape == Shape.HOLLOW_CUBE:
		cells = cells.filter(func(cell: Vector3i) -> bool: return cell.x == 0 or cell.y == 0 or cell.z == corner.z)
	return BlockIcons.draw(cells, BlockType.block(build_type).color)


## Draws a block type's icon, one block.
##
## [param type]: The block type.
##
## Returns: The icon.
func _type_icon(type: int) -> Texture2D:
	return BlockIcons.draw([Vector3i.ZERO], BlockType.block(type).color)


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
	_show_recipe()


## Emits the empty cells the chosen recipe would fill where it is previewed.
func _show_recipe() -> void:
	var cells: Array[Vector3i] = []
	var placed_blocks := _placed_recipe()
	for cell in placed_blocks:
		if _grid.contains(cell) and _grid.get_block(cell) == BlockType.EMPTY:
			cells.append(cell)
	# A recipe is made of one block type so far, so one colour shows it.
	preview_changed.emit(cells, OrderRenderer.build_color(recipe.blocks.values()[0]))


## Quarter turns of the chosen recipe: those set with C, else those that turn its
## front toward the supply area.
##
## Returns: The turns, 0 to 3.
func _current_turns() -> int:
	if _recipe_turns >= 0:
		return _recipe_turns
	return 0 if _recipe_cell == NO_CELL else Recipe.turns_toward(_recipe_cell, _supply_centre)


## The chosen recipe placed and turned where it is previewed.
##
## Returns: Cell to block type; empty when it is previewed nowhere.
func _placed_recipe() -> Dictionary[Vector3i, int]:
	if _recipe_cell == NO_CELL:
		return {}
	return recipe.placed_at(_recipe_cell, _current_turns())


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
		menu.add_icon_radio_check_item(_type_icon(type), "", type)
		menu.set_item_checked(-1, type == build_type)
		menu.set_item_tooltip(-1, _type_name(type))
	if menu.get_item_count() == 0:
		menu.add_item("No blocks available")
		menu.set_item_disabled(0, true)


## Turns the remove tool on or off; on turns the other tools off, and sets a
## shape it cannot make back to an area.
##
## [param is_on]: Whether the Remove button is pressed.
func _on_remove_toggled(is_on: bool) -> void:
	if is_on:
		if not _can_remove(shape):
			_set_shape(Shape.AREA)
		_set_tool(true, false)
	else:
		_turn_off()


## Turns every tool off and sets the shape back to an area. The block type
## stays chosen.
func _turn_off() -> void:
	_set_shape(Shape.AREA)
	_set_tool(false, false)


## Lists the shapes in the shape menu, with the chosen one checked.
func _fill_shape_menu() -> void:
	var menu := _shape_button.get_popup()
	menu.clear()
	for i in SHAPE_NAMES.size():
		menu.add_icon_radio_check_item(_shape_icon(i), "", i)
		menu.set_item_checked(i, i == shape)
		menu.set_item_tooltip(i, SHAPE_NAMES[i])


## Chooses the shape a drag makes and starts building, unless the remove tool is
## on and can make the shape.
##
## [param chosen_shape]: The [enum Shape] chosen in the menu.
func _on_shape_chosen(chosen_shape: int) -> void:
	if _drag != null:
		_end_drag()
	_set_shape(chosen_shape)
	_set_tool(is_removing() and _can_remove(chosen_shape), not (is_removing() and _can_remove(chosen_shape)))


## Sets the shape a drag makes.
##
## [param new_shape]: The [enum Shape].
func _set_shape(new_shape: int) -> void:
	shape = new_shape as Shape


## Whether the remove tool can make a shape.
##
## [param removed_shape]: The [enum Shape].
##
## Returns: True for all but stairs and a hollow cube.
func _can_remove(removed_shape: int) -> bool:
	return removed_shape != Shape.STAIRS and removed_shape != Shape.HOLLOW_CUBE


## Chooses a block type and starts building it.
##
## [param type]: The block type chosen in the menu.
func _on_build_type_chosen(type: int) -> void:
	build_type = type
	_set_tool(false, true)


## Chooses a recipe, or turns the recipe tool off if it was the chosen one.
##
## [param index]: Index of the recipe chosen in the menu.
func _on_recipe_chosen(index: int) -> void:
	_set_tool(false, false, null if _recipes[index] == recipe else _recipes[index])


## Sets which tool is on and shows it on the buttons; a drag or a recipe
## preview is cancelled.
##
## [param is_removing_on]: Whether the remove tool is on.
## [param is_building_on]: Whether the build tool is on.
## [param chosen_recipe]: The recipe to place, or null for none.
func _set_tool(is_removing_on: bool, is_building_on: bool, chosen_recipe: Recipe = null) -> void:
	if _drag != null or recipe != null:
		_end_drag()
	_recipe_cell = NO_CELL
	_recipe_turns = -1
	recipe = chosen_recipe
	_recipe_button.text = "Recipes" if recipe == null else "Recipe: %s" % recipe.recipe_name
	_remove_button.set_pressed_no_signal(is_removing_on)
	is_building = is_building_on
	_show_choices()


## Shows the chosen block type on the build button, and the shape on the shape
## button while a tool is on that uses it.
func _show_choices() -> void:
	_build_button.icon = _type_icon(build_type)
	_build_button.tooltip_text = _type_name(build_type)
	var is_shape_used := is_building or is_removing()
	_shape_button.icon = _shape_icon(shape) if is_shape_used else null
	_shape_button.tooltip_text = SHAPE_NAMES[shape] if is_shape_used else ""


## Name of a block type for display.
##
## [param type]: The block type.
##
## Returns: The name.
func _type_name(type: int) -> String:
	return BlockType.block(type).block_name.capitalize()
