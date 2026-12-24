class_name BattleAIDefence
extends BattleAIMoves
## Holding ground: reading the ways in, posting groups on them, plugging holes. See BattleAIMoves.


func _think_defence(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup]) -> void:
	## Hold the place (zé, 2026-12-08): find where the enemy will come in, put the melee troops on the
	## entrances that matter (only the main one when there are too few men for all), keep a reserve,
	## and when the enemy gets inside send the reserve, or men thinned out of a quiet post, to plug it.
	if _core == Vector2.INF:
		var c := Vector2.ZERO
		for g in mine:
			c += g.anchor
		_core = c / mine.size()
		_core = _better_ground(sim, _core, foes)
		_core_r = 8.0
		for g in mine:
			_core_r = maxf(_core_r, g.anchor.distance_to(_core) + 3.0)
	if sim.time >= _next_defence:
		_next_defence = sim.time + float(sim.rules.get("ai_defence_replan", 5.0))
		_plan_defence(sim, mine, foes)
	_patch_holes(sim, mine, foes)
	for g in mine:
		_think_defender(sim, g, foes)


func _better_ground(sim: BattleSim, at: Vector2, foes: Array[BattleGroup]) -> Vector2:
	## A defender set down against its own map edge has nothing behind it to hold there: it moves up
	## to the best ground a little way out toward the enemy (zé, 2026-12-09: the AI sat in the corner).
	var t := sim.terrain
	var edge := t.half() - absf(at.y)
	if edge > float(sim.rules.get("ai_edge_room", 30)) or foes.is_empty():
		return at
	var fc := Vector2.ZERO
	for f in foes:
		fc += f.centroid()
	fc /= foes.size()
	var dir := (fc - at).normalized()
	var spots: Array = []
	for k in range(0, 8):
		for side in range(-3, 4):
			var p := at + dir * (k * 5.0) + Vector2(-dir.y, dir.x) * side * 6.0
			p = t.clamp_to_map(p, 6.0)
			if not t.walkable(p) or not t.reachable(at, p) or p.distance_to(fc) < 25.0:
				continue
			spots.append([t.height(p) * 1.5 + minf(t.half() - absf(p.y), 40.0) * 0.4 - absf(float(side)) * 0.5, p])
	return _best_not_steep(sim, spots, at, at)


func _best_not_steep(sim: BattleSim, spots: Array, from: Vector2, otherwise: Vector2) -> Vector2:
	## The spot [score, place] with the best score that is not up a steep way. The way there is dear to
	## work out, so it is asked of the best ones first (of equals, the first in the list).
	for i in spots.size():
		spots[i].append(i)
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[2] < b[2]))
	for s: Array in spots:
		if not _too_steep(sim, from, s[1]):
			return s[1]
	return otherwise


func _entry_point(sim: BattleSim, from: Vector2) -> Vector2:
	## Where a route from "from" to the core first comes within the core radius.
	if from.distance_to(_core) <= _core_r:
		return from
	var prev := from
	for p in sim.terrain.route(from, _core):
		if p.distance_to(_core) <= _core_r:
			# Walk back along the last leg to the circle.
			var a := prev
			var b := p
			for i in 12:
				var m := (a + b) * 0.5
				if m.distance_to(_core) > _core_r:
					a = m
				else:
					b = m
			return b
		prev = p
	return _core


