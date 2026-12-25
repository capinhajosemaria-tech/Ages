class_name BattlePuffs
extends Node3D
## What a battle throws up: dust under running feet, the flash of a blow, sparks off a shield, clods and
## splashes where a missile lands, and the arrows that stay in the ground. Two things to draw, whatever
## their number: the oldest make way for the newest.

enum {DUST, BLOW, SPARK, CLOD, SPLASH}
const MOST := 320
const ARROWS := 180

var _clock := 0.0
var _next := 0
var _puffs: MultiMesh
var _paint: ShaderMaterial
var _arrows: MultiMesh
var _stuck := 0


func _init() -> void:
	name = "Puffs"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://nature/puff.gdshader")
	_puffs = _many(quad, _paint, MOST, true)
	_arrows = _many(_arrow(), TroopModels.mat(Color(0.5, 0.38, 0.24)), ARROWS, false)


func _many(mesh: Mesh, paint: Material, most: int, own: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = own
	mm.mesh = mesh
	mm.instance_count = most
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = paint
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 80, 400))
	add_child(mi)
	return mm


func go_on(dt: float) -> void:
	_clock += dt
	_paint.set_shader_parameter("clock", _clock)


func puff(kind: int, at: Vector3, size: float) -> void:
	_puffs.set_instance_transform(_next, Transform3D(Basis(), at))
	_puffs.set_instance_custom_data(_next, Color(_clock, kind, size, randf()))
	_puffs.visible_instance_count = maxi(_puffs.visible_instance_count, _next + 1)
	_next = (_next + 1) % MOST


func feet(at: Vector3, speed: float, wet: bool, dt: float) -> void:
	## A man on the move, once a frame: now and then his feet throw something up.
	if speed < 1.0 or randf() > dt * (1.4 if speed < 2.6 else 4.5) * float(Graphics.of("dust")):
		return
	puff(SPLASH if wet else DUST, at + Vector3(0, 0.15, 0), 0.35 if wet else randf_range(0.35, 0.6) * (0.75 if speed < 2.6 else 1.15))


func land(at: Vector3, way: Vector3, arrow: bool, wet: bool) -> void:
	## A missile comes down at a point of the ground, flying along way.
	puff(SPLASH if wet else CLOD, at + Vector3(0, 0.12, 0), 0.4)
	if arrow and not wet and way.length_squared() > 0.001:
		var turn := Basis.looking_at(way.normalized() + Vector3(0, -0.25, 0), Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT)
		_arrows.set_instance_transform(_stuck % ARROWS, Transform3D(turn, at))
		_stuck += 1
		_arrows.visible_instance_count = mini(_stuck, ARROWS)


static func _arrow() -> ArrayMesh:
	## An arrow stuck by its head at the origin, its shaft towards +z.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := func(size: Vector3, z: float) -> void:
		var b := BoxMesh.new()
		b.size = size
		st.append_from(b, 0, Transform3D(Basis(), Vector3(0, 0, z)))
	box.call(Vector3(0.03, 0.03, 0.75), 0.3)
	box.call(Vector3(0.13, 0.01, 0.16), 0.6)
	box.call(Vector3(0.01, 0.13, 0.16), 0.6)
	return st.commit()
