## Water: amounts of water per cell, flowing by hydraulic head.
##
## Water is counted in units, UNITS_PER_BLOCK to a block of water, as
## floating point numbers. Less than MIN_AMOUNT in a cell counts as dry, and a
## flow below MIN_FLOW stops, so still water comes to rest. A cell holds at
## most MAX_UNITS units, and solid blocks hold none. Sources hold water too:
## each adds SOURCE_RATE units to its own cell every tick, but never raises the pressure there above SOURCE_MAX_PRESSURE,
## so a closed basin fills to a fixed depth.
##
## Vertical movement follows the compressible cellular automaton of W-Shade
## ("Simple Fluid Simulation with Cellular Automata"): it has no momentum, so
## nothing is thrown upward. A cell under another full one may hold
## COMPRESSION more units than it, so a deep column is a little denser at the
## bottom. Each tick:
## 1. Water falls: going up from the bottom, each cell moves into the cell
##    below what that cell can still take (filled, then compressed), at most
##    MAX_VERTICAL units. Falling water so drops about a block per tick.
## 2. Water flows sideways (below).
## 3. Overfull water rises: going down from the top, each cell holding more
##    than its share of the water it and the cell above hold together moves
##    the extra up, at most MAX_VERTICAL units. Water pushed sideways into the
##    bottom of a full column so rises in it.
##
## Sideways movement follows the virtual pipe model (Mei et al. 2007), layer
## by layer. The head of a cell is its height plus the pressure on it:
## z * UNITS_PER_BLOCK plus the units in the cell and in the unbroken run of
## water cells above it. With stacked water every wet cell of a column has
## about the head of the column's water surface. Every cell keeps a flow
## (momentum) toward each of its four side neighbours, in units per tick. In
## the sideways step, all at once:
## 1. Friction takes FRICTION_SHARE of each flow.
## 2. The head difference to the neighbour, times PUSH_SHARE and divided by
##    the number of wet cells in the cell's stack, is added; so two columns
##    exchange the same total however deep they are, as in a 2D model. A
##    negative difference slows the flow; flows never go below zero, and
##    flows below MIN_FLOW become zero.
## 3. Flows into solid blocks are zero.
## 4. Each flow is at most MAX_FLOW. If a cell's flows add up to more than it
##    holds, they are scaled down to what it holds; if the flows into a cell
##    add up to more than its room (MAX_UNITS less what it holds, plus what
##    it sends out), they are scaled down to that room. The scaled flows are
##    the momentum kept for the next tick.
## 5. Each flow moves that many units. Water flowing off the map is lost.
## Still water in a connected body has the same surface height everywhere,
## so it stays still.
class_name Water
extends RefCounted

## Units of water that make one block of water.
const UNITS_PER_BLOCK := 100
## Share of the head difference a push adds to a flow per tick.
const PUSH_SHARE := 0.125
## Share of each flow that friction takes per tick.
const FRICTION_SHARE := 0.02
## Units each source adds to its own cell per tick.
const SOURCE_RATE := 10.0
## Pressure (units in the source cell and the water above it) at which a
## source stops adding water: 4 blocks.
const SOURCE_MAX_PRESSURE := 4.0 * UNITS_PER_BLOCK
## Units below which a cell counts as dry and its water is dropped.
const MIN_AMOUNT := 0.01
## Units per tick below which a flow stops.
const MIN_FLOW := 0.01
## Units a cell must hold to be drawn as water.
const VISIBLE_AMOUNT := 1.0
## Units a cell may hold beyond the cell above it (0.02 blocks per level).
const COMPRESSION := 2.0
## Largest number of units that moves up or down out of a cell per tick.
const MAX_VERTICAL := float(UNITS_PER_BLOCK)
## Most units a cell can hold: water flows into a cell only while there is
## room, and what is pressed in beyond a full block rises.
const MAX_UNITS := 110.0
## Largest sideways flow through one face, in units per tick (caps momentum).
const MAX_FLOW := 50.0

const _DIRECTIONS: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0),
]

