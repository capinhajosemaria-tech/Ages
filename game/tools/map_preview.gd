extends SceneTree
## Top-down picture of every battle map with its scenario armies, to check a layout without the game.
## godot --headless --path game -s res://tools/map_preview.gd -- <out_dir>
## Shades: height (darker = lower), cliffs dark grey, deep water blue, fords light blue, bridges brown,
## woods green, walls/rocks/huts/towers black; your groups blue, the enemy's red; the deploy lines dashed.



func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://previews"
	DirAccess.make_dir_recursive_absolute(out)
	var d := GameData.load_all()
	var scen := {}
	for sc: Dictionary in GameData.read_json("res://data/common/scenarios.json").get("scenarios", []):
		scen[sc["map"]] = sc
	for m: Dictionary in GameData.read_json("res://data/common/battle_maps.json")["maps"]:
		var setup := GameData.read_json("res://data/" + String(m["file"]))
		if scen.has(m["id"]):
			var sc: Dictionary = scen[m["id"]]
			setup["teams"] = [{"groups": sc["teams"][0]}, {"groups": sc["teams"][1]}]
		var sim := BattleSim.create(d, setup)
		var t := sim.terrain
		var px := int(clampf(480.0 / t.size * 2.0, 2.0, 6.0))
		var n := int(t.size) * px
		var img := Image.create(n, n, false, Image.FORMAT_RGB8)
		var lo := INF
		var hi := -INF
		for iz in range(0, n, 4):
			for ix in range(0, n, 4):
				var h := t.ground_height(_world(t, ix, iz, px))
				lo = minf(lo, h)
				hi = maxf(hi, h)
		for iz in n:
			for ix in n:
				var p := _world(t, ix, iz, px)
				var k := clampf((t.ground_height(p) - lo) / maxf(hi - lo, 0.1), 0.0, 1.0)
				var c := Color(0.42, 0.5, 0.3).lerp(Color(0.82, 0.8, 0.62), k)
				if t.in_forest(p):
					c = c.lerp(Color(0.1, 0.32, 0.1), 0.6)
				if t.is_cliff(p):
					c = Color(0.3, 0.29, 0.28)
				if t.is_bridge(p):
					c = Color(0.55, 0.35, 0.15)
				elif t.is_deep(p):
					c = Color(0.15, 0.3, 0.6)
				elif t.is_ford(p):
					c = Color(0.45, 0.65, 0.85)
				if t.is_blocked(p):
					c = Color(0.05, 0.05, 0.05)
				img.set_pixel(ix, iz, c)
		for ix in range(0, n, 6):
			for line: float in [sim.deploy_line, sim.enemy_deploy_line()]:
				var iz := int((line + t.half()) * px)
				if iz >= 0 and iz < n:
					img.fill_rect(Rect2i(ix, iz, 3, 2), Color(1, 1, 1))
		for g in sim.groups:
			var col := Color(0.15, 0.35, 1.0) if g.team == BattleSim.PLAYER else Color(0.95, 0.15, 0.1)
			for s in g.soldiers:
				var ix := int((s.pos.x + t.half()) * px)
				var iz := int((s.pos.y + t.half()) * px)
				img.fill_rect(Rect2i(ix - 1, iz - 1, 3, 3), col)
		var path := out.path_join(String(m["id"]) + ".png")
		img.save_png(path)
		print("%s  %d m  -> %s" % [m["name"], int(t.size), path])
	quit()


func _world(t: BattleTerrain, ix: int, iz: int, px: int) -> Vector2:
	return Vector2(-t.half() + (ix + 0.5) / px, -t.half() + (iz + 0.5) / px)
