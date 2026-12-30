## Recipe tool: previews a recipe under the pointer and orders it with a click.
##
## The recipe's front is toward the supply area until it is turned; then it keeps
## its turn until another recipe is chosen. An order covers the recipe's blocks
## that go into empty cells, with priority [constant Orders.PLAYER_PRIORITY].
class_name RecipeTool
extends RefCounted

## Emitted after an order was added or cleared.
signal orders_changed
## Emitted when the cells a click would change have changed.
##
## [param cells]: The cells; empty when there is nothing to show.
## [param order]: The order they would get; [constant BlockGrid.ORDER_NONE] when
## orders are deleted.
## [param type]: Block type of a build order.
signal preview_changed(cells: Array[Vector3i], order: int, type: int)

## The chosen recipe, or null when the tool is off.
var recipe: Recipe

var _grid: BlockGrid
var _camera: Camera3D
## Centre cell of the supply area's top layer, which recipes face.
var _supply_centre: Vector3i
## The cell the recipe is previewed in, or [constant CellPicker.NO_CELL].
var _cell := CellPicker.NO_CELL
## Quarter turns set with [method turn], or -1 to face the supply area.
var _turns := -1


## Creates the tool.
##
## [param grid]: The block grid.
## [param camera]: The camera the clicks are seen through.
## [param supply_centre]: Centre cell of the supply area's top layer.
func _init(grid: BlockGrid, camera: Camera3D, supply_centre: Vector3i) -> void:
	_grid = grid
	_camera = camera
	_supply_centre = supply_centre


## Chooses a recipe and ends the preview of the last one.
##
## [param chosen_recipe]: The recipe, or null to turn the tool off.
func choose(chosen_recipe: Recipe) -> void:
	if recipe != null:
		var no_cells: Array[Vector3i] = []
		preview_changed.emit(no_cells, BlockGrid.ORDER_NONE, BlockType.EMPTY)
	recipe = chosen_recipe
	_cell = CellPicker.NO_CELL
	_turns = -1


## Turns the recipe a quarter and keeps it that way.
func turn() -> void:
	_turns = (_current_turns() + 1) % 4
	_show_recipe()


## Shows the chosen recipe in the cell under the pointer, or nothing when the
## pointer is on none.
##
## [param screen_point]: The pointer, in viewport pixels.
func preview(screen_point: Vector2) -> void:
	var pointed_cell := CellPicker.pick_order_cell(_grid, _camera, screen_point, false)
	if pointed_cell == _cell:
		return
	_cell = pointed_cell
	_show_recipe()


## Orders the recipe built in the cell under the pointer.
##
## [param screen_point]: The pointer, in viewport pixels.
func order(screen_point: Vector2) -> void:
	preview(screen_point)
	Recipe.order(_grid, _placed_recipe(), Orders.PLAYER_PRIORITY)
	orders_changed.emit()


## Emits the empty cells the chosen recipe would fill where it is previewed.
func _show_recipe() -> void:
	var cells: Array[Vector3i] = []
	var placed_blocks := _placed_recipe()
	for cell in placed_blocks:
		if _grid.contains(cell) and _grid.get_block(cell) == BlockType.EMPTY:
			cells.append(cell)
	# A recipe is made of one block type so far, so one colour shows it.
	preview_changed.emit(cells, BlockGrid.ORDER_BUILD, recipe.blocks.values()[0])


## Quarter turns of the chosen recipe: those set with [method turn], else those that turn its
## front toward the supply area.
##
## Returns: The turns, 0 to 3.
func _current_turns() -> int:
	if _turns >= 0:
		return _turns
	return 0 if _cell == CellPicker.NO_CELL else Recipe.turns_toward(_cell, _supply_centre)


## The chosen recipe placed and turned where it is previewed.
##
## Returns: Cell to block type; empty when it is previewed nowhere.
func _placed_recipe() -> Dictionary[Vector3i, int]:
	if _cell == CellPicker.NO_CELL:
		return {}
	return recipe.placed_at(_cell, _current_turns())
