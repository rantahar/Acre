## Water: amounts of water per cell, flowing by pressure.
##
## Each cell holds an amount of water in units, UNITS_PER_BLOCK to a full
## block. Water moves sideways by the virtual pipe model (Mei et al. 2007):
## every cell keeps a flow f toward each of its four side neighbours, in units
## per tick, and each tick updates it as
##
##   f = (1 - FRICTION_SHARE) * f + PUSH_SHARE * (p - p_n)
##
## where p and p_n are the pressures of the cell and of the neighbour on the
## same layer. The pressure of a cell is the water in it and in the unbroken
## run of water cells above it, so a pressure difference on one layer is a
## difference in surface height. Flows below MIN_FLOW become 0, flows are at
## most MAX_FLOW, and they are scaled down so that a cell sends no more than it
## holds and receives no more than it has room for (MAX_UNITS). Each flow then
## moves that many units; water flowing off the map is lost.
##
## Vertically, water keeps no momentum: it falls into the cell below until that
## cell holds a full block, and water beyond a full block rises into the cell
## above, at most one cell per tick either way.
class_name Water
extends RefCounted

## Units of water in a full block.
const UNITS_PER_BLOCK := 100
## Share of the pressure difference added to a flow per tick.
const PUSH_SHARE := 0.125
## Share of each flow lost to friction per tick.
const FRICTION_SHARE := 0.02
## Units a source adds to its cell per tick.
const SOURCE_RATE := 10.0
## Pressure at which a source stops adding water.
const SOURCE_MAX_PRESSURE := 4.0 * UNITS_PER_BLOCK
## Below this a cell counts as dry.
const MIN_AMOUNT := 0.01
## Below this a flow stops.
const MIN_FLOW := 0.01
## Units a cell needs to be drawn as water.
const VISIBLE_AMOUNT := 1.0
## Most units a cell can hold. The extra over a full block rises.
const MAX_UNITS := 110.0
## Largest flow through one face, in units per tick.
const MAX_FLOW := PUSH_SHARE * UNITS_PER_BLOCK

## Sideways directions, in the order of each cell's flows.
const _DIRECTIONS: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0),
]

var _grid: BlockGrid
## Cell to units, wet cells only.
var _amounts := {}
## Cell to its four flows, one per [constant _DIRECTIONS] entry.
var _flows := {}
var _sources: Array[Vector3i] = []


## Creates the water for a grid. The grid's SOURCE blocks become sources.
##
## [param grid]: The world.
func _init(grid: BlockGrid) -> void:
	_grid = grid
	for z in grid.size.z:
		for y in grid.size.y:
			for x in grid.size.x:
				if grid.get_block(Vector3i(x, y, z)) == BlockType.SOURCE:
					_sources.append(Vector3i(x, y, z))


## Water in a cell.
##
## [param cell]: The cell.
##
## Returns: Units in the cell, 0 if dry.
func amount(cell: Vector3i) -> float:
	return _amounts.get(cell, 0.0)


## Sideways flow out of a cell, as of the last tick.
##
## [param cell]: The cell.
## [param direction]: One of [constant _DIRECTIONS].
##
## Returns: Units per tick, 0 for a dry cell or a vertical direction.
func flow(cell: Vector3i, direction: Vector3i) -> float:
	var flows: PackedFloat32Array = _flows.get(cell, PackedFloat32Array())
	var i := _DIRECTIONS.find(direction)
	return flows[i] if i >= 0 and i < flows.size() else 0.0


## Adds water to a cell, if it can hold water.
##
## [param cell]: The cell.
## [param units]: Units to add.
func add(cell: Vector3i, units: float) -> void:
	if holds_water(cell):
		_amounts[cell] = amount(cell) + units


## Removes water from a cell, at most what it holds.
##
## [param cell]: The cell.
## [param units]: Units to take.
##
## Returns: Units removed.
func take(cell: Vector3i, units: float) -> float:
	var taken := minf(units, amount(cell))
	_set_amount(cell, amount(cell) - taken)
	return taken


## Lists the cells that hold water.
##
## Returns: Cells holding at least [constant MIN_AMOUNT] units.
func wet_cells() -> Array:
	return _amounts.keys()


## Lists the cells that hold enough water to be drawn.
##
## Returns: Cells with at least [constant VISIBLE_AMOUNT] units.
func visible_cells() -> Array:
	return _amounts.keys().filter(
		func(cell: Vector3i) -> bool: return _amounts[cell] >= VISIBLE_AMOUNT
	)


## Whether a cell can hold water: inside the grid and empty or a source.
##
## [param cell]: The cell.
##
## Returns: True if water can be in the cell.
func holds_water(cell: Vector3i) -> bool:
	if not _grid.contains(cell):
		return false
	var type := _grid.get_block(cell)
	return type == BlockType.EMPTY or type == BlockType.SOURCE


## Advances one tick: sources, fall, sideways flow, rise.
func tick() -> void:
	for source in _sources:
		var room := SOURCE_MAX_PRESSURE - _column_pressure(source)
		if room > 0.0:
			add(source, minf(SOURCE_RATE, minf(room, MAX_UNITS - amount(source))))
	_fall()
	_flow_sideways()
	_rise()


