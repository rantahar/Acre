## Wood block: a tree's trunk and its branch, growing one block per block tick.
##
## Grid state [constant GROWTH_STATE] is the blocks still to grow after this
## one. Grid state [constant BRANCH_STATE] on the trunk counts the blocks until
## the branches, a random number when the tree is planted: a trunk block where
## it is 0 grows 1 to [constant MAX_BRANCHES] branches toward random sides,
## each as long as the trunk above it less 1; after that it is
## [constant NO_BRANCH]. A branch climbs at 45 degrees: its first block is
## beside the trunk, and from there it steps up and sideways in turn. On a
## branch the state is [constant FIRST_BRANCH_DIRECTION] minus the index of
## its side in [constant Block.SIDE_OFFSETS], minus
## [constant STEP_UP_CODE] if its next step is up. The random choices are
## seeded from the cell, so a map grows the same trees. Each block tick a
## block with growth left grows the next block in its direction (up for the
## trunk) if that cell is empty; the last block grows a leaf there instead,
## with spread [constant TOP_LEAF_SPREAD] on the trunk and
## [constant BRANCH_LEAF_SPREAD] on a branch.
class_name WoodBlock
extends Block

## Grid state holding the blocks still to grow after this one.
const GROWTH_STATE := 0
## Grid state holding the trunk's blocks until the branch, or a branch's side and next step.
const BRANCH_STATE := 1
## Blocks a small tree's trunk grows after its first block, so its top is 4
## above the ground. A small tree does not branch.
const SMALL_TRUNK_GROWTH := 3
## Blocks a branching tree's trunk grows after its first block, so its top is 6
## above the ground. Planned for deeper soil; nothing plants one yet.
const TRUNK_GROWTH := 5
## Fewest blocks a trunk grows after its first block before it branches.
const MIN_TRUNK_BRANCH := 1
## Most branches a trunk grows.
const MAX_BRANCHES := 4
## Branch state of a trunk block that has branched or is above the branch.
const NO_BRANCH := -1
## Branch state of a branch toward the first of [constant Block.SIDE_OFFSETS],
## stepping sideways next.
const FIRST_BRANCH_DIRECTION := -2
## Taken off a branch state when the branch steps up next.
const STEP_UP_CODE := 4
## Spread of the leaf at the top of the trunk.
const TOP_LEAF_SPREAD := 3
## Spread of the leaf at the end of the branch.
const BRANCH_LEAF_SPREAD := 1


## Creates the wood block type.
func _init() -> void:
	super(BlockType.WOOD, "wood", Color(0.40, 0.26, 0.14))


## Wood blocks have rules.
##
## Returns: True.
func has_rules() -> bool:
	return true


## Plants a small tree: the first trunk block, with
## [constant SMALL_TRUNK_GROWTH] to grow and no branches.
##
## [param cell]: The cell, inside the grid.
## [param rules]: The block rules, with the grid and the water.
static func plant(cell: Vector3i, rules: BlockRules) -> void:
	_grow_wood(cell, SMALL_TRUNK_GROWTH, NO_BRANCH, rules)


## Plants a branching tree: the first trunk block, with [constant TRUNK_GROWTH]
## to grow and a random number of blocks until the branches, from
## [constant MIN_TRUNK_BRANCH] to as many as leaves the branches at least 1
## block long.
##
## [param cell]: The cell, inside the grid.
## [param rules]: The block rules, with the grid and the water.
static func plant_branching(cell: Vector3i, rules: BlockRules) -> void:
	var rng := _random_for(cell)
	_grow_wood(cell, TRUNK_GROWTH, rng.randi_range(MIN_TRUNK_BRANCH, TRUNK_GROWTH - 2), rules)


