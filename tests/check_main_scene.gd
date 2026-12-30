## Main scene check: the modules' nodes are there and connected.
##
## Run headless:
##   godot --headless --path . --script res://tests/check_main_scene.gd
## Exits with code 1 if any check fails.
extends SceneTree

var _failed := false


## Starts the main scene and checks it after its first frames.
func _init() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var names := main.get_children().map(func(child: Node) -> String: return child.name)
	_expect(names == ["WorldEnvironment", "Sun", "World", "Stewards", "MapRenderer", "UI"], "nodes %s" % [names])
	var stewards: Node = main.get_node("Stewards")
	_expect(stewards.get_child_count() == 1, "%d steward node" % stewards.get_child_count())
	_check_connections(main)
	print("main scene: %s" % ("FAILED" if _failed else "all checks passed"))
	quit(1 if _failed else 0)


## A steward's block change redraws the blocks, the player's orders the orders,
## and a preview is drawn.
##
## [param main]: The main scene.
func _check_connections(main: Node) -> void:
	var grid: BlockGrid = main.get_node("World").grid
	var blocks: BlockRenderer = main.get_node("MapRenderer/Blocks")
	var orders: OrderRenderer = main.get_node("MapRenderer/Orders")
	var preview: OrderRenderer = main.get_node("MapRenderer/Preview")
	var top := grid.size - Vector3i.ONE
	grid.set_block(top, BlockType.WHITE)
	main.get_node("Stewards").get_child(0).blocks_changed.emit()
	_expect(blocks.drawn_blocks().get(top) == BlockType.WHITE, "a steward's block is drawn")
	grid.set_order(top, BlockGrid.ORDER_REMOVE, 0, Orders.PLAYER_PRIORITY)
	var tools: OrderTools = main.get_node("UI/Overlay").get_child(0)
	tools.orders_changed.emit()
	_expect(orders.multimesh.instance_count == grid.find_orders().size() and orders.multimesh.instance_count > 0, "%d orders drawn" % orders.multimesh.instance_count)
	var cells: Array[Vector3i] = [top, top - Vector3i(1, 0, 0)]
	tools.preview_changed.emit(cells, BlockGrid.ORDER_BUILD, BlockType.WHITE)
	_expect(preview.multimesh.instance_count == 2, "%d preview boxes drawn" % preview.multimesh.instance_count)


## Prints a check's result and remembers a failure.
##
## [param is_ok]: Whether the check passed.
## [param message]: What was checked.
func _expect(is_ok: bool, message: String) -> void:
	print("%s  %s" % ["ok  " if is_ok else "FAIL", message])
	_failed = _failed or not is_ok
