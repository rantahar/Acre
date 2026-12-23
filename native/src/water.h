// Water: amounts of water per cell, flowing by pressure.
//
// Each cell holds an amount of water in units, UNITS_PER_BLOCK to a full
// block. Water is slightly compressible, and its pressure follows from the
// amount a in the cell alone:
//
//   p = min(a, UNITS_PER_BLOCK) + COMPRESSION_PRESSURE * max(a - UNITS_PER_BLOCK, 0)
//
// Every cell keeps a flow f toward each of its six neighbours, in units per
// tick, and each tick updates it as
//
//   f = (1 - FRICTION_SHARE) * f + PUSH_SHARE * (p - p_n - UNITS_PER_BLOCK * dz) / (k + k_n)
//
// where dz is +1 toward the cell above and -1 toward the cell below, so a
// block's weight pushes water down, and k is the pressure added per unit in a
// cell: 1 up to a full block, COMPRESSION_PRESSURE beyond it. The last factor
// is the amount that would even out the two pressures. Air has pressure 0.
// Flows below MIN_FLOW become 0, flows are at most MAX_FLOW, and they are
// scaled down so that a cell sends no more than it holds. Each flow then
// moves that many units; water flowing off the map is lost.
//
// This file declares the Water class.
#pragma once

#include "block_grid.h"

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/typed_array.hpp>

#include <cstdint>
#include <vector>

namespace godot {

// The water of a block grid, exposed to GDScript as Water. Holds each cell's
// amount and six flows in arrays sized to the grid, and a list of the wet
// cells.
class Water : public RefCounted {
	GDCLASS(Water, RefCounted)

	// The grid the water flows in, or null once the grid is freed. Not owned:
	// the grid owns its water.
	BlockGrid *world = nullptr;
	// The grid's size, kept for indexing.
	Vector3i size;
	// Units of water per cell, x fastest, then y, then z.
	std::vector<double> amounts;
	// Six flows per cell, one per DIRECTIONS entry; 0 for cells without flows.
	// Single precision, as the flows were in the GDScript version.
	std::vector<float> flows;
	// Whether each cell is in wet_list.
	std::vector<uint8_t> wet_flags;
	// Indices of the cells holding water, in the order they became wet.
	std::vector<int64_t> wet_list;
	// Indices of the cells that got flows in the last tick.
	std::vector<int64_t> flow_list;
	// Indices of the source cells.
	std::vector<int64_t> sources;

	// Computes the position of a cell in `amounts` and `wet_flags`.
	//
	// [param cell]: A cell inside the grid.
	//
	// Returns: the index of the cell.
	int64_t index(Vector3i cell) const;
	// Checks whether a cell is inside the grid.
	//
	// [param cell]: The cell.
	//
	// Returns: true if the grid is still there and holds the cell.
	bool contains(Vector3i cell) const { return world != nullptr && world->contains(cell); }
	// Computes the cell at an index.
	//
	// [param cell_index]: An index into `amounts`.
	//
	// Returns: the cell.
	Vector3i cell_at(int64_t cell_index) const;
	// Computes the pressure of an amount of water:
	// min(a, UNITS_PER_BLOCK) + COMPRESSION_PRESSURE * max(a - UNITS_PER_BLOCK, 0).
	//
	// [param units]: Units of water in a cell.
	//
	// Returns: the pressure in units.
	static double pressure_of(double units);
	// Computes the pressure one more unit adds to an amount of water: 1 up to
	// a full block, COMPRESSION_PRESSURE beyond it.
	//
	// [param units]: Units of water in a cell.
	//
	// Returns: the pressure per unit.
	static double pressure_per_unit(double units);
	// Checks whether water or air can be in a cell: a cell that holds water,
	// or a cell off the side or top of the map, where water flows out. Below
	// the map is closed.
	//
	// [param cell]: The cell.
	//
	// Returns: true if the cell is open.
	bool is_open(Vector3i cell) const;
	// Sets a cell's water and marks it wet.
	//
	// [param cell_index]: Index of a cell inside the grid.
	// [param units]: New amount.
	void set_wet_amount(int64_t cell_index, double units);
	// Sets a cell's water, dropping the cell when it holds less than
	// MIN_AMOUNT.
	//
	// [param cell_index]: Index of a cell inside the grid.
	// [param units]: New amount.
	void set_amount(int64_t cell_index, double units);
	// Computes the new flows of a wet cell toward each open neighbour:
	// f = (1 - FRICTION_SHARE) * f + PUSH_SHARE * (p - p_n - UNITS_PER_BLOCK * dz) / (k + k_n),
	// clamped to 0..MAX_FLOW and scaled down to what the cell holds. Writes
	// them over the cell's flows.
	//
	// [param cell_index]: Index of a wet cell.
	void update_flows(int64_t cell_index);
	// Updates the flows of every wet cell and moves the water. All flows are
	// applied at once; cells left with less than MIN_AMOUNT become dry.
	void move_water();

protected:
	// Exposes the methods and constants to GDScript.
	//
	// Has no parameters and returns nothing.
	static void _bind_methods();

public:
	// Units of water in a full block.
	static constexpr int UNITS_PER_BLOCK = 100;
	// Pressure added per unit pressed into a cell beyond a full block. 10
	// gives 10 extra units under a block of water.
	static constexpr int COMPRESSION_PRESSURE = 10;
	// Units a cell needs to be drawn as water.
	static constexpr int VISIBLE_AMOUNT = 1;

