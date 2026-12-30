# Tests

Headless checks, one script per subject. Each prints `ok` or `FAIL` lines and
exits with code 1 if any check fails:

    godot --headless --path . --script res://tests/check_orders.gd

Nothing uses this folder.