var _grid: BlockGrid
var _amounts := {}  # cell -> units, only cells holding water
var _flows := {}  # cell -> PackedFloat32Array of flows, one per _DIRECTIONS entry
var _sources: Array[Vector3i] = []


## Args:
##   grid: The static world. Its SOURCE blocks become water sources.
func _init(grid: BlockGrid) -> void:
	_grid = grid
	for z in grid.size.z:
		for y in grid.size.y:
			for x in grid.size.x:
				if grid.get_block(Vector3i(x, y, z)) == BlockType.SOURCE:
					_sources.append(Vector3i(x, y, z))


## Water units in a cell.
func amount(cell: Vector3i) -> float:
	return _amounts.get(cell, 0.0)


## Flow out of a cell toward a side neighbour (`direction` a unit step), in
## units per tick. Vertical movement keeps no flow, so it is always 0.
func flow(cell: Vector3i, direction: Vector3i) -> float:
	var flows: PackedFloat32Array = _flows.get(cell, PackedFloat32Array())
	var i := _DIRECTIONS.find(direction)
	return flows[i] if i >= 0 and i < flows.size() else 0.0


## Adds water units to a cell that can hold water.
func add(cell: Vector3i, units: float) -> void:
	if holds_water(cell):
		_amounts[cell] = amount(cell) + units


## Removes up to `units` from a cell and returns how many were removed.
func take(cell: Vector3i, units: float) -> float:
	var taken := minf(units, amount(cell))
	_set_amount(cell, amount(cell) - taken)
	return taken


## Cells holding at least MIN_AMOUNT units.
func wet_cells() -> Array:
	return _amounts.keys()


## Cells holding at least VISIBLE_AMOUNT units, the ones drawn as water.
func visible_cells() -> Array:
	return _amounts.keys().filter(
		func(cell: Vector3i) -> bool: return _amounts[cell] >= VISIBLE_AMOUNT
	)


## Whether a cell can hold water: inside the grid and empty or a source.
func holds_water(cell: Vector3i) -> bool:
	if not _grid.contains(cell):
		return false
	var type := _grid.get_block(cell)
	return type == BlockType.EMPTY or type == BlockType.SOURCE


## Advances the water by one tick.
func tick() -> void:
	for source in _sources:
		var room := SOURCE_MAX_PRESSURE - _column_pressure(source)
		if room > 0.0:
			add(source, minf(SOURCE_RATE, minf(room, MAX_UNITS - amount(source))))
	_fall()
	_flow_sideways()
	_rise()


## Moves water sideways by the pipe model (see the file comment).
func _flow_sideways() -> void:
	var pressure := _pressures()
	var stacks := _stack_sizes()
	var new_flows := {}
	for cell in _amounts:
		new_flows[cell] = _update_flows(cell, pressure, stacks[cell])
	_flows = new_flows
	_limit_inflows()
	var change := {}  # cell -> change in units
	for cell in _flows:
		var flows: PackedFloat32Array = _flows[cell]
		for i in _DIRECTIONS.size():
			if flows[i] == 0.0:
				continue
			var target: Vector3i = cell + _DIRECTIONS[i]
			change[cell] = change.get(cell, 0.0) - flows[i]
			if _grid.contains(target):
				change[target] = change.get(target, 0.0) + flows[i]
	for cell in change:
		_set_amount(cell, amount(cell) + change[cell])


## Scales down the flows into every cell that would receive more than it has
## room for: MAX_UNITS less what it holds, plus what it sends out.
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


## Lets water fall into the cell below, from the bottom cells up.
func _fall() -> void:
	var cells := _amounts.keys()
	cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z < b.z)
	for cell in cells:
		var below: Vector3i = cell - Vector3i(0, 0, 1)
		if not holds_water(below):
			continue
		var units := amount(cell)
		var units_below := amount(below)
		var limit := minf(minf(units, MAX_VERTICAL), MAX_UNITS - units_below)
		var moved := clampf(_bottom_share(units + units_below) - units_below, 0.0, maxf(limit, 0.0))
		_set_amount(cell, units - moved)
		_set_amount(below, units_below + moved)


