// Block grid: implementation of the BlockGrid class.
//
// Holds the world as a 3D array of cells, with standable flags kept current
// on every change.
#include "block_grid.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <mutex>

using namespace godot;

// Side neighbour offsets (x, y): the four cells next to a cell on its level.
static const int SIDES[4][2] = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } };

void BlockGrid::_bind_methods() {
	ClassDB::bind_static_method("BlockGrid", D_METHOD("create", "grid_size", "steward_clearance"),
			&BlockGrid::create, DEFVAL(2));
	ClassDB::bind_method(D_METHOD("get_size"), &BlockGrid::get_size);
	ClassDB::bind_method(D_METHOD("get_clearance"), &BlockGrid::get_clearance);
	ClassDB::bind_method(D_METHOD("set_clearance", "steward_clearance"), &BlockGrid::set_clearance);
	ClassDB::bind_method(D_METHOD("contains", "cell"), &BlockGrid::contains);
	ClassDB::bind_method(D_METHOD("get_block", "cell"), &BlockGrid::get_block);
	ClassDB::bind_method(D_METHOD("set_block", "cell", "type"), &BlockGrid::set_block);
	ClassDB::bind_method(D_METHOD("fill_box", "start", "end", "type"), &BlockGrid::fill_box);
	ClassDB::bind_method(D_METHOD("get_state", "cell", "state_index"), &BlockGrid::get_state);
	ClassDB::bind_method(D_METHOD("get_state_each", "cells", "state_index"), &BlockGrid::get_state_each);
	ClassDB::bind_method(D_METHOD("set_state", "cell", "state_index", "value"), &BlockGrid::set_state);
	ClassDB::bind_method(D_METHOD("count_neighbours", "cell", "type", "neighbourhood"), &BlockGrid::count_neighbours);
	ClassDB::bind_method(D_METHOD("count_neighbours_each", "cells", "type", "neighbourhood"), &BlockGrid::count_neighbours_each);
	ClassDB::bind_method(D_METHOD("max_neighbour_state", "cell", "type", "state_index", "neighbourhood"), &BlockGrid::max_neighbour_state);
	ClassDB::bind_method(D_METHOD("max_neighbour_state_each", "cells", "type", "state_index", "neighbourhood"), &BlockGrid::max_neighbour_state_each);
	BIND_CONSTANT(FACE_NEIGHBOURS);
	BIND_CONSTANT(LAYER_NEIGHBOURS);
	BIND_CONSTANT(ALL_NEIGHBOURS);
	BIND_CONSTANT(SIDE_NEIGHBOURS);
	BIND_CONSTANT(ABOVE_NEIGHBOUR);
	BIND_CONSTANT(BELOW_NEIGHBOUR);
	BIND_CONSTANT(CELL_STATES);
	ClassDB::bind_method(D_METHOD("can_stand", "cell"), &BlockGrid::can_stand);
	ClassDB::bind_method(D_METHOD("find_blocks", "type"), &BlockGrid::find_blocks);
	ClassDB::bind_method(D_METHOD("find_loose_blocks", "types"), &BlockGrid::find_loose_blocks);
	ClassDB::bind_method(D_METHOD("find_path", "from", "targets"), &BlockGrid::find_path);
	ADD_PROPERTY(PropertyInfo(Variant::VECTOR3I, "size"), "", "get_size");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "clearance"), "set_clearance", "get_clearance");
}

Ref<BlockGrid> BlockGrid::create(Vector3i grid_size, int steward_clearance) {
	Ref<BlockGrid> grid;
	grid.instantiate();
	grid->size = grid_size;
	grid->clearance = steward_clearance;
	grid->cells.assign(size_t(grid_size.x) * grid_size.y * grid_size.z, Cell());
	return grid;
}

void BlockGrid::set_clearance(int steward_clearance) {
	std::unique_lock lock(mutex);
	clearance = steward_clearance;
	update_standable(Vector3i(), size);
}

