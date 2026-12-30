# Plans

Orders to change the map, given by the player and by stewards. The orders are
stored on the grid (`BlockGrid.set_order`); stewards carry them out.

## API

- `Orders.PLAYER_PRIORITY`, `Orders.AUTOMATIC_PRIORITY`: the priorities.
- `Orders.available_types(grid)`: block types that can be ordered built now.
- `Recipe`: a set of blocks ordered together, with `recipe_name` and `blocks`
  (offset to block type, front toward -y).
  - `Recipe.all()`: the recipes in the player's menu.
  - `Recipe.turns_toward(from, toward)`: quarter turns that face it that way.
  - `placed_at(cell, quarter_turns)`: its blocks as cell to block type.
  - `Recipe.order(grid, placed_blocks, priority)`: orders those blocks built.
- `HouseRecipe.basic()`, `basic_with_stairs()`, `good()`, and `TreeRecipe.new()`:
  the recipes.

## Uses

native, world/blocks.