func _choke(sim: BattleSim, from: Vector2) -> Dictionary:
	## Read the ground on the enemy's way in: walking out from our core along his route, the
	## narrowest place (a ford, a causeway, a gap between cliffs or woods) within reach of the core.
	## {"at", "out" (facing the enemy), "width"}.
	var t := sim.terrain
	var path: Array[Vector2] = [from]
	path.append_array(t.route(from, _core))
	var pts: Array[Vector2] = []
	var dirs: Array[Vector2] = []
	var walked := 0.0
	var limit := float(sim.rules.get("ai_choke_search", 45))
	# Walk the route backwards, from the core outwards, a metre at a time.
	for i in range(path.size() - 1, 0, -1):
		var a := path[i]
		var b := path[i - 1]
		var seg := a.distance_to(b)
		var k := 0.0
		while k < seg and walked < limit:
			var p := a.lerp(b, k / maxf(seg, 0.001))
			pts.append(p)
			dirs.append((b - a).normalized())
			k += 1.0
			walked += 1.0
		if walked >= limit:
			break
	# A ford: hold its bank on our side, where the enemy comes out of the water.
	if t.has_river:
		for i in pts.size():
			if t.in_river(pts[i]):
				# Square across the ford mouth on our bank, facing over the water.
				var ours := signf(_core.y - t.river_center(_core.x))
				var fx := pts[i].x
				var fw := 6.0
				var best_fd := INF
				for f: Dictionary in t.fords:
					var fd := absf(float(f["x"]) - pts[i].x)
					if fd < best_fd:
						best_fd = fd
						fx = float(f["x"])
						fw = float(f["half_width"]) * 2.0 + 2.0
				var bank := Vector2(fx, t.river_center(fx) + ours * (t.river_hw + float(sim.rules.get("ai_bank_back", 2.5))))
				return {"at": bank, "out": Vector2(0, -ours), "width": fw}
	var best := {"at": _entry_point(sim, from), "out": (from - _core).normalized(), "width": 99.0}
	var core_safe := float(sim.rules.get("ai_choke_min", 6))
	for i in pts.size():
		var p := pts[i]
		if p.distance_to(_core) < core_safe or t.in_river(p):
			continue
		var right := Vector2(-dirs[i].y, dirs[i].x)
		var w := _free_width(t, p, right)
		# Narrower wins; nearly as narrow and closer to home wins too.
		if w < float(best["width"]) - 1.0:
			best = {"at": p, "out": dirs[i], "width": w}
	return best


func _shooter_spot(sim: BattleSim, g: BattleGroup, e: Dictionary, taken: Array[Vector2]) -> Vector2:
	## High ground behind the line, with the way in inside our range, not on top of another group.
	var t := sim.terrain
	var at: Vector2 = e["at"]
	var out: Vector2 = e["out"]
	var right := Vector2(-out.y, out.x)
	var reach := float(g.unit.get("range", 20))
	var spots: Array = []
	var back := 5.0
	while back <= reach * 0.75:
		for side in range(-16, 17, 4):
			var p := at - out * back + right * float(side)
			if not t.walkable(p) or not t.reachable(p, _core) or p.distance_to(at) > reach * 0.8:
				continue
			var clash := false
			for q in taken:
				if q.distance_to(p) < 7.0:
					clash = true
			if clash:
				continue
			spots.append([t.height(p) * 1.5 - absf(back - reach * 0.45) * 0.15 - absf(float(side)) * 0.05, p])
		back += 2.0
	return _best_not_steep(sim, spots, g.anchor, at - out * 8.0)


