// Block grid: the world as a 3D array of cells, z up.
//
// Each cell holds a block type (0 is empty), STATE_COUNT integer states whose
// meaning depends on the block type (all 0 when the type changes), and
// whether a steward can stand in it: an empty cell on top of a block with `clearance` empty cells from
// itself up. Cells outside the grid are empty and not standable. find_path
// may run on a worker thread; everything else is main-thread only.
//
// This file declares the Cell struct and the BlockGrid class.
#pragma once

#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/typed_array.hpp>

#include <array>
#include <cstdint>
#include <shared_mutex>
#include <vector>

namespace godot {

class Water;


// Number of integer states per cell.
static constexpr int STATE_COUNT = 2;

// One grid location: its block type, its states, whether a steward can
// stand in it, whether its block is loose and its order.
struct Cell {
	// Block type; 0 is empty.
	uint8_t type = 0;
	// States, meaning set by the block type; all 0 when the type changes.
	std::array<int32_t, STATE_COUNT> states = {};
	// Whether a steward can stand here.
	bool standable = false;
	// Whether the block is loose: free for stewards to take and build with
	// (generated rocks, blocks made on the supply platform, stored blocks).
	// Terrain and placed blocks are not. False once the cell is empty.
	bool loose = false;
	// Order kind: BlockGrid::ORDER_NONE, ORDER_REMOVE or ORDER_BUILD.
	uint8_t order = 0;
	// Block type a build order wants.
	uint8_t order_type = 0;
	// Order priority; higher is done first. Player orders are 0, automatic
	// orders -1.
	int8_t order_priority = 0;
};

// The block grid, exposed to GDScript as BlockGrid. Holds all cells and keeps
// their standable flags current on every change.
class BlockGrid : public RefCounted {
	GDCLASS(BlockGrid, RefCounted)

	// Number of cells along x, y and z.
	Vector3i size;
	// Empty cells a steward needs from its own cell upward.
	int clearance = 2;
	// All cells, x fastest, then y, then z.
	std::vector<Cell> cells;
	// Read lock for find_path, write lock for changes.
	mutable std::shared_mutex mutex;
	// The water in this grid, created with it; the grid owns it.
	Ref<Water> water;

	// Gets the offsets from a cell to its neighbours in a neighbourhood.
	//
	// [param neighbourhood]: One of the *_NEIGHBOURS or *_NEIGHBOUR constants.
	//
	// Returns: the offsets; none for an unknown neighbourhood.
	static const std::vector<Vector3i> &neighbour_offsets(int neighbourhood);
	// Computes the position of a cell in `cells`.
	//
	// [param x]: Cell x coordinate.
	// [param y]: Cell y coordinate.
	// [param z]: Cell z coordinate.
	//
	// Returns: the index of the cell in `cells`.
	int64_t index(int x, int y, int z) const { return (int64_t(z) * size.y + y) * size.x + x; }
	// Checks whether a cell lies inside the grid.
	//
	// [param x]: Cell x coordinate.
	// [param y]: Cell y coordinate.
	// [param z]: Cell z coordinate.
	//
	// Returns: true if the cell is inside the grid.
	bool inside(int x, int y, int z) const;
	// Works out from the block types whether a steward can stand in a cell.
	// Cells above the top of the grid count as empty.
	//
	// [param x]: Cell x coordinate.
	// [param y]: Cell y coordinate.
	// [param z]: Cell z coordinate.
	//
	// Returns: true if a steward can stand in the cell.
	bool compute_standable(int x, int y, int z) const;
	// Gives a cell a new block type: sets its states to 0, makes it not loose,
	// clears its order if the new type meets it, and tells the water when the
	// cell becomes or stops being a source. The caller holds the write lock.
	//
	// [param cell]: The cell.
	// [param grid_cell]: Its data.
	// [param type]: The new block type, different from the old one.
	void change_type(Vector3i cell, Cell &grid_cell, int type);
	// Recomputes the standable flags affected by a change in a box: the same
	// columns, from clearance - 1 below the box to one above it. The caller
	// holds the write lock.
	//
	// [param lo]: First cell of the changed box.
	// [param hi]: End of the changed box (exclusive).
	void update_standable(Vector3i lo, Vector3i hi);
	// Checks whether a steward fits through the step between two standable
	// cells: the lower cell needs as many more empty cells on top of its
	// clearance as the step rises.
	//
	// [param a]: First cell of the step.
	// [param b]: Second cell of the step.
	//
	// Returns: true if there is head room for the step.
	bool has_head_room(Vector3i a, Vector3i b) const;

protected:
	// Exposes the methods and properties to GDScript.
	//
	// Has no parameters and returns nothing.
	static void _bind_methods();

public:
	// Neighbourhood of the 6 face neighbours.
	static constexpr int FACE_NEIGHBOURS = 0;
	// Neighbourhood of the 8 neighbours on the cell's own layer (x-y plane).
	static constexpr int LAYER_NEIGHBOURS = 1;
	// Neighbourhood of all 26 neighbours.
	static constexpr int ALL_NEIGHBOURS = 2;
	// Neighbourhood of the 4 face neighbours on the cell's own layer.
	static constexpr int SIDE_NEIGHBOURS = 3;
	// Neighbourhood of the one cell directly above.
	static constexpr int ABOVE_NEIGHBOUR = 4;
	// Neighbourhood of the one cell directly below.
	static constexpr int BELOW_NEIGHBOUR = 5;
	// Number of neighbourhoods.
	static constexpr int NEIGHBOURHOOD_COUNT = 6;
	// Number of integer states per cell, exposed to GDScript.
	static constexpr int CELL_STATES = STATE_COUNT;
	// Order kinds: none, remove the block, build a block of a type.
	static constexpr int ORDER_NONE = 0;
	static constexpr int ORDER_REMOVE = 1;
	static constexpr int ORDER_BUILD = 2;
	// Path cost of a step to a side cell on the same level or one down.
	static constexpr int STEP_COST = 3;
	// Path cost of a step to a side cell one level up, 1.67 level steps.
	static constexpr int CLIMB_COST = 5;

