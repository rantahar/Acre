// Block grid: the world as a 3D array of cells, z up.
//
// Every cell records its block type (0 is empty) and whether a steward can
// stand in it. A steward stands in an empty cell on top of a block, with
// `clearance` empty cells for its body and head counted up from its own cell.
// The flag is recomputed for the affected cells after every change, so it is
// always current. Cells outside the grid read as empty and not standable.
// Pure data with no nodes, so rules can run and be tested without a scene.
//
// Paths: a steward steps to a side neighbour on the same level or one level
// up or down, if there is head room for the step. From where it stands it
// reaches the side neighbours one level down, level and one level up: the
// cells it can pick up from or place into. find_path may run on a worker
// thread: it holds a read lock, and the changing methods hold a write lock.
// All other methods are for the main thread only.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/typed_array.hpp>

#include <cstdint>
#include <shared_mutex>
#include <vector>

namespace godot {

// One grid location.
struct Cell {
	uint8_t type = 0;
	bool standable = false;
};

class BlockGrid : public RefCounted {
	GDCLASS(BlockGrid, RefCounted)

	Vector3i size;
	int clearance = 2;
	std::vector<Cell> cells;
	mutable std::shared_mutex mutex;

	int64_t index(int x, int y, int z) const { return (int64_t(z) * size.y + y) * size.x + x; }
	bool inside(int x, int y, int z) const;
	bool compute_standable(int x, int y, int z) const;
	void update_standable(Vector3i lo, Vector3i hi);
	bool has_head_room(Vector3i a, Vector3i b) const;

protected:
	static void _bind_methods();

public:
	// An empty grid of `grid_size` cells for stewards needing
	// `steward_clearance` empty cells.
	static Ref<BlockGrid> create(Vector3i grid_size, int steward_clearance = 2);

	Vector3i get_size() const { return size; }
	int get_clearance() const { return clearance; }
	// Sets the clearance and recomputes every standable flag.
	void set_clearance(int steward_clearance);

	// Whether a cell lies inside the grid.
	bool contains(Vector3i cell) const;
	// Block type at a cell; empty outside the grid.
	int get_block(Vector3i cell) const;
	// Sets the block type at a cell inside the grid.
	void set_block(Vector3i cell, int type);
	// Sets every cell in the box from `start` (inclusive) to `end`
	// (exclusive), clipped to the grid.
	void fill_box(Vector3i start, Vector3i end, int type);
	// Whether a steward can stand in a cell.
	bool can_stand(Vector3i cell) const;
	// Cells holding one of `types` with nothing on top, that a steward can
	// reach from a standable cell beside them (one level down to one up).
	TypedArray<Vector3i> find_loose_blocks(const PackedByteArray &types) const;
	// Shortest walk from `from` to a cell from which one of `targets` is in
	// reach: searches outward from `from` (A* with no estimate, which is
	// Dijkstra) and stops at the first target found, the nearest. Returns
	// {"path": cells from `from` to the end, both included, "target": the
	// reached target}, or an empty Dictionary when none can be reached.
	Dictionary find_path(Vector3i from, const Array &targets) const;
};

} // namespace godot
