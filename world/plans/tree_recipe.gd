## Tree recipe: a plus sign of dirt blocks.
##
## Once its middle is watered the dirt turns green, and the middle grows a small
## tree ([GreenBlock]).
class_name TreeRecipe
extends Recipe


## Creates the recipe.
func _init() -> void:
	recipe_name = "Small tree"
	blocks[Vector3i.ZERO] = BlockType.BROWN
	for offset in Block.SIDE_OFFSETS:
		blocks[offset] = BlockType.BROWN