## Lets overfull water rise into the cell above, from the top cells down.
func _rise() -> void:
	var cells := _amounts.keys()
	cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z > b.z)
	for cell in cells:
		var above: Vector3i = cell + Vector3i(0, 0, 1)
		if not holds_water(above):
			continue
		var units := amount(cell)
		var units_above := amount(above)
		var moved := clampf(units - _bottom_share(units + units_above), 0.0, MAX_VERTICAL)
		_set_amount(cell, units - moved)
		_set_amount(above, units_above + moved)


## How much of `total` units shared by two stacked cells the lower one holds
## at rest: all of it up to a full block, then a block and the compression
## share of the rest, then half of it plus COMPRESSION / 2 (W-Shade).
func _bottom_share(total: float) -> float:
	if total <= UNITS_PER_BLOCK:
		return total
	if total < 2 * UNITS_PER_BLOCK + COMPRESSION:
		return (UNITS_PER_BLOCK * UNITS_PER_BLOCK + total * COMPRESSION) / (UNITS_PER_BLOCK + COMPRESSION)
	return (total + COMPRESSION) / 2


## Sets a cell's units, dropping the cell when it is dry.
func _set_amount(cell: Vector3i, units: float) -> void:
	if units >= MIN_AMOUNT:
		_amounts[cell] = units
	else:
		_amounts.erase(cell)


## Pressure in every wet cell: its units plus those of the unbroken run of
## water cells above it.
func _pressures() -> Dictionary:
	var pressure := {}
	var cells := _amounts.keys()
	cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z > b.z)
	for cell in cells:
		pressure[cell] = _amounts[cell] + pressure.get(cell + Vector3i(0, 0, 1), 0.0)
	return pressure


## Number of cells in the unbroken vertical run of wet cells that holds each
## wet cell.
func _stack_sizes() -> Dictionary:
	var above := {}
	var cells := _amounts.keys()
	cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z > b.z)
	for cell in cells:
		above[cell] = 1 + above.get(cell + Vector3i(0, 0, 1), 0)
	var sizes := {}
	cells.reverse()
	for cell in cells:
		var below: Vector3i = cell - Vector3i(0, 0, 1)
		sizes[cell] = sizes[below] if sizes.has(below) else above[cell]
	return sizes


## Pressure in one cell: its units plus those of the unbroken run of water
## cells above it.
func _column_pressure(cell: Vector3i) -> float:
	var total := 0.0
	while _amounts.has(cell):
		total += _amounts[cell]
		cell += Vector3i(0, 0, 1)
	return total


## Head of a cell: height plus pressure, in units.
func _head(cell: Vector3i, pressure: Dictionary) -> float:
	return cell.z * UNITS_PER_BLOCK + pressure.get(cell, 0.0)


## A cell's flows for this tick: old flows after friction, plus the push from
## the head difference shared over the `stack` wet cells of its column,
## scaled down to what the cell may send.
func _update_flows(cell: Vector3i, pressure: Dictionary, stack: int) -> PackedFloat32Array:
	var units: float = _amounts[cell]
	var old: PackedFloat32Array = _flows.get(cell, PackedFloat32Array([0, 0, 0, 0]))
	var head := _head(cell, pressure)
	var flows := PackedFloat32Array([0, 0, 0, 0])
	var total := 0.0
	for i in _DIRECTIONS.size():
		var target := cell + _DIRECTIONS[i]
		if _grid.contains(target) and not holds_water(target):
			continue
		var kept := old[i] * (1.0 - FRICTION_SHARE)
		var new_flow := kept + PUSH_SHARE * (head - _head(target, pressure)) / stack
		flows[i] = minf(new_flow, MAX_FLOW) if new_flow >= MIN_FLOW else 0.0
		total += flows[i]
	if total > units:
		for i in flows.size():
			flows[i] = flows[i] * units / total
	return flows
