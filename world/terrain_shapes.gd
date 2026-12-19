## Terrain shapes: smooth height functions for the kinds of map.
##
## Each function returns a Callable from a column position (Vector2) to the
## rock height there. Random choices are drawn when the shape is made.
class_name TerrainShapes
extends RefCounted


## Plane rising across the map in a random direction.
##
## [param size]: Map size in columns.
## [param base]: Height at the lowest corner.
## [param rise]: Rise from the lowest to the highest corner.
## [param rng]: Random source.
##
## Returns: The height function.
static func slope(size: Vector2, base: float, rise: float, rng: RandomNumberGenerator) -> Callable:
	var direction := Vector2.from_angle(rng.randf() * TAU)
	var centre := size / 2.0
	var span := absf(direction.x) * size.x + absf(direction.y) * size.y
	return func(point: Vector2) -> float:
		return base + rise * (0.5 + (point - centre).dot(direction) / span)


## Ground rising toward a random edge as base + height * t * t, with t going
## from 1 at the edge to 0 at [param reach] of the way across.
##
## [param size]: Map size in columns.
## [param base]: Height of the flat ground.
## [param height]: Rise at the edge.
## [param reach]: How far across the slope reaches, as a fraction of the map.
## [param rng]: Random source.
##
## Returns: The height function.
static func hillside(
	size: Vector2, base: float, height: float, reach: float, rng: RandomNumberGenerator
) -> Callable:
	var edge := rng.randi_range(0, 3)
	return func(point: Vector2) -> float:
		var distances := [point.x / size.x, point.y / size.y, 1.0 - point.x / size.x, 1.0 - point.y / size.y]
		var t: float = maxf(0.0, 1.0 - distances[edge] / reach)
		return base + height * t * t


## Flat ground with one Gaussian hill in the middle half of the map.
##
## [param size]: Map size in columns.
## [param base]: Height of the flat ground.
## [param peak]: Range of the peak height above [param base].
## [param width]: Range of the Gaussian sigma, in columns.
## [param rng]: Random source.
##
## Returns: The height function.
static func hill(
	size: Vector2, base: float, peak: Vector2i, width: Vector2, rng: RandomNumberGenerator
) -> Callable:
	var centre := Vector2(rng.randf_range(0.25, 0.75) * size.x, rng.randf_range(0.25, 0.75) * size.y)
	var hill_peak := rng.randi_range(peak.x, peak.y)
	var sigma := rng.randf_range(width.x, width.y)
	return func(point: Vector2) -> float:
		return base + hill_peak * exp(-point.distance_squared_to(centre) / (2.0 * sigma * sigma))
