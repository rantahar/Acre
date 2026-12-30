# UI

Turns mouse and keyboard into orders on the grid, and moves the view.

## API

- `UI`: a node (`ui.tscn`) with the camera and the tools.
  - `control(world)`: starts the camera and the tools on a world.
  - `orders_changed`: signal, emitted after orders were added or deleted.
  - `preview_changed(cells, order, type)`: signal, the cells a click would change
    now and the order they would get.

Internal: everything else. `OrderTools` is the buttons, `DragTool` and `RecipeTool`
the tools, `OrbitCamera` the camera.

## Uses

native, world. Not stewards/ or map_renderer/.