## Updates the flows and moves the water sideways. All flows are applied at
## once.
func _flow_sideways() -> void:
	var pressure := _pressures()
	# Only wet cells keep flows; a cell that went dry loses its momentum.
	var new_flows := {}
	for cell in _amounts:
		new_flows[cell] = _update_flows(cell, pressure)
	_flows = new_flows
	_limit_inflows()
	for cell in _flows:
		var flows: PackedFloat32Array = _flows[cell]
		for i in _DIRECTIONS.size():
			if flows[i] == 0.0:
				continue
			var target: Vector3i = cell + _DIRECTIONS[i]
			_amounts[cell] = amount(cell) - flows[i]
			# Water flowing off the map is lost.
			if _grid.contains(target):
				_amounts[target] = amount(target) + flows[i]
	for cell in _amounts.keys():
		if _amounts[cell] < MIN_AMOUNT:
			_amounts.erase(cell)


## Scales down the flows into each cell to the room it has: [constant MAX_UNITS]
## less what it holds, plus what it sends out.
func _limit_inflows() -> void:
	var inflow := {}  # cell -> units flowing in
	for cell in _flows:
		var flows: PackedFloat32Array = _flows[cell]
		for i in _DIRECTIONS.size():
			if flows[i] > 0.0:
				var target: Vector3i = cell + _DIRECTIONS[i]
				inflow[target] = inflow.get(target, 0.0) + flows[i]
	var scale := {}  # cell -> share of its inflow it takes
	for target in inflow:
		if not _grid.contains(target):
			continue
		var outflow := 0.0
		for f in _flows.get(target, PackedFloat32Array()):
			outflow += f
		var room := maxf(MAX_UNITS - amount(target) + outflow, 0.0)
		if inflow[target] > room:
			scale[target] = room / inflow[target]
	if scale.is_empty():
		return
	for cell in _flows:
		var flows: PackedFloat32Array = _flows[cell]
		for i in _DIRECTIONS.size():
			var target: Vector3i = cell + _DIRECTIONS[i]
			if flows[i] > 0.0 and scale.has(target):
				flows[i] *= scale[target]
		_flows[cell] = flows


## Fills each cell below up to a full block. Going bottom up, water falls one
## cell per tick.
func _fall() -> void:
	var cells := _amounts.keys()
	cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z < b.z)
	for cell in cells:
		var below: Vector3i = cell - Vector3i(0, 0, 1)
		if not holds_water(below):
			continue
		var units := amount(cell)
		var units_below := amount(below)
		var moved := clampf(UNITS_PER_BLOCK - units_below, 0.0, units)
		if moved > 0.0:
			_set_amount(cell, units - moved)
			_set_amount(below, units_below + moved)


## Moves water beyond a full block into the cell above. Going top down, it
## rises one cell per tick.
func _rise() -> void:
	var cells := _amounts.keys()
	cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z > b.z)
	for cell in cells:
		var above: Vector3i = cell + Vector3i(0, 0, 1)
		if not holds_water(above):
			continue
		var units := amount(cell)
		var moved := units - UNITS_PER_BLOCK
		if moved > 0.0:
			_set_amount(cell, UNITS_PER_BLOCK)
			_set_amount(above, amount(above) + moved)


## Sets a cell's water, dropping the cell when it is dry.
##
## [param cell]: The cell.
## [param units]: New amount.
func _set_amount(cell: Vector3i, units: float) -> void:
	if units >= MIN_AMOUNT:
		_amounts[cell] = units
	else:
		_amounts.erase(cell)


## Computes the pressure of every wet cell: its units plus the water in the
## unbroken run of wet cells above it.
##
## Returns: Cell to pressure in units.
func _pressures() -> Dictionary:
	var pressure := {}
	var cells := _amounts.keys()
	cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z > b.z)
	for cell in cells:
		pressure[cell] = _amounts[cell] + pressure.get(cell + Vector3i(0, 0, 1), 0.0)
	return pressure


## Pressure of one cell: its units plus the water above it.
##
## [param cell]: The cell.
##
## Returns: Pressure in units.
func _column_pressure(cell: Vector3i) -> float:
	var total := 0.0
	while _amounts.has(cell):
		total += _amounts[cell]
		cell += Vector3i(0, 0, 1)
	return total


## New flows of a cell: f = (1 - FRICTION_SHARE) * f + PUSH_SHARE * (p - p_n)
## toward each neighbour, clamped to 0..MAX_FLOW and scaled down to what the
## cell holds.
##
## [param cell]: A wet cell.
## [param pressure]: From [method _pressures].
##
## Returns: Four flows, one per [constant _DIRECTIONS] entry.
func _update_flows(cell: Vector3i, pressure: Dictionary) -> PackedFloat32Array:
	var amount_water: float = _amounts[cell]
	var old_flows: PackedFloat32Array = _flows.get(cell, PackedFloat32Array([0, 0, 0, 0]))
	var flows := PackedFloat32Array([0, 0, 0, 0])
	var total_flow := 0.0
	for i in _DIRECTIONS.size():
		var target := cell + _DIRECTIONS[i]
		if _grid.contains(target) and not holds_water(target):
			continue
		var kept_flow := old_flows[i] * (1.0 - FRICTION_SHARE)
		var new_flow: float = kept_flow + PUSH_SHARE * (pressure[cell] - pressure.get(target, 0.0))
		flows[i] = minf(new_flow, MAX_FLOW) if new_flow >= MIN_FLOW else 0.0
		total_flow += flows[i]
	if total_flow > amount_water:
		for i in flows.size():
			flows[i] = flows[i] * amount_water / total_flow
	return flows
