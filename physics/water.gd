## Water: amounts of water per cell, flowing by hydraulic head.
##
## Water is counted in units, UNITS_PER_BLOCK to a block of water, as
## floating point numbers. Less than MIN_AMOUNT in a cell counts as dry, and a
## flow below MIN_FLOW stops, so still water comes to rest. A cell can hold any
## number of units; only water overlaps water, and solid blocks hold
## none. Sources hold water too: each adds SOURCE_RATE units to its own cell
## every tick, but never raises the pressure there above SOURCE_MAX_PRESSURE,
## so a closed basin fills to a fixed depth.
##
## Water stacks: at the end of every tick the water in each column settles
## to the bottom of every open stretch of the column, filling each cell to a
## full block before the next one up, so water above an empty cell falls into
## it at once. Only the top cell of a stretch is ever partly full; if a
## stretch closed above is full, its top cell holds the extra.
##
## Sideways movement follows the virtual pipe model (Mei et al. 2007), layer
## by layer. The head of a cell is its height plus the pressure on it:
## z * UNITS_PER_BLOCK plus the units in the cell and in the unbroken run of
## water cells above it. With stacked water every wet cell of a column has the
## head of the column's water surface. Every cell keeps a flow (momentum)
## toward each of its four side neighbours, in units per tick. Each tick, all
## at once from the state at the start of the tick:
## 1. Friction takes FRICTION_SHARE of each flow.
## 2. The head difference to the neighbour, times PUSH_SHARE, is added. A
##    negative difference slows the flow; flows never go below zero, and
##    flows below MIN_FLOW become zero.
## 3. Flows into solid blocks are zero.
## 4. If a cell's flows add up to more than it holds, they are scaled down
##    to what it holds. Momentum can carry a flow on toward more water, so
##    this keeps amounts from going negative.
## 5. Each flow moves that many units. Water flowing off the map is lost.
## 6. The water settles (above). Water pushed into the bottom of a full
##    column so rises in it, and still water in a connected body has the same
##    surface height everywhere, so it stays still.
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
## units per tick. Vertical flows are always 0: water settles instead.
func flow(cell: Vector3i, direction: Vector3i) -> float:
	var flows: PackedFloat32Array = _flows.get(cell, PackedFloat32Array())
	var i := _DIRECTIONS.find(direction)
	return flows[i] if i >= 0 and i < flows.size() else 0.0


## Adds water units to a cell that can hold water.
func add(cell: Vector3i, units: float) -> void:
	if holds_water(cell):
		_amounts[cell] = amount(cell) + units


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
			add(source, minf(SOURCE_RATE, room))
	var pressure := _pressures()
	var new_flows := {}
	for cell in _amounts:
		new_flows[cell] = _update_flows(cell, pressure)
	_flows = new_flows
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
		var units: float = amount(cell) + change[cell]
		if units >= MIN_AMOUNT:
			_amounts[cell] = units
		else:
			_amounts.erase(cell)
	_settle()


## Settles the water of every wet column to the bottom of each open stretch.
func _settle() -> void:
	var columns := {}
	for cell in _amounts:
		columns[Vector2i(cell.x, cell.y)] = true
	var settled := {}
	for column in columns:
		var stretch: Array[Vector3i] = []
		var units := 0.0
		for z in _grid.size.z + 1:
			var cell := Vector3i(column.x, column.y, z)
			if z < _grid.size.z and holds_water(cell):
				stretch.append(cell)
				units += _amounts.get(cell, 0.0)
				continue
			_fill_stretch(stretch, units, settled)
			stretch = []
			units = 0.0
	_amounts = settled


## Fills the cells of an open stretch from the bottom up with `units`, a full
## block each, the top cell taking what is left; writes them into `out`.
func _fill_stretch(stretch: Array[Vector3i], units: float, out: Dictionary) -> void:
	if units < MIN_AMOUNT:
		return
	for i in stretch.size():
		var share := units if i == stretch.size() - 1 else minf(units, UNITS_PER_BLOCK)
		if share < MIN_AMOUNT:
			out[stretch[i - 1]] += share
			return
		out[stretch[i]] = share
		units -= share
		if units <= 0.0:
			return


## Pressure in every wet cell: its units plus those of the unbroken run of
## water cells above it.
func _pressures() -> Dictionary:
	var pressure := {}
	var cells := _amounts.keys()
	cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z > b.z)
	for cell in cells:
		pressure[cell] = _amounts[cell] + pressure.get(cell + Vector3i(0, 0, 1), 0.0)
	return pressure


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
## the head difference, scaled down to what the cell may send.
func _update_flows(cell: Vector3i, pressure: Dictionary) -> PackedFloat32Array:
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
		var new_flow := kept + PUSH_SHARE * (head - _head(target, pressure))
		flows[i] = new_flow if new_flow >= MIN_FLOW else 0.0
		total += flows[i]
	if total > units:
		for i in flows.size():
			flows[i] = flows[i] * units / total
	return flows
