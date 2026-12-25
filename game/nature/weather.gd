class_name Weather
extends Node3D
## Showers over the village: grey light, wet ground and falling rain. Only to look at, no rule reads it.
## When it rains follows from the age of the village, so a loaded village has the weather it was saved with.

const DROPS := 1600

var _rain: MultiMeshInstance3D
var _paint: ShaderMaterial


static func rules() -> Dictionary:
	return GameData.read_json("res://data/common/day.json")["weather"]


static func rain_at(seconds: float, r: Dictionary) -> float:
	## 0 dry .. 1 pouring. r: rules(). One shower at most in every stretch of "every" minutes, at its own moment.
	var every := float(r["every"]) * 60.0
	var n := floorf(seconds / every)
	if n < 1.0 or fposmod(sin(n * 78.233) * 43758.5453, 1.0) > float(r["chance"]):
		return 0.0
	var long := float(r["minutes"]) * 60.0
	var from := (every - long) * fposmod(sin(n * 12.9898) * 43758.5453, 1.0)
	var t := (seconds - n * every - from) / long
	return smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.75, 1.0, t)) if t > 0.0 and t < 1.0 else 0.0


func _init() -> void:
	name = "Weather"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = DROPS
	for i in DROPS:
		mm.set_instance_transform(i, Transform3D())
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://nature/rain.gdshader")
	_rain = MultiMeshInstance3D.new()
	_rain.multimesh = mm
	_rain.material_override = _paint
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.custom_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 400, 4000))
	_rain.visible = false
	add_child(_rain)


func _ready() -> void:
	Graphics.follow(self)


func apply_quality() -> void:
	_rain.multimesh.visible_instance_count = int(DROPS * float(Graphics.of("rain")))


func show_rain(much: float, middle: Vector3, distance: float, day: DayCycle) -> void:
	## middle: what the camera looks at, distance metres away.
	_rain.visible = much > 0.01
	day.overcast = much
	RenderingServer.global_shader_parameter_set("rain", much)
	_paint.set_shader_parameter("middle", middle - Vector3(0, 1, 0))
	_paint.set_shader_parameter("box", clampf(distance * 1.7, 30.0, 160.0))
	_paint.set_shader_parameter("high", clampf(distance * 0.9, 18.0, 90.0))


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("rain", 0.0)