	// Block type of a source block (BlockType.SOURCE in GDScript).
	static constexpr int SOURCE_BLOCK = 5;

	// Creates the water of a grid; called by BlockGrid::create only, which
	// owns the water.
	//
	// [param grid]: The grid the water flows in, still empty.
	//
	// Returns: the new water, with no water and no sources in it.
	static Ref<Water> create_for(BlockGrid *grid);
	// Makes a cell a source or stops it being one; called by the grid when a
	// cell becomes or stops being a source block.
	//
	// [param cell]: The cell, inside the grid.
	// [param is_source]: Whether it is now a source.
	void set_source(Vector3i cell, bool is_source);
	// Forgets the grid; called by the grid when it is freed. Cell lookups then
	// find no cell (0 water) and ticks do nothing.
	void detach_grid() { world = nullptr; }

	// Gets the water in a cell.
	//
	// [param cell]: The cell.
	//
	// Returns: the units in the cell, 0 if dry.
	double get_amount(Vector3i cell) const;
	// Checks whether a cell holds water.
	//
	// [param cell]: The cell.
	//
	// Returns: true if it holds at least MIN_AMOUNT units, as the cells of
	// wet_cells do.
	bool is_wet(Vector3i cell) const;
	// Checks whether a cell holds enough water to be drawn.
	//
	// [param cell]: The cell.
	//
	// Returns: true if it holds at least VISIBLE_AMOUNT units, as the cells
	// of visible_cells do.
	bool is_visible(Vector3i cell) const;
	// Gets the pressure in a cell: its water up to a full block, plus
	// COMPRESSION_PRESSURE for each unit beyond that.
	//
	// [param cell]: The cell.
	//
	// Returns: the pressure in units, 0 for a dry cell.
	double get_pressure(Vector3i cell) const;
	// Gets the flow out of a cell, as of the last tick.
	//
	// [param cell]: The cell.
	// [param direction]: One of the six unit directions.
	//
	// Returns: the units per tick, 0 for a dry cell.
	double get_flow(Vector3i cell, Vector3i direction) const;
	// Adds water to a cell, if it can hold water.
	//
	// [param cell]: The cell.
	// [param units]: Units to add.
	void add(Vector3i cell, double units);
	// Removes water from a cell, at most what it holds.
	//
	// [param cell]: The cell.
	// [param units]: Units to take.
	//
	// Returns: the units removed.
	double take(Vector3i cell, double units);
	// Moves the water of a cell and the water column above it up by one cell,
	// to make room for a block. Call it before the block is put in the cell.
	// Each cell takes the water of the cell below, up to the first dry cell.
	// If a cell that cannot hold water ends the column, the top water cell
	// keeps the water that would move into it, compressed. Water that would
	// move off the top of the map, or into a block right above the cell, is
	// lost.
	//
	// [param cell]: The cell to empty.
	//
	// Returns: the units lost.
	double displace_up(Vector3i cell);
	// Lists the cells that hold water.
	//
	// Returns: the cells holding at least MIN_AMOUNT units.
	TypedArray<Vector3i> wet_cells() const;
	// Lists the cells that hold enough water to be drawn.
	//
	// Returns: the cells with at least VISIBLE_AMOUNT units.
	TypedArray<Vector3i> visible_cells() const;
	// Checks whether a cell can hold water: inside the grid and empty or a
	// source.
	//
	// [param cell]: The cell.
	//
	// Returns: true if water can be in the cell.
	bool holds_water(Vector3i cell) const;
	// Advances one tick: each source below SOURCE_MAX_PRESSURE adds
	// min(SOURCE_RATE, SOURCE_MAX_PRESSURE - p), then the water flows.
	void tick();
};

} // namespace godot