bool BlockGrid::inside(int x, int y, int z) const {
	return x >= 0 && x < size.x && y >= 0 && y < size.y && z >= 0 && z < size.z;
}

bool BlockGrid::contains(Vector3i cell) const {
	return inside(cell.x, cell.y, cell.z);
}

int BlockGrid::get_block(Vector3i cell) const {
	return contains(cell) ? cells[index(cell.x, cell.y, cell.z)].type : 0;
}

bool BlockGrid::can_stand(Vector3i cell) const {
	return contains(cell) && cells[index(cell.x, cell.y, cell.z)].standable;
}

void BlockGrid::set_block(Vector3i cell, int type) {
	ERR_FAIL_COND(!contains(cell));
	std::unique_lock lock(mutex);
	Cell &grid_cell = cells[index(cell.x, cell.y, cell.z)];
	if (grid_cell.type != uint8_t(type)) {
		grid_cell.type = uint8_t(type);
		grid_cell.states.fill(0);
	}
	update_standable(cell, cell + Vector3i(1, 1, 1));
}

int BlockGrid::get_state(Vector3i cell, int state_index) const {
	ERR_FAIL_INDEX_V(state_index, STATE_COUNT, 0);
	return contains(cell) ? cells[index(cell.x, cell.y, cell.z)].states[state_index] : 0;
}

PackedInt32Array BlockGrid::get_state_each(const TypedArray<Vector3i> &cells_to_read, int state_index) const {
	PackedInt32Array states;
	states.resize(cells_to_read.size());
	for (int64_t i = 0; i < cells_to_read.size(); i++) {
		states[i] = get_state(cells_to_read[i], state_index);
	}
	return states;
}

void BlockGrid::set_state(Vector3i cell, int state_index, int value) {
	ERR_FAIL_COND(!contains(cell));
	ERR_FAIL_INDEX(state_index, STATE_COUNT);
	std::unique_lock lock(mutex);
	cells[index(cell.x, cell.y, cell.z)].states[state_index] = value;
}

const std::vector<Vector3i> &BlockGrid::neighbour_offsets(int neighbourhood) {
	static const std::vector<Vector3i> offsets_by_neighbourhood[NEIGHBOURHOOD_COUNT] = {
		// FACE_NEIGHBOURS
		{ Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1) },
		// LAYER_NEIGHBOURS
		{ Vector3i(-1, -1, 0), Vector3i(0, -1, 0), Vector3i(1, -1, 0), Vector3i(-1, 0, 0),
				Vector3i(1, 0, 0), Vector3i(-1, 1, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0) },
		// ALL_NEIGHBOURS
		[] {
			std::vector<Vector3i> all_offsets;
			for (int dz = -1; dz <= 1; dz++) {
				for (int dy = -1; dy <= 1; dy++) {
					for (int dx = -1; dx <= 1; dx++) {
						if (dx != 0 || dy != 0 || dz != 0) {
							all_offsets.push_back(Vector3i(dx, dy, dz));
						}
					}
				}
			}
			return all_offsets;
		}(),
		// SIDE_NEIGHBOURS
		{ Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0) },
		// ABOVE_NEIGHBOUR
		{ Vector3i(0, 0, 1) },
		// BELOW_NEIGHBOUR
		{ Vector3i(0, 0, -1) },
	};
	static const std::vector<Vector3i> no_offsets;
	ERR_FAIL_INDEX_V(neighbourhood, NEIGHBOURHOOD_COUNT, no_offsets);
	return offsets_by_neighbourhood[neighbourhood];
}

int BlockGrid::count_neighbours(Vector3i cell, int type, int neighbourhood) const {
	int count = 0;
	for (const Vector3i &offset : neighbour_offsets(neighbourhood)) {
		Vector3i neighbour = cell + offset;
		if (contains(neighbour) && cells[index(neighbour.x, neighbour.y, neighbour.z)].type == type) {
			count++;
		}
	}
	return count;
}