func _plan_defence(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup]) -> void:
	# Entrances: where each enemy group's way in meets our ground, merged when close together.
	entrances.clear()
	for f in foes:
		var c := _choke(sim, f.centroid())
		var e: Vector2 = c["at"]
		var merged := false
		for x: Dictionary in entrances:
			if (x["at"] as Vector2).distance_to(e) < float(sim.rules.get("ai_entrance_merge", 12)):
				x["men"] = int(x["men"]) + f.alive_count()
				merged = true
				break
		if not merged:
			entrances.append({"at": e, "out": c["out"], "width": c["width"], "men": f.alive_count()})
	# Every river crossing near home is a way in too, even if nobody is heading there yet: it is
	# watched last, with men to spare (0.1.18: a bridge and a ford, the ford left open was a gift).
	var t := sim.terrain
	if t.has_river and not foes.is_empty():
		var ours := signf(_core.y - t.river_center(_core.x))
		for f: Dictionary in t.fords:
			var fx := float(f["x"])
			if absf(fx - _core.x) > float(sim.rules.get("ai_watch_crossings", 70)):
				continue
			var e := Vector2(fx, t.river_center(fx) + ours * (t.river_hw + float(sim.rules.get("ai_bank_back", 2.5))))
			var c := {"out": Vector2(0, -ours), "width": float(f["half_width"]) * 2.0 + 2.0}
			var known := false
			for x: Dictionary in entrances:
				if (x["at"] as Vector2).distance_to(e) < float(sim.rules.get("ai_entrance_merge", 12)):
					known = true
			if not known:
				entrances.append({"at": e, "out": c["out"], "width": c["width"], "men": 1})
	entrances.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["men"]) > int(b["men"]))
	_merge_open_ways(sim, foes)
	var melee: Array[BattleGroup] = []
	var men := 0
	for g in mine:
		if not g.is_ranged() and g.ai_role != "patch" and g.ai_role != "detach":
			melee.append(g)
			men += g.alive_count()
	if melee.is_empty() or entrances.is_empty():
		return
	# Too few men for every entrance: hold the busiest ones only.
	var per := float(sim.rules.get("ai_men_per_entrance", 8))
	var k := clampi(int(men / per), 1, mini(entrances.size(), melee.size()))
	# A reserve stays in the middle when there are men to spare.
	melee.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool: return a.alive_count() > b.alive_count())
	var reserve: BattleGroup = null
	var open_field := entrances[0].get("open", false) as bool
	if melee.size() > k and men >= per * (k + 1) and (not open_field or melee.size() >= int(sim.rules.get("ai_reserve_from", 4))):
		reserve = melee.pop_back()
	var load := []
	for i in k:
		load.append(0)
	if open_field:
		_open_line(sim, melee, entrances[0])
	for g in melee:
		if open_field:
			break
		# The entrance with the most enemy men per defender, nearest first on ties.
		var best := 0
		var best_score := -INF
		var open_left := load.has(0)
		for i in k:
			var e: Dictionary = entrances[i]
			# Every entrance we mean to hold gets a group before any gets a second one.
			if open_left and int(load[i]) > 0:
				continue
			var score: float = float(e["men"]) / (1.0 + float(load[i])) - g.anchor.distance_to(e["at"]) * 0.05
			if score > best_score:
				best_score = score
				best = i
		var first_here := int(load[best]) == 0
		load[best] = int(load[best]) + g.alive_count()
		var e: Dictionary = entrances[best]
		var at: Vector2 = e["at"]
		var out: Vector2 = e["out"]
		var spacing := float(sim.rules.get("spacing", 1.4))
		var width := float(e["width"])
		var post := at
		if first_here:
			# Close the gap from side to side: as many files as the gap is wide, the rest in depth.
			g.files = clampi(int(width / spacing) + 1, 3, g.alive_count())
		elif width < 20.0:
			# A second group backs up the first one in a narrow place...
			post = at - out * 4.0
			g.files = clampi(int(width / spacing) + 1, 3, g.alive_count())
		else:
			# ...or extends the line in a wide one.
			post = at + Vector2(-out.y, out.x) * (_line_w(sim, g) + 2.0) * (1.0 if g.id % 2 == 0 else -1.0)
		g.formation = "line"
		g.ai_post = sim.terrain.firm_toward(sim.terrain.reachable_toward(post, _core), _core)
		g.ai_post_face = out
		g.ai_role = "hold"
	var taken: Array[Vector2] = []
	for g in melee:
		taken.append(g.ai_post)
	var i_e := 0
	# Shooters back the entrances the enemy is heading for, not the ones only watched.
	var busy := 0
	for i in mini(k, entrances.size()):
		if int(entrances[i]["men"]) > 1:
			busy += 1
	busy = maxi(busy, 1)
	for g in mine:
		if g.is_ranged() and g.ai_role != "detach":
			var e2: Dictionary = entrances[i_e % busy]
			g.ai_post = _shooter_spot(sim, g, e2, taken)
			g.ai_post_face = e2["out"]
			taken.append(g.ai_post)
			i_e += 1
	if reserve != null:
		reserve.ai_post = _core
		reserve.ai_post_face = entrances[0]["out"]
		reserve.ai_role = "reserve"


