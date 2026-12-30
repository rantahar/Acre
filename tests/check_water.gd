## Water check: small scenes where the water's end state is known.
##
## Checks that water is conserved and levels out in a closed box, falls one
## cell per tick, fills a closed box from a source to SOURCE_MAX_PRESSURE,
## levels out in both shafts of a U-tube, flows steadily in an open channel
## without overtopping, moves up as a column when a block is placed in it, and
## stays in the river bed on generated maps. Exits with code 1 if any check fails.
##   godot --headless --path . --script res://tests/check_water.gd
extends SceneTree

## Generated map seeds for the river check.
const RIVER_SEEDS: Array[int] = [1, 3]

var _failures := 0


## Runs every check and quits with the exit code.
func _init() -> void:
	_check_settle()
	_check_fall()
	_check_source_box()
	_check_u_tube()
	_check_channel()
	_check_displace_up()
	for map_seed in RIVER_SEEDS:
		_check_river(map_seed)
	print("water: %s" % ("all checks passed" if _failures == 0 else "%d checks failed" % _failures))
	quit(1 if _failures > 0 else 0)


## Prints the result of a check and counts a failure.
##
## [param ok]: Whether the check passed.
## [param what]: What was checked.
func _expect(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failures += 1


## A solid grid with a box hollowed out.
##
## [param size]: Grid size.
## [param low]: Lowest corner of the hollow box.
## [param high]: Highest corner of the hollow box, exclusive.
##
## Returns: The new grid.
func _hollow(size: Vector3i, low: Vector3i, high: Vector3i) -> BlockGrid:
	var grid := BlockGrid.create(size)
	grid.fill_box(Vector3i.ZERO, size, BlockType.GRAY)
	grid.fill_box(low, high, BlockType.EMPTY)
	return grid


## Units of water in all cells.
##
## [param water]: The water.
##
## Returns: Total units.
func _total(water: Water) -> float:
	var total := 0.0
	for cell in water.wet_cells():
		total += water.get_amount(cell)
	return total


## Water in a column from z = 1 up to below a height.
##
## [param water]: The water.
## [param x]: Column x.
## [param y]: Column y.
## [param height]: The z the count stops below.
##
## Returns: Water in blocks.
func _depth(water: Water, x: int, y: int, height: int) -> float:
	var units := 0.0
	for z in range(1, height):
		units += water.get_amount(Vector3i(x, y, z))
	return units / Water.UNITS_PER_BLOCK


## 10 blocks of water in a corner of a closed 5 x 5 box settle to a nearly
## still, even layer of 0.4 blocks, with no water lost. A tiny flow may remain.
func _check_settle() -> void:
	var grid := _hollow(Vector3i(7, 7, 6), Vector3i(1, 1, 1), Vector3i(6, 6, 6))
	var water := grid.get_water()
	water.add(Vector3i(1, 1, 1), 10 * Water.UNITS_PER_BLOCK)
	for t in 500:
		water.tick()
	var before := {}
	for cell in water.wet_cells():
		before[cell] = water.get_amount(cell)
	water.tick()
	var changed := 0
	for cell in before:
		if absf(water.get_amount(cell) - before[cell]) > 1.0:
			changed += 1
	var spread := 0.0
	for x in range(1, 6):
		for y in range(1, 6):
			spread = maxf(spread, absf(water.get_amount(Vector3i(x, y, 1)) - 40.0))
	_expect(absf(_total(water) - 1000.0) < 0.01, "settle: water conserved (%.2f of 1000 units)" % _total(water))
	_expect(spread < 0.5, "settle: floor level within 0.5 units of 40 (off by %.2f)" % spread)
	_expect(changed == 0, "settle: nearly still after 500 ticks (%d cells changing by over 1 unit)" % changed)


## A block of water 9 cells above the floor of a shaft falls at most one cell
## per tick and lands whole.
func _check_fall() -> void:
	var grid := _hollow(Vector3i(3, 3, 12), Vector3i(1, 1, 1), Vector3i(2, 2, 12))
	var water := grid.get_water()
	var start := 10
	water.add(Vector3i(1, 1, start), Water.UNITS_PER_BLOCK)
	var ok := true
	for t in range(1, 200):
		water.tick()
		var lowest := start
		for cell in water.wet_cells():
			lowest = mini(lowest, cell.z)
		if lowest < start - t:
			ok = false
			print("      tick %d: lowest water at z = %d, at most %d cells down" % [t, lowest, t])
	_expect(ok, "fall: water falls at most one cell per tick")
	_expect(absf(water.get_amount(Vector3i(1, 1, 1)) - Water.UNITS_PER_BLOCK) < 0.01,
		"fall: the whole block lands (%.2f units on the floor)" % water.get_amount(Vector3i(1, 1, 1)))


## Water poured into one shaft of a U-tube levels out at the same height in
## both shafts. The shafts are 1 wide and joined by a tunnel at the bottom
## under a solid ceiling.
func _check_u_tube() -> void:
	var grid := _hollow(Vector3i(9, 3, 12), Vector3i(1, 1, 1), Vector3i(8, 2, 2))
	grid.fill_box(Vector3i(1, 1, 1), Vector3i(2, 2, 12), BlockType.EMPTY)
	grid.fill_box(Vector3i(7, 1, 1), Vector3i(8, 2, 12), BlockType.EMPTY)
	var water := grid.get_water()
	for z in range(1, 11):
		water.add(Vector3i(1, 1, z), Water.UNITS_PER_BLOCK)
	for t in 1000:
		water.tick()
	var left := _depth(water, 1, 1, 12)
	var right := _depth(water, 7, 1, 12)
	_expect(absf(left - right) < 0.1, "u-tube: shafts level (left %.2f, right %.2f blocks)" % [left, right])

## A source in a closed 5 x 5 box fills it about 4 blocks deep with a flat
## surface. Each layer down holds 100 / Water.COMPRESSION_PRESSURE
## more units, so the box holds more than 100 blocks of water.
func _check_source_box() -> void:
	var grid := _hollow(Vector3i(7, 7, 10), Vector3i(1, 1, 1), Vector3i(6, 6, 9))
	grid.set_block(Vector3i(1, 1, 1), BlockType.SOURCE)
	var water := grid.get_water()
	for t in 2000:
		water.tick()
	var extra_per_layer := Water.UNITS_PER_BLOCK / Water.COMPRESSION_PRESSURE
	var expected := 25 * (4 * Water.UNITS_PER_BLOCK + 6 * extra_per_layer) / Water.UNITS_PER_BLOCK
	var blocks := _total(water) / Water.UNITS_PER_BLOCK
	var lowest := INF
	var highest := 0.0
	for x in range(1, 6):
		for y in range(1, 6):
			lowest = minf(lowest, _depth(water, x, y, 9))
			highest = maxf(highest, _depth(water, x, y, 9))
	_expect(absf(blocks - expected) < 0.05 * expected, "source box: filled to %.1f of %.1f blocks" % [blocks, expected])
	_expect(highest - lowest < 0.5, "source box: column depths %.2f to %.2f blocks" % [lowest, highest])


## A source at the closed end of a channel (3 wide, banks 2 high, open to the
## map edge) reaches a steady flow with no water over the banks.
func _check_channel() -> void:
	var grid := BlockGrid.create(Vector3i(40, 5, 6))
	grid.fill_box(Vector3i(0, 0, 0), Vector3i(40, 5, 1), BlockType.GRAY)
	grid.fill_box(Vector3i(0, 0, 1), Vector3i(40, 1, 3), BlockType.GRAY)
	grid.fill_box(Vector3i(0, 4, 1), Vector3i(40, 5, 3), BlockType.GRAY)
	grid.fill_box(Vector3i(0, 1, 1), Vector3i(1, 4, 3), BlockType.GRAY)
	grid.set_block(Vector3i(1, 2, 1), BlockType.SOURCE)
	var water := grid.get_water()
	for t in 1200:
		water.tick()
	var held_before := _total(water)
	for t in 400:
		water.tick()
	var over_banks := 0.0
	for cell in water.wet_cells():
		if cell.z >= 3:
			over_banks += water.get_amount(cell)
	var change := (_total(water) - held_before) / Water.UNITS_PER_BLOCK
	_expect(absf(change) < 0.5, "channel: steady (held water changed %+.2f blocks in 400 ticks)" % change)
	_expect(over_banks < 0.1 * Water.UNITS_PER_BLOCK, "channel: %.2f blocks above the banks" % (over_banks / Water.UNITS_PER_BLOCK))


## Placing a block in a closed shaft of water moves each cell's water up by
## one cell, up to the first dry cell; under a block the top cell keeps the
## extra water; a block right above the cell loses it.
func _check_displace_up() -> void:
	var grid := _hollow(Vector3i(3, 3, 6), Vector3i(1, 1, 1), Vector3i(2, 2, 5))
	var water := grid.get_water()
	var shaft: Array[Vector3i] = [Vector3i(1, 1, 1), Vector3i(1, 1, 2), Vector3i(1, 1, 3), Vector3i(1, 1, 4)]
	water.add(shaft[0], 100.0)
	water.add(shaft[1], 60.0)
	var lost_units := BlockType.place(grid, water, shaft[0], BlockType.GRAY)
	var moved := [water.get_amount(shaft[1]), water.get_amount(shaft[2]), water.get_amount(shaft[3])]
	_expect(lost_units == 0.0 and moved == [100.0, 60.0, 0.0], "displace up: column moves up one cell (%s)" % [moved])
	water.add(shaft[3], 30.0)
	BlockType.place(grid, water, shaft[1], BlockType.GRAY)
	moved = [water.get_amount(shaft[2]), water.get_amount(shaft[3])]
	_expect(moved == [100.0, 90.0], "displace up: top cell under a block keeps the extra (%s)" % [moved])
	lost_units = BlockType.place(grid, water, shaft[3], BlockType.GRAY)
	_expect(lost_units == 90.0 and water.get_amount(shaft[3]) == 0.0, "displace up: lost under a block right above (%.1f lost)" % lost_units)


## On a generated map the river's water stays in the bed and leaves the map
## only where the bed meets the edge.
##
## [param map_seed]: Map seed.
func _check_river(map_seed: int) -> void:
	var generator := TerrainGenerator.new()
	generator.map_seed = map_seed
	var grid := generator.generate()
	var water := grid.get_water()
	var bed := {}
	for column in generator._river_bed:
		bed[column] = true
	for t in 2400:
		water.tick()
	var outside := 0
	var off_bed_edge := 0
	for cell in water.wet_cells():
		var column := Vector2i(cell.x, cell.y)
		if water.is_visible(cell) and not bed.has(column):
			outside += 1
		var on_edge: bool = cell.x == 0 or cell.y == 0 or cell.x == grid.size.x - 1 or cell.y == grid.size.y - 1
		if on_edge and not bed.has(column):
			off_bed_edge += 1
	_expect(outside == 0, "river seed %d: %d visible water cells outside the bed" % [map_seed, outside])
	_expect(off_bed_edge == 0, "river seed %d: %d wet edge cells outside the bed" % [map_seed, off_bed_edge])
