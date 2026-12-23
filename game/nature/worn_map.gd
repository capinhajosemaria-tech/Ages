class_name WornMap
extends RefCounted
## A picture of where feet have worn the grass away: r roads, g yards. The land, the grass and the small
## plants all read it (land.gdshader, grass.gdshader, painted.gdshader).

## Size (m) of a square, and how far a road or yard frays out.
const SQUARE := 0.5
const FRAY := 1.3

var image: Image
var texture: ImageTexture
var _half := 0.0


func _init(size: float) -> void:
	_half = size * 0.5
	image = Image.create_empty(int(size / SQUARE), int(size / SQUARE), false, Image.FORMAT_RG8)
	texture = ImageTexture.create_from_image(image)


func clear() -> void:
	image.fill(Color(0, 0, 0))


func show_changes() -> void:
	texture.update(image)


func road(a: Vector2, b: Vector2, half_width: float) -> void:
	var edge := Vector2.ONE * (half_width + FRAY)
	_wear(a.min(b) - edge, a.max(b) + edge, 0, func(p: Vector2) -> float:
		return 1.0 - p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) / (half_width + FRAY))


func yard(at: Vector2, size: Vector2, angle: float) -> void:
	var half := size * 0.5
	var edge := Vector2.ONE * (half.length() + FRAY)
	_wear(at - edge, at + edge, 1, func(p: Vector2) -> float:
		var q := (p - at).rotated(-angle).abs() - half * 0.72
		return 1.0 - Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() / (half.x * 0.28 + FRAY))


func at(p: Vector2) -> Color:
	var n := image.get_width() - 1
	return image.get_pixelv(Vector2i(((p + Vector2.ONE * _half) / SQUARE).floor()).clampi(0, n))


func _wear(from: Vector2, to: Vector2, channel: int, how: Callable) -> void:
	## how(p) -> 0..1 for the squares between two corners; the most worn stays.
	var n := image.get_width()
	var a := Vector2i(((from + Vector2.ONE * _half) / SQUARE).floor()).clampi(0, n - 1)
	var b := Vector2i(((to + Vector2.ONE * _half) / SQUARE).ceil()).clampi(0, n - 1)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var v := float(how.call(Vector2(x + 0.5, y + 0.5) * SQUARE - Vector2.ONE * _half))
			if v > 0.0:
				var c := image.get_pixel(x, y)
				c[channel] = maxf(c[channel], minf(v, 1.0))
				image.set_pixel(x, y, c)
