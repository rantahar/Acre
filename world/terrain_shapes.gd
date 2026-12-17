## Terrain shapes: smooth height functions for the kinds of map.
##
## Each function returns a Callable taking a column position (Vector2) and
## returning the rock height there as a float.
class_name TerrainShapes
extends RefCounted


## Plane rising by `rise` across the map in a random direction.
static func slope(size: Vector2, base: float, rise: float, rng: RandomNumberGenerator) -> Callable:
	var direction := Vector2.from_angle(rng.randf() * TAU)
	var centre := size / 2.0
	var span := absf(direction.x) * size.x + absf(direction.y) * size.y
	return func(point: Vector2) -> float:
		return base + rise * (0.5 + (point - centre).dot(direction) / span)


## Ground rising steeply toward a mountain range along a random edge.
##
## Args:
##   size: Map size in columns.
##   base: Height away from the mountains.
##   height: Extra height at the mountain edge.
##   reach: Fraction of the map the mountain slope reaches across.
##   rng: Random source.
static func hillside(
	size: Vector2, base: float, height: float, reach: float, rng: RandomNumberGenerator
) -> Callable:
	var edge := rng.randi_range(0, 3)
	return func(point: Vector2) -> float:
		var distances := [point.x / size.x, point.y / size.y, 1.0 - point.x / size.x, 1.0 - point.y / size.y]
		var t: float = maxf(0.0, 1.0 - distances[edge] / reach)
		return base + height * t * t


## Flat ground with one Gaussian hill somewhere in the middle half of the map.
##
## Args:
##   size: Map size in columns.
##   base: Height of the flat ground.
##   peak: Range of hill heights, inclusive.
##   width: Range of hill widths (Gaussian sigma, in columns).
##   rng: Random source.
static func hill(
	size: Vector2, base: float, peak: Vector2i, width: Vector2, rng: RandomNumberGenerator
) -> Callable:
	var centre := Vector2(rng.randf_range(0.25, 0.75) * size.x, rng.randf_range(0.25, 0.75) * size.y)
	var hill_peak := rng.randi_range(peak.x, peak.y)
	var sigma := rng.randf_range(width.x, width.y)
	return func(point: Vector2) -> float:
		return base + hill_peak * exp(-point.distance_squared_to(centre) / (2.0 * sigma * sigma))