var _open_at := Vector2.INF
var _open_out := Vector2.ZERO


func _merge_open_ways(sim: BattleSim, foes: Array[BattleGroup]) -> void:
	## Open ground (audit, 0.1.28): when every way in is wide and they lie side by side there is no
	## gap to close; treat them as one front facing the middle of the enemy, so the defenders draw one
	## line instead of a post per enemy group with open sides.
	if entrances.is_empty() or foes.is_empty():
		return
	var at := Vector2.ZERO
	var men := 0
	for e: Dictionary in entrances:
		if float(e["width"]) < float(sim.rules.get("ai_open_width", 22)) \
				or (e["at"] as Vector2).distance_to(entrances[0]["at"]) > float(sim.rules.get("ai_open_merge", 60)):
			return
		at += (e["at"] as Vector2) * int(e["men"])
		men += int(e["men"])
	at /= maxf(1.0, men)
	var fc := Vector2.ZERO
	for f in foes:
		fc += f.centroid()
	fc /= foes.size()
	var out := (fc - _core).normalized()
	if out == Vector2.ZERO:
		out = -sim.edge_dir(team)
	# Don't shuffle the line about for every step the enemy takes.
	if _open_at != Vector2.INF and _open_at.distance_to(at) < 8.0 and absf(_open_out.angle_to(out)) < 0.45:
		at = _open_at
		out = _open_out
	_open_at = at
	_open_out = out
	entrances = [{"at": at, "out": out, "width": 99.0, "men": men, "open": true}]


func _open_line(sim: BattleSim, melee: Array[BattleGroup], e: Dictionary) -> void:
	## One line abreast across the open front, as wide as the attacker's melee line.
	var out: Vector2 = e["out"]
	var right := Vector2(-out.y, out.x)
	var gap := float(sim.rules.get("ai_march_gap", 2.5))
	_match_width(sim, melee, right, gap)
	melee.sort_custom(func(a: BattleGroup, b: BattleGroup) -> bool: return a.anchor.dot(right) < b.anchor.dot(right))
	var need := -gap
	for g in melee:
		need += _line_w(sim, g) + gap
	var x := -need * 0.5
	for g in melee:
		var w := _line_w(sim, g)
		var post: Vector2 = (e["at"] as Vector2) + right * (x + w * 0.5)
		g.formation = "line"
		g.ai_post = _walkable_near(sim.terrain, sim.terrain.clamp_to_map(post, 3.0), _core)
		g.ai_post_face = out
		g.ai_role = "hold"
		x += w + gap


func _patch_holes(sim: BattleSim, mine: Array[BattleGroup], foes: Array[BattleGroup]) -> void:
	## An enemy group inside our ground that none of our melee troops is fighting: plug the hole.
	for f in foes:
		if f.centroid().distance_to(_core) > _core_r - 2.0:
			continue
		var met := sim.time - f.last_contact < 2.0
		for g in mine:
			if not g.is_ranged() and g.target_group == f and g.order == "attack":
				met = true
		# A foe already locked in a fight with one of our lines is no hole: splitting a post to meet it
		# only threw away the line's strength (0.1.22).
		if met:
			continue
		var plug: BattleGroup = null
		for g in mine:
			if g.ai_role == "reserve":
				plug = g
		if plug == null and float(sim.rules.get("ai_split_posts", 0)) > 0.0:
			# Thin the quietest post: half of its men go. Off since 0.1.22: half-groups sent out of the
			# line were cut down and left the post too thin (AI against AI, the defender lost on open ground).
			var quiet: BattleGroup = null
			var quiet_foes := INF
			for g in mine:
				if g.is_ranged() or g.ai_role != "hold" or g.alive_count() < int(sim.rules.get("ai_split_min", 8)):
					continue
				var near := 0
				for o in foes:
					if o.centroid().distance_to(g.anchor) < 12.0:
						near += o.alive_count()
				if near < quiet_foes:
					quiet_foes = near
					quiet = g
			if quiet != null:
				plug = sim.split_group(quiet)
				if plug != null:
					mine.append(plug)
		if plug == null:
			continue
		plug.ai_role = "patch"
		plug.ai_post = _core
		plug.ai_state = "patch"
		_attack(sim, plug, f)


