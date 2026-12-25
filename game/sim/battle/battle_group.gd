class_name BattleGroup
extends RefCounted
## A group of soldiers of one unit type, with one order, one formation and one morale.

var id := 0
var team := 0
var unit: Dictionary = {}
## The age the unit comes from ("" = the battle's own), kept so a deployment can be saved and loaded.
var era := ""
var soldiers: Array[BattleSoldier] = []
var start_size := 0

## Where the formation stands and where its front looks.
var anchor := Vector2.ZERO
var facing := Vector2(0, -1)
var desired_facing := Vector2(0, -1)
var formation := "line"
## Soldiers in the front rank of a line drawn on the map; 0 = the default width.
var files := 0
## normal or defensive (H): defensive braces harder, takes less damage and morale loss, does not pursue.
var stance := "normal"

## guard (stand, but attack enemies that come close), hold (stand firm), move, attack, retreat, rout
var order := "guard"
var waypoints: Array[Vector2] = []
## A drawn line or column (0.1.28): once near, the men walk straight to their places (order "form").
var form_up := false
var form_since := 0.0
var end_facing := Vector2.ZERO
## Where the last move was to end, also when a shut gate stops it short (0.2.4).
var goal := Vector2.ZERO
## The gate this group is breaking down (order "breach", -1 none), and the time in this swing of a ram.
var gate := -1
var ram_swing := 0.0
## Attacking: when it last had ground to cover to its foe.
var near_since := 0.0
## Weak, because two groups often target each other.
var target_group: BattleGroup:
	get:
		return _target.get_ref() as BattleGroup if _target != null else null
	set(value):
		_target = weakref(value) if value != null else null
var _target: WeakRef

var morale := 50.0
var max_morale := 50.0
## ready (fighting fit), gone (left the map), dead, merged (soldiers moved to another group)
var state := "ready"
var last_hit := -100.0
## Charge ability running: the group runs at its target in tight order until every man has struck.
var charging := false
var charge_until := 0.0
## Which charge: the troop's own or the Chieftain's.
var charge_as := "charge"
## Heartened by the Chieftain's war cry until this time.
var cry_until := -1.0
## Shield Wall ability on.
var shield_wall := false
## It lasts until this time (zé 0.1.28: 8 s, then 4 s before it can go up again).
var wall_until := 0.0
## Struck from the side or behind last step (to tell the player when a flank opens).
var was_flanked := false
## Aimed Shot ability running until this time.
var aimed_until := -1.0
## Fall Back running, Rapid Fire, Hide: active until these times.
var run_until := -1.0
var rapid_until := -1.0
var hidden_until := -1.0
var fury_until := -1.0
## How well the group fights now (1 = full strength): lower with low morale, when flanked or
## surrounded and when badly outnumbered nearby. Scales the blows it deals and takes.
var fight := 1.0
## Enemy men per man of ours near the group (updated with fight).
var outnum := 0.0
## Top walking speed (m/s) while marching with the army; 0 = none.
var pace_cap := 0.0
## This step's walking speed, the speed of a man catching up with his place, and the reach in melee.
var now_pace := 0.0
var now_follow := 0.0
var now_reach := 0.0
## General advance: direction and the shared walking speed of the whole line.
var advance_dir := Vector2.ZERO
var advance_speed := 0.0
## Last time this group was struck in melee from the front, the flank and the rear.
var hit_from := [-100.0, -100.0, -100.0]
## Line ends covered by water, the map edge or friends (0..2): a shield wall there cannot be flanked.
var anchored := 0
## Line ends against ground nobody can walk (0..2): 2 = it closes a narrow place.
var walled := 0
## AI: the ford this group was sent to cross (-1 none).
var ai_ford := -1
## AI defending: the spot this group holds and the way it faces there.
var ai_post := Vector2.INF
## AI: "detach" for a small party sent after one enemy group (ai_target_id), "" for the main body.
var ai_role := ""
var ai_target_id := -1
var ai_post_face := Vector2.ZERO
## recruit, veteran or elite (chosen by hand in the prototype).
var rank := "recruit"
## Ability id -> time it can be used again.
var ready_at: Dictionary = {}
## Time any soldier of the group last fought in melee.
var last_contact := -100.0
var kills := 0

## Enemy AI notes.
var ai_state := ""
var ai_flanked := false
## Charges whatever stands in its way, even a line set to meet it (the first wave of the story's battle).
var reckless := false
var hold_until := 0.0

## Centroid and soldiers on the field, cached once per step by BattleSim (for cheap neighbour checks).
var center := Vector2.ZERO
var count := 0
## How far the outermost man was from the centre, and clear ground (at least) between this group and
## the nearest enemy one, at the start of the step: nobody looks for a foe nearer than that.
var spread := 0.0
var foe_gap := -INF
## Slot of each soldier on the field, recomputed every step.
var slots: Dictionary = {}
## Men in place order, and the facing and shape they were matched to their places for.
var slot_order: Array[BattleSoldier] = []
var slot_facing := Vector2.ZERO
var slot_form := ""
## Where and how the formation stood when its places were last worked out.
var slot_pose: Array = []
## Encircle (0.1.23): ring radius round the target and the angle of the middle of our arc.
var ring_radius := 0.0
var ring_mid := 0.0
## Front rank width used right now: narrower than the formation's own while it squeezes through a
## gap or onto a bridge (0.1.22), 0 = the formation's own.
var squeeze := 0
## When the group last closed its ranks after a fight (it re-forms once per fight).
var reformed_at := -100.0


func display_name() -> String:
	return String(unit.get("name", unit.get("id", "?")))


func alive_count() -> int:
	var n := 0
	for s in soldiers:
		if s.on_field():
			n += 1
	return n


func survivors() -> int:
	var n := 0
	for s in soldiers:
		if s.alive:
			n += 1
	return n


func on_field() -> bool:
	return state == "ready"


func can_fight() -> bool:
	return state == "ready"


func forest_expert() -> bool:
	return bool(unit.get("forest_expert", false))


func is_ranged() -> bool:
	return unit.get("role", "") == "ranged"


func centroid() -> Vector2:
	var c := Vector2.ZERO
	var n := 0
	for s in soldiers:
		if s.on_field():
			c += s.pos
			n += 1
	return c / n if n > 0 else anchor


func formation_offsets(n: int, spacing: float, line_width: int, column_width: int) -> Array[Vector2]:
	## Offsets (right, back) for n soldiers, front rank first.
	var width := _width(n, line_width, column_width)
	if squeeze > 0:
		width = mini(width, squeeze)
	var out: Array[Vector2] = []
	var i := 0
	while i < n:
		var in_rank := mini(width, n - i)
		var rank := i / width
		for f in in_rank:
			out.append(Vector2((f - (in_rank - 1) * 0.5) * spacing, rank * spacing))
		i += in_rank
	return out


func width_m(spacing: float, line_width: int, column_width: int) -> float:
	var n := maxi(alive_count(), 1)
	return maxf(_width(n, line_width, column_width) - 1, 0) * spacing


func files_now(n: int, line_width: int, column_width: int) -> int:
	## Men in the front rank right now (squeezed or not).
	var w := _width(n, line_width, column_width)
	return mini(w, squeeze) if squeeze > 0 else w


func _width(n: int, line_width: int, column_width: int) -> int:
	if formation == "column":
		return maxi(mini(n, column_width), 1)
	return maxi(mini(n, files if files > 0 else line_width), 1)
