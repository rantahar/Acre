// Block grid: the world as a 3D array of cells, z up.
//
// Each cell holds a block type (0 is empty) and whether a steward can stand
// in it: an empty cell on top of a block with `clearance` empty cells from
// itself up. Cells outside the grid are empty and not standable. find_path
// may run on a worker thread; everything else is main-thread only.
//
// This file declares the Cell struct and the BlockGrid class.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/typed_array.hpp>

#include <cstdint>
#include <shared_mutex>
#include <vector>

namespace godot {

// One grid location: its block type and whether a steward can stand in it.
struct Cell {
	// Block type; 0 is empty.
	uint8_t type = 0;
	// Whether a steward can stand here.
	bool standable = false;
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
	// Creates an empty grid.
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
	// Sets the block type at a cell, which must be inside the grid.
	//
	// [param cell]: The cell to change.
	// [param type]: The new block type.
	void set_block(Vector3i cell, int type);
	// Sets every cell in a box, clipped to the grid, to one block type.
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
	// Finds blocks of the given types with nothing on top that a steward can
	// reach from a standable side neighbour, one level down to one up.
	//
	// [param types]: The block types to look for.
	//
	// Returns: the cells of those blocks.
	TypedArray<Vector3i> find_loose_blocks(const PackedByteArray &types) const;
	// Finds the shortest walk from a cell to a cell with one of the targets in
	// reach, by breadth-first search. Safe to call from a worker thread.
	//
	// [param from]: The cell to start from.
	// [param targets]: The target cells, as Vector3i.
	//
	// Returns: {"path": cells from start to end, "target": the reached
	// target}, or an empty Dictionary if there is none.
	Dictionary find_path(Vector3i from, const Array &targets) const;
};

} // namespace godot