int BlockGrid::max_neighbour_state(Vector3i cell, int type, int state_index, int neighbourhood) const {
	ERR_FAIL_INDEX_V(state_index, STATE_COUNT, 0);
	int highest_state = 0;
	bool found = false;
	for (const Vector3i &offset : neighbour_offsets(neighbourhood)) {
		Vector3i neighbour_cell = cell + offset;
		if (!contains(neighbour_cell)) {
			continue;
		}
		const Cell &neighbour = cells[index(neighbour_cell.x, neighbour_cell.y, neighbour_cell.z)];
		if (neighbour.type == type && (!found || neighbour.states[state_index] > highest_state)) {
			highest_state = neighbour.states[state_index];
			found = true;
		}
	}
	return highest_state;
}

PackedInt32Array BlockGrid::max_neighbour_state_each(const TypedArray<Vector3i> &cells_to_check, int type, int state_index, int neighbourhood) const {
	PackedInt32Array highest_states;
	highest_states.resize(cells_to_check.size());
	for (int64_t i = 0; i < cells_to_check.size(); i++) {
		highest_states[i] = max_neighbour_state(cells_to_check[i], type, state_index, neighbourhood);
	}
	return highest_states;
}

PackedInt32Array BlockGrid::count_neighbours_each(const TypedArray<Vector3i> &cells_to_count, int type, int neighbourhood) const {
	PackedInt32Array counts;
	counts.resize(cells_to_count.size());
	for (int64_t i = 0; i < cells_to_count.size(); i++) {
		counts[i] = count_neighbours(cells_to_count[i], type, neighbourhood);
	}
	return counts;
}

void BlockGrid::fill_box(Vector3i start, Vector3i end, int type) {
	Vector3i lo = start.clamp(Vector3i(), size);
	Vector3i hi = end.clamp(Vector3i(), size);
	std::unique_lock lock(mutex);
	for (int z = lo.z; z < hi.z; z++) {
		for (int y = lo.y; y < hi.y; y++) {
			for (int x = lo.x; x < hi.x; x++) {
				Cell &grid_cell = cells[index(x, y, z)];
				if (grid_cell.type != uint8_t(type)) {
					grid_cell.type = uint8_t(type);
					grid_cell.states.fill(0);
				}
			}
		}
	}
	update_standable(lo, hi);
}

void BlockGrid::update_standable(Vector3i lo, Vector3i hi) {
	int z_lo = std::max(0, lo.z - clearance + 1);
	int z_hi = std::min(size.z, hi.z + 1);
	for (int z = z_lo; z < z_hi; z++) {
		for (int y = lo.y; y < hi.y; y++) {
			for (int x = lo.x; x < hi.x; x++) {
				cells[index(x, y, z)].standable = compute_standable(x, y, z);
			}
		}
	}
}

bool BlockGrid::compute_standable(int x, int y, int z) const {
	if (z == 0 || cells[index(x, y, z - 1)].type == 0) {
		return false;
	}
	for (int up = 0; up < clearance && z + up < size.z; up++) {
		if (cells[index(x, y, z + up)].type != 0) {
			return false;
		}
	}
	return true;
}

TypedArray<Vector3i> BlockGrid::find_blocks(int type) const {
	TypedArray<Vector3i> found;
	for (int z = 0; z < size.z; z++) {
		for (int y = 0; y < size.y; y++) {
			for (int x = 0; x < size.x; x++) {
				if (cells[index(x, y, z)].type == type) {
					found.push_back(Vector3i(x, y, z));
				}
			}
		}
	}
	return found;
}

