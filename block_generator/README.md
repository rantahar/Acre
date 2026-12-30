# Block generator

Developer script that saves one mesh per block type in assets/blocks/. Run it
after adding a block type or changing the block shape:

    godot --headless --path . --script res://block_generator/generate_block_meshes.gd

The game uses only the saved meshes, not this folder.
