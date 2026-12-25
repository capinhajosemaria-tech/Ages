class_name CityBuilding
extends RefCounted
## One building of the village: what it is, where it stands and how its work goes.

var id := 0
var kind: Dictionary = {}
var at := Vector2.ZERO
## The way its door faces (radians; 0 looks north, turning east).
var angle := 0.0
## Seconds of a full crew's work done; it stands when this reaches the kind's "build".
var built := 0.0
## False when the player has stopped the work here.
var open := true
## The player wants hands here before the others.
var first := false
## Who works here now: builders while it goes up, then those at its posts.
var workers := 0
## How far a fire has come, 0 (none) .. 1 (burned down).
var fire := 0.0
## Work done on the next good to come out, and wood cut from the tree being felled.
var felled := 0.0
## Joined to the Chieftain's hut by road.
var linked := false
## Share (0..1) of the trees it wants that stand around it.
var woods := 1.0
## The trees within its reach, standing or not (their numbers in CityMap); filled by CityWork.
var grove := PackedInt32Array()
## Seconds left on the group of warriors in training; 0 = none.
var training := 0.0
## The troop it is training.
var trainee := ""


func size() -> Vector2:
	return Vector2(float(kind["size"][0]), float(kind["size"][1]))


func front() -> Vector2:
	## The way out of the door.
	return Vector2(0, -1).rotated(angle)


func door() -> Vector2:
	return at + front() * size().y * 0.5


func crew() -> int:
	## How many builders it takes to go up at full pace.
	return maxi(1, int(kind.get("crew", 2)))


func to_road(a: Vector2, b: Vector2) -> float:
	## Metres from its nearest wall to a stretch of road.
	var c := corners()
	var d := INF
	for i in 4:
		var two := Geometry2D.get_closest_points_between_segments(c[i], c[(i + 1) % 4], a, b)
		d = minf(d, two[0].distance_to(two[1]))
	return d


func done() -> bool:
	return built >= float(kind.get("build", 0))


func corners(grow := 0.0) -> PackedVector2Array:
	var h := size() * 0.5 + Vector2(grow, grow)
	return PackedVector2Array([at + Vector2(-h.x, -h.y).rotated(angle), at + Vector2(h.x, -h.y).rotated(angle),
		at + Vector2(h.x, h.y).rotated(angle), at + Vector2(-h.x, h.y).rotated(angle)])


func holds(p: Vector2) -> bool:
	var q := (p - at).rotated(-angle).abs()
	return q.x <= size().x * 0.5 and q.y <= size().y * 0.5
