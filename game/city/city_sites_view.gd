class_name CitySitesView
extends Node3D
## The places the scout has found (CitySites), each with its model: a ring of old stones, or a bandit
## camp, whose fire is out and whose banner is down once it has been cleared.

var _sim: CitySim
var _ground: CityGround
## Site id -> its MeshInstance3D; the model it shows is in its meta "model".
var _shown: Dictionary = {}


func setup(city: CitySim, ground: CityGround) -> void:
	name = "Sites"
	_sim = city
	_ground = ground


static func model(s: Dictionary) -> String:
	if s["kind"] == "ruins":
		return "tribal/ruins"
	if s["kind"] == "deposit":
		return "tribal/stone_outcrop"
	return "tribal/bandit_camp_empty" if s["done"] else "tribal/bandit_camp"


func refresh() -> void:
	for s: Dictionary in _sim.sites.list:
		if not s["found"]:
			continue
		var want := model(s)
		var mi: MeshInstance3D = _shown.get(s["id"])
		if mi != null and mi.get_meta("model") == want:
			continue
		if mi != null:
			mi.queue_free()
		mi = MeshInstance3D.new()
		mi.mesh = Painted.mesh(want)
		mi.set_meta("model", want)
		var at: Vector2 = s["at"]
		mi.position = Vector3(at.x, _ground.height(at), at.y)
		add_child(mi)
		Hearth.light_up(mi, want)
		_shown[s["id"]] = mi
