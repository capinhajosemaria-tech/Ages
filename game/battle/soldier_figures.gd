class_name SoldierFigures
extends RefCounted
## Soldier figures, 0.1.26 (zé: simple, readable figures with simple animations, Bad North-like
## in spirit, STRATA's own look). Chunky low-poly bodies with a big head, real arms and legs on
## joints, thin black outlines (TroopModels.mat). y up, the soldier faces -z.
## pose(fig, name, t): "idle", "walk", "attack", "block", "wall", "fall" (t = 0..1 through the move).

const SKIN := Color(0.86, 0.66, 0.5)
const HAIR := Color(0.32, 0.2, 0.12)
const FUR := Color(0.42, 0.3, 0.2)
const HIDE := Color(0.62, 0.46, 0.3)
const WOOD := Color(0.5, 0.35, 0.2)
const STONE := Color(0.5, 0.5, 0.52)
const LEAF := Color(0.33, 0.45, 0.22)


static func _m(c: Color) -> StandardMaterial3D:
	return TroopModels.mat(c)


static func _add(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot := Vector3.ZERO, scale := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _m(c)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scale
	parent.add_child(mi)
	return mi


static func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.position = pos
	parent.add_child(j)
	return j


static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


static func _cyl(top: float, bottom: float, h: float, seg := 7) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _ball(r: float, seg := 8, rings := 5) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = rings
	return s


static func build(unit_id: String, team: Color) -> Dictionary:
	var root := Node3D.new()
	var hips := _joint(root, Vector3(0, 0.42, 0))
	var legs: Array[Node3D] = []
	var arms: Array[Node3D] = []
	var trousers := FUR if unit_id == "spear_warrior" else HIDE.darkened(0.25)
	for side in [-1.0, 1.0]:
		var leg := _joint(hips, Vector3(0.1 * side, 0, 0))
		_add(leg, _cyl(0.075, 0.065, 0.32, 6), trousers, Vector3(0, -0.17, 0))
		_add(leg, _box(Vector3(0.13, 0.08, 0.2)), FUR.darkened(0.35), Vector3(0, -0.37, -0.03))  # foot
		legs.append(leg)
	var torso := _joint(hips, Vector3(0, 0.02, 0))
	# Body: a short barrel in the team colour (tunic), a belt, and a cape on the back.
	_add(torso, _cyl(0.2, 0.24, 0.46, 8), team, Vector3(0, 0.24, 0))
	_add(torso, _cyl(0.245, 0.25, 0.07, 8), HIDE.darkened(0.3), Vector3(0, 0.05, 0))
	var head := _joint(torso, Vector3(0, 0.62, 0))
	_add(head, _ball(0.2), SKIN, Vector3.ZERO)
	_add(head, _box(Vector3(0.05, 0.06, 0.06)), SKIN.darkened(0.08), Vector3(0, -0.02, -0.2))  # nose
	for side in [-1.0, 1.0]:
		var arm := _joint(torso, Vector3(0.27 * side, 0.4, 0))
		_add(arm, _cyl(0.06, 0.055, 0.34, 6), SKIN if unit_id != "hunter" else LEAF.darkened(0.15), Vector3(0, -0.16, 0))
		_add(arm, _ball(0.065, 6, 4), SKIN, Vector3(0, -0.36, 0))  # hand
		arms.append(arm)
	var weapon := _joint(arms[1], Vector3(0, -0.36, 0))
	var offhand := _joint(arms[0], Vector3(0, -0.34, -0.04))
	match unit_id:
		"spear_warrior":
			_add(head, _ball(0.215, 8, 4), FUR, Vector3(0, 0.07, 0.02), Vector3.ZERO, Vector3(1, 0.62, 1))  # fur cap
			_add(head, _box(Vector3(0.26, 0.16, 0.1)), HAIR, Vector3(0, -0.13, -0.13))  # beard
			_add(torso, _cyl(0.23, 0.29, 0.14, 8), FUR, Vector3(0, 0.47, 0))  # fur collar
			_add(torso, _box(Vector3(0.42, 0.5, 0.05)), team.darkened(0.35), Vector3(0, 0.22, 0.24), Vector3(0.12, 0, 0))  # cape
			_add(weapon, _cyl(0.025, 0.025, 2.0, 5), WOOD, Vector3(0, 0, 0), Vector3(PI * 0.5, 0, 0))
			_add(weapon, _cyl(0.0, 0.06, 0.2, 4), STONE, Vector3(0, 0, -1.08), Vector3(-PI * 0.5, 0, 0))
			weapon.rotation = Vector3(0, 0, 0)
			var sh := _joint(offhand, Vector3(0, 0, -0.05))
			_add(sh, _cyl(0.36, 0.36, 0.06, 12), WOOD, Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
			_add(sh, _cyl(0.3, 0.3, 0.065, 12), team.lightened(0.1), Vector3(0, 0, -0.004), Vector3(PI * 0.5, 0, 0))
			_add(sh, _box(Vector3(0.07, 0.6, 0.07)), WOOD.darkened(0.15), Vector3(0, 0, -0.01))  # stripe
			_add(sh, _ball(0.08, 6, 4), STONE, Vector3(0, 0, -0.04))  # boss
		"slinger":
			_add(head, _ball(0.205, 8, 4), HAIR, Vector3(0, 0.05, 0.03), Vector3.ZERO, Vector3(1, 0.7, 1))  # hair
			_add(head, _cyl(0.205, 0.205, 0.06, 8), team.lightened(0.2), Vector3(0, 0.07, 0))  # headband
			_add(torso, _box(Vector3(0.16, 0.14, 0.1)), HIDE, Vector3(-0.25, 0.02, 0.05))  # stone bag
			_add(weapon, _cyl(0.012, 0.012, 0.5, 4), HIDE, Vector3(0, -0.25, 0))
			_add(weapon, _ball(0.06, 6, 4), HIDE.darkened(0.2), Vector3(0, -0.5, 0))
		"hunter":
			_add(head, _cyl(0.0, 0.23, 0.36, 7), LEAF.darkened(0.25), Vector3(0, 0.2, 0.04))  # pointed hood
			_add(head, _ball(0.215, 8, 4), LEAF.darkened(0.25), Vector3(0, 0.02, 0.05), Vector3.ZERO, Vector3(1, 1, 0.9))
			_add(torso, _box(Vector3(0.5, 0.7, 0.06)), LEAF, Vector3(0, 0.15, 0.25), Vector3(0.1, 0, 0))  # cloak
			_add(torso, _cyl(0.06, 0.06, 0.45, 5), HIDE, Vector3(0.12, 0.35, 0.22), Vector3(0.35, 0, 0.2))  # quiver
			var t := TorusMesh.new()
			t.inner_radius = 0.33
			t.outer_radius = 0.36
			t.rings = 10
			t.ring_segments = 4
			_add(offhand, t, WOOD.darkened(0.2), Vector3.ZERO, Vector3(0, 0, PI * 0.5), Vector3(1, 1, 0.45))
	return {"root": root, "hips": hips, "torso": torso, "head": head, "legs": legs, "arms": arms,
		"weapon": weapon, "offhand": offhand, "unit": unit_id}


static func pose(fig: Dictionary, name: String, t := 0.0) -> void:
	var legs: Array = fig["legs"]
	var arms: Array = fig["arms"]
	var torso: Node3D = fig["torso"]
	var hips: Node3D = fig["hips"]
	var root: Node3D = fig["root"]
	var unit := String(fig["unit"])
	hips.position = Vector3(0, 0.42, 0)
	hips.rotation = Vector3.ZERO
	torso.rotation = Vector3.ZERO
	for l: Node3D in legs:
		l.rotation = Vector3.ZERO
	# Rest: shield arm forward a little, weapon arm down holding the spear level-ish.
	arms[0].rotation = Vector3(0.7, 0, 0.15)
	arms[1].rotation = Vector3(0.5, 0, 0.1)
	var w: Node3D = fig["weapon"]
	w.rotation = Vector3(-0.5, 0, 0)
	if unit == "hunter":
		arms[0].rotation = Vector3(0.4, 0, 0.1)
		arms[1].rotation = Vector3(0.2, 0, 0.1)
	match name:
		"walk":
			var s := sin(t * TAU)
			legs[0].rotation.x = -s * 0.6
			legs[1].rotation.x = s * 0.6
			hips.position.y = 0.42 + absf(cos(t * TAU)) * 0.04
			torso.rotation.z = s * 0.06
			arms[1].rotation.x = 0.5 + s * 0.25
		"attack":
			# Lunge: front foot out, body leans in, the spear thrusts.
			legs[0].rotation.x = 0.55
			legs[1].rotation.x = -0.45
			hips.position.y = 0.38
			torso.rotation.x = -0.25
			arms[1].rotation = Vector3(1.45, 0, 0.05)
			w.rotation = Vector3(-1.45, 0, 0)
			if unit == "slinger":
				arms[1].rotation = Vector3(2.8, 0, 0.3)
				w.rotation = Vector3(0, 0, 0)
			elif unit == "hunter":
				legs[0].rotation.x = 0.25
				legs[1].rotation.x = -0.25
				torso.rotation = Vector3(0, -0.5, 0)
				arms[0].rotation = Vector3(1.55, 0.5, 0)
				arms[1].rotation = Vector3(1.55, 0, 0.5)
		"block":
			legs[0].rotation.x = 0.3
			legs[1].rotation.x = -0.35
			hips.position.y = 0.39
			torso.rotation.x = 0.12
			arms[0].rotation = Vector3(1.4, 0, 0.55)
			arms[1].rotation = Vector3(0.3, 0, 0.2)
		"wall":
			# Shield wall: crouched, shield square in front, spear over the top.
			legs[0].rotation.x = 0.6
			legs[1].rotation.x = -0.5
			hips.position.y = 0.33
			torso.rotation.x = -0.15
			arms[0].rotation = Vector3(1.5, 0, 0.75)
			arms[1].rotation = Vector3(2.1, 0, 0.15)
			w.rotation = Vector3(-2.05, 0, 0)
		"fall":
			# Knocked down backwards, limbs loose.
			root.rotation.x = lerpf(0.0, 1.45, clampf(t, 0.0, 1.0))
			arms[0].rotation = Vector3(2.4, 0, 0.6)
			arms[1].rotation = Vector3(2.2, 0, 0.8)
			legs[0].rotation.x = 0.5
			legs[1].rotation.x = -0.2
			w.rotation = Vector3(-1.2, 0, 0)
	# The shield (or bow) stays upright, facing forward, whatever the arm does.
	var off: Node3D = fig["offhand"]
	off.rotation = Vector3(-arms[0].rotation.x, 0, -arms[0].rotation.z)