## Grows each tree by one block: a trunk block where the branch is due grows
## the branch, and every block with an empty cell next in its direction grows
## into it.
##
## [param cells]: The cells holding wood.
## [param rules]: The block rules, with the grid and the water.
##
## Returns: True if any block grew.
func update(cells: Array[Vector3i], rules: BlockRules) -> bool:
	var growths := rules.grid.get_state_each(cells, GROWTH_STATE)
	var branches := rules.grid.get_state_each(cells, BRANCH_STATE)
	var changed := false
	for i in cells.size():
		var branch := branches[i]
		if branch == 0:
			changed = _grow_branches(cells[i], growths[i], rules) or changed
			branch = NO_BRANCH
		changed = _grow_line(cells[i], growths[i], branch, rules) or changed
	return changed


## Grows the next block of a trunk or branch into the empty cell next in its
## direction: wood with one less to grow, or at the end a leaf.
##
## [param cell]: The wood block.
## [param growth]: Its blocks still to grow.
## [param branch]: Its branch state.
## [param rules]: The block rules, with the grid and the water.
##
## Returns: True if a block grew.
func _grow_line(cell: Vector3i, growth: int, branch: int, rules: BlockRules) -> bool:
	var is_branch := branch < NO_BRANCH
	var branch_code := FIRST_BRANCH_DIRECTION - branch
	var steps_up := not is_branch or branch_code >= STEP_UP_CODE
	var side_index := branch_code % STEP_UP_CODE
	var next := cell + (UP if steps_up else SIDE_OFFSETS[side_index])
	if not rules.grid.contains(next) or rules.grid.get_block(next) != BlockType.EMPTY:
		return false
	if growth == 0:
		LeafBlock.grow(next, BRANCH_LEAF_SPREAD if is_branch else TOP_LEAF_SPREAD, rules)
	elif is_branch:
		_grow_wood(next, growth - 1, FIRST_BRANCH_DIRECTION - side_index - (0 if steps_up else STEP_UP_CODE), rules)
	else:
		_grow_wood(next, growth - 1, branch - 1 if branch > 0 else NO_BRANCH, rules)
	return true


## Starts 1 to [constant MAX_BRANCHES] branches from a trunk block toward
## random different sides, each as long as the trunk above the block less 1
## and stepping up next, and marks the block branched.
##
## [param cell]: The trunk block.
## [param growth]: Its blocks still to grow.
## [param rules]: The block rules, with the grid and the water.
##
## Returns: True if any branch's first block grew.
func _grow_branches(cell: Vector3i, growth: int, rules: BlockRules) -> bool:
	rules.grid.set_state(cell, BRANCH_STATE, NO_BRANCH)
	var branch_length := growth - 1
	if branch_length <= 0:
		return false
	var rng := _random_for(cell)
	var direction_indices := [0, 1, 2, 3]
	for i in range(direction_indices.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, i)
		var swapped: int = direction_indices[i]
		direction_indices[i] = direction_indices[swap_index]
		direction_indices[swap_index] = swapped
	var changed := false
	for direction_index in direction_indices.slice(0, rng.randi_range(1, MAX_BRANCHES)):
		var first: Vector3i = cell + SIDE_OFFSETS[direction_index]
		if rules.grid.contains(first) and rules.grid.get_block(first) == BlockType.EMPTY:
			_grow_wood(first, branch_length - 1, FIRST_BRANCH_DIRECTION - direction_index - STEP_UP_CODE, rules)
			changed = true
	return changed


## A random number generator seeded from a cell, the same for the same cell.
##
## [param cell]: The cell.
##
## Returns: The generator.
static func _random_for(cell: Vector3i) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell)
	return rng


## Puts a wood block into a cell.
##
## [param cell]: The cell, inside the grid.
## [param growth]: Its blocks still to grow.
## [param branch]: Its branch state.
## [param rules]: The block rules, with the grid and the water.
static func _grow_wood(cell: Vector3i, growth: int, branch: int, rules: BlockRules) -> void:
	BlockType.place(rules.grid, rules.water, cell, BlockType.WOOD)
	rules.grid.set_state(cell, GROWTH_STATE, growth)
	rules.grid.set_state(cell, BRANCH_STATE, branch)
