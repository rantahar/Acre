// Water: implementation of the Water class.
//
// Moves water between the cells of a block grid by pressure, one tick at a
// time, with the update rule described in water.h.
#include "water.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>

using namespace godot;

// Share of the pressure difference added to a flow per tick.
static constexpr double PUSH_SHARE = 0.25;
// Share of each flow lost to friction per tick.
static constexpr double FRICTION_SHARE = 0.05;
// Units a source adds to its cell per tick.
static constexpr double SOURCE_RATE = 10.0;
// Pressure at which a source stops adding water. Water flowing away keeps the
// pressure at the source low while it fills, so 330 fills a closed 5 x 5 pool
// about 4 blocks deep, where the bottom pressure is 400.
static constexpr double SOURCE_MAX_PRESSURE = 330.0;
// Below this a cell counts as dry.
static constexpr double MIN_AMOUNT = 0.01;
// Below this a flow does not happen.
static constexpr double MIN_FLOW = 0.01;
// Largest flow through one face, in units per tick.
static constexpr double MAX_FLOW = 12.5;
// Block type of an empty cell (BlockType.EMPTY).
static constexpr int EMPTY_BLOCK = 0;
// Block type of a water source (BlockType.SOURCE).
static constexpr int SOURCE_BLOCK = 5;
// Number of neighbours, and of flows, per cell.
static constexpr int DIRECTION_COUNT = 6;
// The six neighbour directions, in the order of each cell's flows.
static const Vector3i DIRECTIONS[DIRECTION_COUNT] = {
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1),
};

void Water::_bind_methods() {
	ClassDB::bind_static_method("Water", D_METHOD("create", "grid"), &Water::create);
	ClassDB::bind_method(D_METHOD("get_amount", "cell"), &Water::get_amount);
	ClassDB::bind_method(D_METHOD("is_wet", "cell"), &Water::is_wet);
	ClassDB::bind_method(D_METHOD("is_visible", "cell"), &Water::is_visible);
	ClassDB::bind_method(D_METHOD("get_pressure", "cell"), &Water::get_pressure);
	ClassDB::bind_method(D_METHOD("get_flow", "cell", "direction"), &Water::get_flow);
	ClassDB::bind_method(D_METHOD("add", "cell", "units"), &Water::add);
	ClassDB::bind_method(D_METHOD("take", "cell", "units"), &Water::take);
	ClassDB::bind_method(D_METHOD("displace_up", "cell"), &Water::displace_up);
	ClassDB::bind_method(D_METHOD("wet_cells"), &Water::wet_cells);
	ClassDB::bind_method(D_METHOD("visible_cells"), &Water::visible_cells);
	ClassDB::bind_method(D_METHOD("holds_water", "cell"), &Water::holds_water);
	ClassDB::bind_method(D_METHOD("tick"), &Water::tick);
	BIND_CONSTANT(UNITS_PER_BLOCK);
	BIND_CONSTANT(COMPRESSION_PRESSURE);
	BIND_CONSTANT(VISIBLE_AMOUNT);
}

Ref<Water> Water::create(const Ref<BlockGrid> &grid) {
	Ref<Water> water;
	water.instantiate();
	water->world = grid;
	Vector3i size = grid->get_size();
	size_t cell_count = size_t(size.x) * size.y * size.z;
	water->amounts.assign(cell_count, 0.0);
	water->flows.assign(cell_count * DIRECTION_COUNT, 0.0f);
	water->wet_flags.assign(cell_count, 0);
	for (int z = 0; z < size.z; z++) {
		for (int y = 0; y < size.y; y++) {
			for (int x = 0; x < size.x; x++) {
				if (grid->get_block(Vector3i(x, y, z)) == SOURCE_BLOCK) {
					water->sources.push_back(water->index(Vector3i(x, y, z)));
				}
			}
		}
	}
	return water;
}

int64_t Water::index(Vector3i cell) const {
	Vector3i size = world->get_size();
	return (int64_t(cell.z) * size.y + cell.y) * size.x + cell.x;
}

Vector3i Water::cell_at(int64_t cell_index) const {
	Vector3i size = world->get_size();
	int64_t layer_size = int64_t(size.x) * size.y;
	return Vector3i(int(cell_index % size.x), int(cell_index / size.x % size.y), int(cell_index / layer_size));
}

double Water::pressure_of(double units) {
	return std::min(units, double(UNITS_PER_BLOCK)) +
			COMPRESSION_PRESSURE * std::max(units - UNITS_PER_BLOCK, 0.0);
}

double Water::pressure_per_unit(double units) {
	return units >= UNITS_PER_BLOCK ? double(COMPRESSION_PRESSURE) : 1.0;
}

double Water::get_amount(Vector3i cell) const {
	return world->contains(cell) ? amounts[index(cell)] : 0.0;
}

bool Water::is_wet(Vector3i cell) const {
	return world->contains(cell) && wet_flags[index(cell)];
}

bool Water::is_visible(Vector3i cell) const {
	return get_amount(cell) >= VISIBLE_AMOUNT;
}

double Water::get_pressure(Vector3i cell) const {
	return pressure_of(get_amount(cell));
}

double Water::get_flow(Vector3i cell, Vector3i direction) const {
	if (!world->contains(cell)) {
		return 0.0;
	}
	for (int direction_index = 0; direction_index < DIRECTION_COUNT; direction_index++) {
		if (DIRECTIONS[direction_index] == direction) {
			return flows[index(cell) * DIRECTION_COUNT + direction_index];
		}
	}
	return 0.0;
}

void Water::add(Vector3i cell, double units) {
	if (holds_water(cell)) {
		int64_t cell_index = index(cell);
		set_wet_amount(cell_index, amounts[cell_index] + units);
	}
}

