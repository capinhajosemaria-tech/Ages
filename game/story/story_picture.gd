class_name StoryPicture
extends Control
## One painting of the story, filling the screen, with a view that moves slowly over it.

var picture: Texture2D
## Middle of the view (0..1 of the painting) and how close it is (1: the painting just fills the screen).
var view := Vector3(0.5, 0.5, 1.0):
	set(v):
		view = v
		queue_redraw()


func _init(painting: Texture2D, from: Vector3) -> void:
	picture = painting
	view = from
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var whole := picture.get_size()
	var k := maxf(size.x / whole.x, size.y / whole.y) * maxf(1.0, view.z)
	var shown := size / k
	var at := (Vector2(view.x, view.y) * whole - shown * 0.5).clamp(Vector2.ZERO, whole - shown)
	draw_texture_rect_region(picture, Rect2(Vector2.ZERO, size), Rect2(at, shown))