func _think_defender(sim: BattleSim, g: BattleGroup, foes: Array[BattleGroup]) -> void:
	## Hold the post: missile troops shoot from it, melee troops strike whatever comes close and go back.
	if g.ai_post == Vector2.INF:
		g.ai_post = g.anchor
		g.ai_post_face = g.facing
	var guard := float(sim.rules.get("ai_guard_radius", 16))
	if style == "aggressive":
		guard *= 1.6
	elif style == "cautious":
		guard *= 0.65
	# (whoever stands behind a shut gate can't be struck)
	var near := _nearest(foes if sim.terrain.gates.is_empty() else foes.filter(func(f: BattleGroup) -> bool: return sim.terrain.joined(g.anchor, f.anchor)), g.ai_post, false)
	var near_d := near.centroid().distance_to(g.ai_post) if near != null else INF
	if g.is_ranged():
		var melee := _nearest(foes, g.anchor, true)
		if melee != null and g.anchor.distance_to(melee.anchor) < float(sim.rules.get("ai_kite_distance", 7)):
			var away := ((g.anchor - melee.anchor).normalized() - g.ai_post_face).normalized()
			sim.order_move(g, _walkable_near(sim.terrain, sim.terrain.clamp_to_map(g.anchor + away * 8.0, 3.0), g.anchor), g.ai_post_face)
			g.ai_state = "kite"
			return
		if g.order == "move":
			return
		if g.anchor.distance_to(g.ai_post) > 5.0:
			sim.order_move(g, g.ai_post, g.ai_post_face)
			g.ai_state = "return"
			return
		if g.order != "hold":
			sim.order_hold(g)
		g.ai_state = "shoot"
		var target := _nearest(foes, g.anchor, false)
		if target.centroid().distance_to(g.anchor) <= float(g.unit.get("range", 20)):
			for id in ["volley", "rapid_fire", "aimed_shot"]:
				if sim.can_use(g, id, target) == "":
					sim.use_ability(g, id, target)
					break
		return
	if g.ai_role == "patch":
		if g.order == "attack" and g.target_group != null and g.target_group.can_fight():
			return
		g.ai_role = "reserve"
	if g.ai_role in ["hold", "reserve"]:
		# Stand: the men strike whatever comes within reach of the post, nobody runs out.
		if near_d < _core_r * 0.5 + 3.0 and g.ai_role == "reserve" and near.centroid().distance_to(_core) < _core_r:
			_attack(sim, g, near)
			g.ai_state = "strike"
			return
	elif near_d < guard:
		if g.shield_wall:
			sim.use_ability(g, "shield_wall")
		_attack(sim, g, near)
		g.ai_state = "strike"
		return
	var fighting := sim.time - g.last_contact < 3.0 or sim.time - g.last_hit < 2.0
	if g.order == "move":
		if not fighting:
			return
		# Caught walking: stand and fight where we are, as a set line (0.1.22); back to the post later.
	elif g.anchor.distance_to(g.ai_post) > 3.0:
		if fighting:
			# Shoved off the post in a fight: hold here; walking back while struck threw the line's
			# bracing and its defence away (0.1.22). Go back once it is quiet.
			pass
		else:
			sim.order_move(g, g.ai_post, g.ai_post_face)
			g.ai_state = "return"
			return
	if g.stance != "defensive" or g.order != "hold":
		sim.order_defend(g)
	if sim.time - g.last_hit < 2.0 and not g.shield_wall and sim.can_use(g, "shield_wall") == "":
		sim.use_ability(g, "shield_wall")
	g.ai_state = "hold"