	// Creates an empty grid with its water, empty too (get_water).
	//
	// [param grid_size]: Number of cells along x, y and z.
	// [param steward_clearance]: Empty cells a steward needs from its cell up.
	//
	// Returns: the new grid.
	static Ref<BlockGrid> create(Vector3i grid_size, int steward_clearance = 2);

	// Gets the grid size.
	//
	// Returns: the number of cells along x, y and z.
	Vector3i get_size() const { return size; }
	// Gets the clearance.
	//
	// Returns: the empty cells a steward needs from its own cell upward.
	int get_clearance() const { return clearance; }
	// Gets the water in this grid.
	//
	// Returns: the water of this grid, created with it.
	Ref<Water> get_water() const;
	// Detaches the water, so a water kept by GDScript holds nothing.
	~BlockGrid();
	// Sets the clearance and recomputes every standable flag.
	//
	// [param steward_clearance]: Empty cells a steward needs from its cell up.
	void set_clearance(int steward_clearance);

	// Checks whether a cell lies inside the grid.
	//
	// [param cell]: The cell to check.
	//
	// Returns: true if the cell is inside the grid.
	bool contains(Vector3i cell) const;
	// Gets the block type at a cell.
	//
	// [param cell]: The cell to read.
	//
	// Returns: the block type at the cell; 0 outside the grid.
	int get_block(Vector3i cell) const;
	// Sets the block type at a cell, which must be inside the grid. A new type
	// sets the cell's states to 0, makes it not loose and clears an order it
	// meets.
	//
	// [param cell]: The cell to change.
	// [param type]: The new block type.
	void set_block(Vector3i cell, int type);
	// Gets one state of a cell.
	//
	// [param cell]: The cell to read.
	// [param state_index]: Which state, 0 to CELL_STATES - 1.
	//
	// Returns: the state; 0 outside the grid.
	int get_state(Vector3i cell, int state_index) const;
	// Gets one state of each of many cells.
	//
	// [param cells_to_read]: The cells, as Vector3i.
	// [param state_index]: Which state, 0 to CELL_STATES - 1.
	//
	// Returns: one state per cell, 0 outside the grid, in the order of
	// [param cells_to_read].
	PackedInt32Array get_state_each(const TypedArray<Vector3i> &cells_to_read, int state_index) const;
	// Sets one state of a cell, which must be inside the grid.
	//
	// [param cell]: The cell to change.
	// [param state_index]: Which state, 0 to CELL_STATES - 1.
	// [param value]: The new state.
	void set_state(Vector3i cell, int state_index, int value);
	// Counts the neighbours of a cell holding one block type.
	//
	// [param cell]: The cell.
	// [param type]: The block type to count.
	// [param neighbourhood]: One of the *_NEIGHBOURS or *_NEIGHBOUR constants.
	//
	// Returns: the number of those neighbours inside the grid.
	int count_neighbours(Vector3i cell, int type, int neighbourhood) const;
	// Counts, for each of many cells, its neighbours holding one block type.
	//
	// [param cells_to_count]: The cells, as Vector3i.
	// [param type]: The block type to count.
	// [param neighbourhood]: One of the *_NEIGHBOURS or *_NEIGHBOUR constants.
	//
	// Returns: one count per cell, in the order of [param cells].
	PackedInt32Array count_neighbours_each(const TypedArray<Vector3i> &cells_to_count, int type, int neighbourhood) const;
	// Finds the highest state among the neighbours of a cell holding one block
	// type.
	//
	// [param cell]: The cell.
	// [param type]: The block type of the neighbours to look at.
	// [param state_index]: Which state, 0 to CELL_STATES - 1.
	// [param neighbourhood]: One of the *_NEIGHBOURS or *_NEIGHBOUR constants.
	//
	// Returns: the highest state, or 0 if no neighbour holds that type.
	int max_neighbour_state(Vector3i cell, int type, int state_index, int neighbourhood) const;
	// Finds, for each of many cells, the highest state among its neighbours
	// holding one block type.
	//
	// [param cells_to_check]: The cells, as Vector3i.
	// [param type]: The block type of the neighbours to look at.
	// [param state_index]: Which state, 0 to CELL_STATES - 1.
	// [param neighbourhood]: One of the *_NEIGHBOURS or *_NEIGHBOUR constants.
	//
	// Returns: one highest state per cell, 0 where no neighbour holds that
	// type, in the order of [param cells_to_check].
	PackedInt32Array max_neighbour_state_each(const TypedArray<Vector3i> &cells_to_check, int type, int state_index, int neighbourhood) const;
	// Finds the lowest state among the neighbours of a cell holding one block
	// type.
	//
	// [param cell]: The cell.
	// [param type]: The block type of the neighbours to look at.
	// [param state_index]: Which state, 0 to CELL_STATES - 1.
	// [param neighbourhood]: One of the *_NEIGHBOURS or *_NEIGHBOUR constants.
	//
	// Returns: the lowest state, or 0 if no neighbour holds that type.
	int min_neighbour_state(Vector3i cell, int type, int state_index, int neighbourhood) const;
	// Finds, for each of many cells, the lowest state among its neighbours
	// holding one block type.
	//
	// [param cells_to_check]: The cells, as Vector3i.
	// [param type]: The block type of the neighbours to look at.
	// [param state_index]: Which state, 0 to CELL_STATES - 1.
	// [param neighbourhood]: One of the *_NEIGHBOURS or *_NEIGHBOUR constants.
	//
	// Returns: one lowest state per cell, 0 where no neighbour holds that
	// type, in the order of [param cells_to_check].
	PackedInt32Array min_neighbour_state_each(const TypedArray<Vector3i> &cells_to_check, int type, int state_index, int neighbourhood) const;
	// Adds up a state over the neighbours of a cell holding one block type.
	//
	// [param cell]: The cell.
	// [param type]: The block type of the neighbours to look at.
	// [param state_index]: Which state, 0 to CELL_STATES - 1.
	// [param neighbourhood]: One of the *_NEIGHBOURS or *_NEIGHBOUR constants.
	//
	// Returns: the sum, 0 if no neighbour holds that type.
	int sum_neighbour_state(Vector3i cell, int type, int state_index, int neighbourhood) const;
	// Adds up, for each of many cells, a state over its neighbours holding one
	// block type.
	//
	// [param cells_to_sum]: The cells, as Vector3i.
	// [param type]: The block type of the neighbours to look at.
	// [param state_index]: Which state, 0 to CELL_STATES - 1.
	// [param neighbourhood]: One of the *_NEIGHBOURS or *_NEIGHBOUR constants.
	//
	// Returns: one sum per cell, in the order of [param cells_to_sum].
	PackedInt32Array sum_neighbour_state_each(const TypedArray<Vector3i> &cells_to_sum, int type, int state_index, int neighbourhood) const;
	// Counts the neighbours of a cell holding visible water (Water::is_visible),
	// asking the water in this grid.
	//
	// [param cell]: The cell.
	// [param neighbourhood]: One of the *_NEIGHBOURS or *_NEIGHBOUR constants.
	//
	// Returns: the number of those neighbours, 0 if the grid has no water.
	int count_water_neighbours(Vector3i cell, int neighbourhood) const;
	// Counts, for each of many cells, its neighbours holding visible water.
	//
	// [param cells_to_count]: The cells, as Vector3i.
	// [param neighbourhood]: One of the *_NEIGHBOURS or *_NEIGHBOUR constants.
	//
	// Returns: one count per cell, in the order of [param cells_to_count].
	PackedInt32Array count_water_neighbours_each(const TypedArray<Vector3i> &cells_to_count, int neighbourhood) const;
	// Adds up the water in the neighbours of a cell, asking the water in this
	// grid.
	//
	// [param cell]: The cell.
	// [param neighbourhood]: One of the *_NEIGHBOURS or *_NEIGHBOUR constants.
	//
	// Returns: the units of water in those neighbours, 0 if the grid has no
	// water.
	double sum_neighbour_water(Vector3i cell, int neighbourhood) const;
	// Adds up, for each of many cells, the water in its neighbours.
	//
	// [param cells_to_sum]: The cells, as Vector3i.
	// [param neighbourhood]: One of the *_NEIGHBOURS or *_NEIGHBOUR constants.
	//
	// Returns: one sum in units per cell, in the order of [param cells_to_sum].
	PackedFloat64Array sum_neighbour_water_each(const TypedArray<Vector3i> &cells_to_sum, int neighbourhood) const;
	// Sets every cell in a box, clipped to the grid, to one block type. Cells
	// that get a new type have their states set to 0.
	//
	// [param start]: First cell of the box.
	// [param end]: End of the box (exclusive).
	// [param type]: The new block type.
	void fill_box(Vector3i start, Vector3i end, int type);
	// Checks whether a steward can stand in a cell.
	//
	// [param cell]: The cell to check.
	//
	// Returns: true if a steward can stand in the cell; false outside the grid.
	bool can_stand(Vector3i cell) const;
	// Finds all blocks of one type.
	//
	// [param type]: The block type to look for.
	//
	// Returns: the cells holding it, x fastest, then y, then z.
	TypedArray<Vector3i> find_blocks(int type) const;
	// Finds loose blocks of the given types (is_loose) with nothing on top,
	// that are in a steward's reach (is_in_reach).
	//
	// [param types]: The block types to look for.
	//
	// Returns: the cells of those blocks.
	TypedArray<Vector3i> find_loose_blocks(const PackedByteArray &types) const;
	// Checks whether a cell's block is loose: free for stewards to take and
	// build with.
	//
	// [param cell]: The cell.
	//
	// Returns: true if loose; false for an empty cell or outside the grid.
	bool is_loose(Vector3i cell) const;
	// Marks a cell's block as loose or not. A block set into a cell is not
	// loose until marked; a cell that becomes empty is not loose.
	//
	// [param cell]: The cell, inside the grid.
	// [param is_block_loose]: Whether the block is loose.
	void set_loose(Vector3i cell, bool is_block_loose);
	// Whether a steward could reach a cell from somewhere: it can stand in a
	// side cell at most two levels below or above it. Does not tell whether it
	// can walk there; find_path does.
	//
	// [param cell]: The cell.
	//
	// Returns: true if there is such a place to stand.
	bool is_in_reach(Vector3i cell) const;
	// Gives a cell an order, replacing any it had. The grid clears an order
	// once it is met: a remove order when the cell becomes empty, a build
	// order when the cell gets the wanted type.
	//
	// [param cell]: The cell, inside the grid.
	// [param order]: ORDER_REMOVE or ORDER_BUILD; ORDER_NONE clears it.
	// [param build_type]: The block type a build order wants; ignored otherwise.
	// [param priority]: Higher is done first; player orders 0, automatic -1.
	void set_order(Vector3i cell, int order, int build_type, int priority);
	// Gets a cell's order kind.
	//
	// [param cell]: The cell.
	//
	// Returns: ORDER_NONE, ORDER_REMOVE or ORDER_BUILD; ORDER_NONE outside.
	int get_order(Vector3i cell) const;
	// Gets the block type a cell's build order wants.
	//
	// [param cell]: The cell.
	//
	// Returns: the type, or 0 without a build order.
	int get_order_type(Vector3i cell) const;
	// Gets a cell's order priority.
	//
	// [param cell]: The cell.
	//
	// Returns: the priority, 0 without an order.
	int get_order_priority(Vector3i cell) const;
	// Finds every cell with an order.
	//
	// Returns: the cells, x fastest, then y, then z.
	TypedArray<Vector3i> find_orders() const;
	// Finds the cheapest walk from a cell to a cell with one of the targets in
	// reach (a side cell, two levels down to two up), searching outward by path
	// cost: STEP_COST per step, CLIMB_COST for a step up. Safe to call from a
	// worker thread.
	//
	// [param from]: The cell to start from.
	// [param targets]: The target cells, as Vector3i.
	//
	// Returns: {"path": cells from start to end, "target": the reached
	// target}, or an empty Dictionary if there is none.
	Dictionary find_path(Vector3i from, const Array &targets) const;
};

} // namespace godot
