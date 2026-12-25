class_name CityScout
extends RefCounted
## The scout: one man the player walks over the land. He shows the fog round him as he goes. Pure rules:
## order() says why he can't go somewhere, walk(dt) moves him on.

## Where he stands and where he is going.
var at := Vector2.ZERO
var to := Vector2.ZERO
var moving := false
var speed := 7.0
var see := 35.0
var reach := 22.0


func order(map: CityMap, p: Vector2) -> String:
	## "" when he is sent, or the reason why not.
	if absf(p.x) > map.half() or absf(p.y) > map.half():
		return "Beyond the map"
	if map.to_water(p) <= CityMap.SHORE:
		return "The scout can't walk on water"
	var n := maxi(1, int(ceil(at.distance_to(p) / 4.0)))
	for i in range(1, n + 1):
		if map.to_water(at.lerp(p, float(i) / n)) <= CityMap.SHORE:
			return "No way there by land"
	to = p
	moving = true
	return ""


func walk(dt: float, fog: CityFog) -> void:
	## Moves him on, and shows the fog round where he is.
	if moving:
		var left := speed * dt
		if at.distance_to(to) <= left:
			at = to
			moving = false
		else:
			at = at.move_toward(to, left)
	fog.reveal(at, see)


func stop() -> void:
	moving = false
	to = at
