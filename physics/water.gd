## Water: amounts of water per cell, flowing by pressure.
##
## Each cell holds an amount of water in units, UNITS_PER_BLOCK to a full
## block. Water is slightly compressible, and its pressure follows from the
## amount in the cell alone:
##
##   p = min(a, UNITS_PER_BLOCK) + COMPRESSION_PRESSURE * max(a - UNITS_PER_BLOCK, 0)
##
## Every cell keeps a flow f toward each of its six neighbours, in units per
## tick, and each tick updates it as
##
##   f = (1 - FRICTION_SHARE) * f + PUSH_SHARE * (p - p_n - UNITS_PER_BLOCK * dz) / (k + k_n)
##
## where dz is +1 toward the cell above and -1 toward the cell below, so a
## block's weight pushes water down, and k is the pressure added per unit in a
## cell: 1 up to a full block, COMPRESSION_PRESSURE beyond it. The last factor
## is the amount that would even out the two pressures. Air has pressure 0. Flows below MIN_FLOW
## become 0, flows are at most MAX_FLOW, and they are scaled down so that a
## cell sends no more than it holds. Each flow then moves that many units;
## water flowing off the map is lost.
class_name Water
extends RefCounted

## Units of water in a full block.
const UNITS_PER_BLOCK := 100
## Pressure added per unit pressed into a cell beyond a full block. 10 gives
## 10 extra units under a block of water.
const COMPRESSION_PRESSURE := 10.0
## Share of the pressure difference added to a flow per tick.
const PUSH_SHARE := 0.25
## Share of each flow lost to friction per tick.
const FRICTION_SHARE := 0.05
## Units a source adds to its cell per tick.
const SOURCE_RATE := 10.0
## Pressure at which a source stops adding water. Water flowing away keeps the
## pressure at the source low while it fills, so 330 fills a closed 5 x 5
## pool about 4 blocks deep, where the bottom pressure is 400.
const SOURCE_MAX_PRESSURE := 330.0
## Below this a cell counts as dry.
const MIN_AMOUNT := 0.01
## Below this a flow does not happen.
const MIN_FLOW := 0.01
## Units a cell needs to be drawn as water.
const VISIBLE_AMOUNT := 1.0
## Largest flow through one face, in units per tick.
const MAX_FLOW := 12.5

## The six neighbour directions, in the order of each cell's flows.
const _DIRECTIONS: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1),
]

var _grid: BlockGrid
## Cell to units, wet cells only.
var _amounts := {}
## Cell to its six flows, one per [constant _DIRECTIONS] entry.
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


## Pressure in a cell: its water up to a full block, plus
## [constant COMPRESSION_PRESSURE] for each unit beyond that.
##
## [param cell]: The cell.
##
## Returns: Pressure in units, 0 for a dry cell.
func pressure(cell: Vector3i) -> float:
	var units := amount(cell)
	return minf(units, UNITS_PER_BLOCK) + COMPRESSION_PRESSURE * maxf(units - UNITS_PER_BLOCK, 0.0)


## Pressure one more unit of water adds to a cell: 1 up to a full block,
## [constant COMPRESSION_PRESSURE] beyond it.
##
## [param cell]: The cell.
##
## Returns: Pressure per unit.
func _pressure_per_unit(cell: Vector3i) -> float:
	return COMPRESSION_PRESSURE if amount(cell) >= UNITS_PER_BLOCK else 1.0


## Flow out of a cell, as of the last tick.
##
## [param cell]: The cell.
## [param direction]: One of the six unit directions.
##
## Returns: Units per tick, 0 for a dry cell.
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


## Advances one tick: sources, then flows.
func tick() -> void:
	for source in _sources:
		var room := SOURCE_MAX_PRESSURE - pressure(source)
		if room > 0.0:
			add(source, minf(SOURCE_RATE, room))
	_flow()


## Whether water or air can be in a cell: a cell that holds water, or a cell
## off the side or top of the map, where water flows out. Below the map is
## closed.
##
## [param cell]: The cell.
##
## Returns: True if the cell is open.
func _is_open(cell: Vector3i) -> bool:
	if _grid.contains(cell):
		return holds_water(cell)
	return cell.z >= 0


## Updates the flows and moves the water. All flows are applied at once.
func _flow() -> void:
	# Only wet cells keep flows; a cell that went dry loses its momentum.
	var new_flows := {}
	for cell in _amounts:
		new_flows[cell] = _update_flows(cell)
	_flows = new_flows
	for cell in _flows:
		var flows: PackedFloat32Array = _flows[cell]
		for i in _DIRECTIONS.size():
			if flows[i] < MIN_FLOW:
				continue
			var target: Vector3i = cell + _DIRECTIONS[i]
			_amounts[cell] = amount(cell) - flows[i]
			# Water flowing off the map is lost.
			if _grid.contains(target):
				_amounts[target] = amount(target) + flows[i]
	for cell in _amounts.keys():
		if _amounts[cell] < MIN_AMOUNT:
			_amounts.erase(cell)


## Sets a cell's water, dropping the cell when it is dry.
##
## [param cell]: The cell.
## [param units]: New amount.
func _set_amount(cell: Vector3i, units: float) -> void:
	if units >= MIN_AMOUNT:
		_amounts[cell] = units
	else:
		_amounts.erase(cell)


## New flows of a cell toward each open neighbour:
## f = (1 - FRICTION_SHARE) * f + PUSH_SHARE * (p - p_n - UNITS_PER_BLOCK * dz) / (k + k_n),
## clamped to 0..MAX_FLOW and scaled down to what the cell holds.
##
## [param cell]: A wet cell.
##
## Returns: Six flows, one per [constant _DIRECTIONS] entry.
func _update_flows(cell: Vector3i) -> PackedFloat32Array:
	var amount_water: float = _amounts[cell]
	var old_flows: PackedFloat32Array = _flows.get(cell, PackedFloat32Array([0, 0, 0, 0, 0, 0]))
	var flows := PackedFloat32Array([0, 0, 0, 0, 0, 0])
	var total_flow := 0.0
	for i in _DIRECTIONS.size():
		var target := cell + _DIRECTIONS[i]
		if not _is_open(target):
			continue
		var kept_flow := old_flows[i] * (1.0 - FRICTION_SHARE)
		var weight := UNITS_PER_BLOCK * _DIRECTIONS[i].z
		var pressure_difference := pressure(cell) - pressure(target) - weight
		var evening_amount := pressure_difference / (_pressure_per_unit(cell) + _pressure_per_unit(target))
		var new_flow := kept_flow + PUSH_SHARE * evening_amount
		flows[i] = minf(new_flow, MAX_FLOW) if new_flow >= MIN_FLOW else 0.0
		total_flow += flows[i]
	if total_flow > amount_water:
		for i in flows.size():
			flows[i] = flows[i] * amount_water / total_flow
	return flows