double Water::take(Vector3i cell, double units) {
	double taken = std::min(units, get_amount(cell));
	if (world->contains(cell)) {
		set_amount(index(cell), get_amount(cell) - taken);
	}
	return taken;
}

double Water::displace_up(Vector3i cell) {
	double moving_units = take(cell, get_amount(cell));
	Vector3i below = cell;
	Vector3i above = cell + Vector3i(0, 0, 1);
	while (moving_units >= MIN_AMOUNT) {
		if (!holds_water(above)) {
			if (below == cell || !world->contains(above)) {
				return moving_units;
			}
			add(below, moving_units);
			return 0.0;
		}
		double next_units = take(above, get_amount(above));
		add(above, moving_units);
		moving_units = next_units;
		below = above;
		above += Vector3i(0, 0, 1);
	}
	return 0.0;
}

TypedArray<Vector3i> Water::wet_cells() const {
	TypedArray<Vector3i> cells;
	for (int64_t cell_index : wet_list) {
		cells.push_back(cell_at(cell_index));
	}
	return cells;
}

TypedArray<Vector3i> Water::visible_cells() const {
	TypedArray<Vector3i> cells;
	for (int64_t cell_index : wet_list) {
		if (amounts[cell_index] >= VISIBLE_AMOUNT) {
			cells.push_back(cell_at(cell_index));
		}
	}
	return cells;
}

bool Water::holds_water(Vector3i cell) const {
	if (!world->contains(cell)) {
		return false;
	}
	int type = world->get_block(cell);
	return type == EMPTY_BLOCK || type == SOURCE_BLOCK;
}

bool Water::is_open(Vector3i cell) const {
	if (world->contains(cell)) {
		return holds_water(cell);
	}
	return cell.z >= 0;
}

void Water::set_wet_amount(int64_t cell_index, double units) {
	amounts[cell_index] = units;
	if (!wet_flags[cell_index]) {
		wet_flags[cell_index] = 1;
		wet_list.push_back(cell_index);
	}
}

void Water::set_amount(int64_t cell_index, double units) {
	if (units >= MIN_AMOUNT) {
		set_wet_amount(cell_index, units);
	} else if (wet_flags[cell_index]) {
		amounts[cell_index] = 0.0;
		wet_flags[cell_index] = 0;
		wet_list.erase(std::find(wet_list.begin(), wet_list.end(), cell_index));
	}
}

void Water::tick() {
	for (int64_t source : sources) {
		double room = SOURCE_MAX_PRESSURE - pressure_of(amounts[source]);
		if (room > 0.0) {
			add(cell_at(source), std::min(SOURCE_RATE, room));
		}
	}
	move_water();
}

void Water::update_flows(int64_t cell_index) {
	Vector3i cell = cell_at(cell_index);
	double amount_water = amounts[cell_index];
	float *cell_flows = &flows[cell_index * DIRECTION_COUNT];
	double total_flow = 0.0;
	for (int direction_index = 0; direction_index < DIRECTION_COUNT; direction_index++) {
		Vector3i target = cell + DIRECTIONS[direction_index];
		if (!is_open(target)) {
			cell_flows[direction_index] = 0.0f;
			continue;
		}
		double target_amount = get_amount(target);
		double kept_flow = cell_flows[direction_index] * (1.0 - FRICTION_SHARE);
		int weight = UNITS_PER_BLOCK * DIRECTIONS[direction_index].z;
		double pressure_difference = pressure_of(amount_water) - pressure_of(target_amount) - weight;
		double evening_amount = pressure_difference /
				(pressure_per_unit(amount_water) + pressure_per_unit(target_amount));
		double new_flow = kept_flow + PUSH_SHARE * evening_amount;
		cell_flows[direction_index] = float(new_flow >= MIN_FLOW ? std::min(new_flow, MAX_FLOW) : 0.0);
		total_flow += cell_flows[direction_index];
	}
	if (total_flow > amount_water) {
		for (int direction_index = 0; direction_index < DIRECTION_COUNT; direction_index++) {
			cell_flows[direction_index] = float(cell_flows[direction_index] * amount_water / total_flow);
		}
	}
}

void Water::move_water() {
	// Only wet cells keep flows; a cell that went dry loses its momentum.
	for (int64_t cell_index : flow_list) {
		if (!wet_flags[cell_index]) {
			std::fill_n(&flows[cell_index * DIRECTION_COUNT], DIRECTION_COUNT, 0.0f);
		}
	}
	flow_list = wet_list;
	for (int64_t cell_index : flow_list) {
		update_flows(cell_index);
	}
	for (int64_t cell_index : flow_list) {
		Vector3i cell = cell_at(cell_index);
		for (int direction_index = 0; direction_index < DIRECTION_COUNT; direction_index++) {
			float moved = flows[cell_index * DIRECTION_COUNT + direction_index];
			if (moved < MIN_FLOW) {
				continue;
			}
			Vector3i target = cell + DIRECTIONS[direction_index];
			amounts[cell_index] -= moved;
			// Water flowing off the map is lost.
			if (world->contains(target)) {
				int64_t target_index = index(target);
				set_wet_amount(target_index, amounts[target_index] + moved);
			}
		}
	}
	for (int64_t cell_index : wet_list) {
		if (amounts[cell_index] < MIN_AMOUNT) {
			amounts[cell_index] = 0.0;
			wet_flags[cell_index] = 0;
		}
	}
	wet_list.erase(std::remove_if(wet_list.begin(), wet_list.end(),
						   [this](int64_t cell_index) { return !wet_flags[cell_index]; }),
			wet_list.end());
}
