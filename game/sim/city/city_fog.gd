class_name CityFog
extends RefCounted
## What the player has seen of the map: a square grid of cells, known (1) or not (0). Pure rules. The
## village starts with a small known area round the Chieftain's Hut; every building shows what is round it.
## Nothing is built beyond what is known (CitySim.place_problem).

## Size (m) of one cell of the grid.
const CELL := 5.0

var size := 0.0
var n := 0
var version := 0
var _known := PackedByteArray()


func _init(map_size: float) -> void:
	size = map_size
	n = int(ceilf(map_size / CELL))
	_known.resize(n * n)
	_known.fill(0)


func reveal(c: Vector2, r: float) -> void:
	## Makes known every cell within r metres of c.
	var lo := cell_of(c - Vector2.ONE * r)
	var hi := cell_of(c + Vector2.ONE * r)
	var changed := false
	for iz in range(maxi(lo.y, 0), mini(hi.y, n - 1) + 1):
		for ix in range(maxi(lo.x, 0), mini(hi.x, n - 1) + 1):
			var at := (Vector2(ix, iz) + Vector2.ONE * 0.5) * CELL - Vector2.ONE * size * 0.5
			if at.distance_to(c) <= r and _known[iz * n + ix] == 0:
				_known[iz * n + ix] = 1
				changed = true
	if changed:
		version += 1


func seen(p: Vector2) -> bool:
	var i := cell_of(p)
	if i.x < 0 or i.y < 0 or i.x >= n or i.y >= n:
		return false
	return _known[i.y * n + i.x] == 1


func any_seen(area: Rect2) -> bool:
	## True when some part of the area is known.
	var lo := cell_of(area.position).max(Vector2i.ZERO)
	var hi := cell_of(area.end).min(Vector2i.ONE * (n - 1))
	for iz in range(lo.y, hi.y + 1):
		for ix in range(lo.x, hi.x + 1):
			if _known[iz * n + ix] == 1:
				return true
	return false


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(((p + Vector2.ONE * size * 0.5) / CELL).floor())


func picture() -> PackedByteArray:
	## One byte a cell: 255 known, 0 not. For the picture the ground's shader reads.
	var out := PackedByteArray()
	out.resize(n * n)
	for i in n * n:
		out[i] = 255 if _known[i] == 1 else 0
	return out


func to_text() -> String:
	## All that is known, small enough for a save.
	return Marshalls.raw_to_base64(_known.compress(FileAccess.COMPRESSION_DEFLATE))


func load_text(t: String) -> void:
	## Adds what a save knew. Another size of map is passed over.
	var was := Marshalls.base64_to_raw(t).decompress(_known.size(), FileAccess.COMPRESSION_DEFLATE)
	if was.size() != _known.size():
		return
	for i in was.size():
		if was[i] == 1:
			_known[i] = 1
	version += 1