TypedArray<Vector3i> BlockGrid::find_loose_blocks(const PackedByteArray &types) const {
	TypedArray<Vector3i> found;
	bool wanted[256] = {};
	for (int64_t i = 0; i < types.size(); i++) {
		wanted[types[i]] = true;
	}
	for (int z = 0; z < size.z; z++) {
		for (int y = 0; y < size.y; y++) {
			for (int x = 0; x < size.x; x++) {
				if (!wanted[cells[index(x, y, z)].type]) {
					continue;
				}
				if (z + 1 < size.z && cells[index(x, y, z + 1)].type != 0) {
					continue;
				}
				bool reachable = false;
				for (int s = 0; s < 4 && !reachable; s++) {
					int sx = x + SIDES[s][0];
					int sy = y + SIDES[s][1];
					for (int sz = z - 1; sz <= z + 1 && !reachable; sz++) {
						reachable = inside(sx, sy, sz) && cells[index(sx, sy, sz)].standable;
					}
				}
				if (reachable) {
					found.push_back(Vector3i(x, y, z));
				}
			}
		}
	}
	return found;
}

bool BlockGrid::has_head_room(Vector3i a, Vector3i b) const {
	Vector3i low = a.z <= b.z ? a : b;
	int rise = std::abs(b.z - a.z);
	for (int up = clearance; up < clearance + rise; up++) {
		if (get_block(low + Vector3i(0, 0, up)) != 0) {
			return false;
		}
	}
	return true;
}

Dictionary BlockGrid::find_path(Vector3i from, const Array &targets) const {
	std::shared_lock lock(mutex);
	Dictionary result;
	if (!can_stand(from) || targets.is_empty()) {
		return result;
	}
	const size_t n = cells.size();
	std::vector<char> is_target(n, 0);
	for (int64_t i = 0; i < targets.size(); i++) {
		Vector3i t = targets[i];
		if (contains(t)) {
			is_target[index(t.x, t.y, t.z)] = 1;
		}
	}
	// Converts an index in `cells` to a cell position.
	//
	// [param i]: Index in `cells`.
	//
	// Returns: the cell position.
	auto cell_of = [&](int64_t i) {
		return Vector3i(int(i % size.x), int((i / size.x) % size.y), int(i / (int64_t(size.x) * size.y)));
	};
	std::vector<int32_t> cost(n, -1);  // path length, -1 if not reached
	std::vector<int32_t> came_from(n, -1);  // previous cell, -1 for `from`
	std::vector<char> closed(n, 0);
	std::vector<std::vector<int32_t>> buckets;  // path length -> cells
	// Adds a cell to the bucket of a path length, growing the buckets if needed.
	//
	// [param i]: Index of the cell in `cells`.
	// [param f]: Path length of the cell, which picks the bucket.
	auto push = [&](int64_t i, int f) {
		if (size_t(f) >= buckets.size()) {
			buckets.resize(f + 1);
		}
		buckets[f].push_back(int32_t(i));
	};
	int64_t start = index(from.x, from.y, from.z);
	cost[start] = 0;
	push(start, 0);
	// buckets grows during the loop: index it afresh on every pass.
	for (size_t f = 0; f < buckets.size(); f++) {
		while (!buckets[f].empty()) {
			int64_t i = buckets[f].back();
			buckets[f].pop_back();
			if (closed[i]) {
				continue;
			}
			closed[i] = 1;
			Vector3i cell = cell_of(i);
			for (const auto &side : SIDES) {
				for (int dz = -1; dz <= 1; dz++) {
					Vector3i t = cell + Vector3i(side[0], side[1], dz);
					if (contains(t) && is_target[index(t.x, t.y, t.z)]) {
						TypedArray<Vector3i> path;
						for (int64_t j = i; j >= 0; j = came_from[j]) {
							path.push_front(cell_of(j));
						}
						result["path"] = path;
						result["target"] = t;
						return result;
					}
				}
			}
			for (const auto &side : SIDES) {
				for (int dz = -1; dz <= 1; dz++) {
					Vector3i next = cell + Vector3i(side[0], side[1], dz);
					if (!can_stand(next) || !has_head_room(cell, next)) {
						continue;
					}
					int64_t j = index(next.x, next.y, next.z);
					int length = cost[i] + 1;
					if (!closed[j] && (cost[j] < 0 || length < cost[j])) {
						cost[j] = length;
						came_from[j] = int32_t(i);
						push(j, length);
					}
				}
			}
		}
	}
	return result;
}
