#!/usr/bin/env bash
# Run Godot from the host through the moat container.
#
# Godot 4.8 is installed in the moat fake home (~/.local/opt/godot-4.8,
# linked as ~/.local/bin/godot), not on the host system. All arguments go
# to Godot, e.g.:
#   ./run-godot.sh -e --path .      # open the editor on this project
#   ./run-godot.sh --headless --version
exec moat run --name claude godot "$@"
