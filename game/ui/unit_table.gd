class_name UnitTable
extends RefCounted
## Troops side by side in a table: life, damage, how fast they strike, damage per second (DPS), reach
## and pace. Used by the panel in battle and by the Unit stats screen, so both show the same numbers.

const HEAD := ["Life", "Armour", "Damage", "Seconds", "DPS", "Range", "Hand to hand DPS", "Walk", "Run"]
## The best of a column (red is for numbers the player has changed).
const BEST := Color(0.13, 0.42, 0.1)
const HELP := {
	"Damage": "Per blow, or per shot for missile troops, before armour and blocks",
	"Seconds": "Between two blows or shots",
	"DPS": "Damage per second when every blow or shot lands: damage divided by the seconds between them",
	"Range": "Metres",
	"Hand to hand DPS": "What missile troops do when the enemy reaches them; the same as DPS for the others",
	"Walk": "Metres per second",
	"Run": "Metres per second, charging or falling back",
}


static func shoots(u: Dictionary) -> bool:
	return float(u.get("range", 0)) > 5.0


static func dps(u: Dictionary) -> float:
	return float(u.get("damage", 0)) / maxf(0.01, float(u.get("attack_time", 1)))


static func melee_dps(u: Dictionary, rules: Dictionary) -> float:
	if not shoots(u) and not u.has("melee_damage"):
		return dps(u)
	var damage := float(u.get("melee_damage", float(u.get("damage", 0)) * float(rules.get("ranged_melee_damage", 0.5))))
	return damage / maxf(0.01, float(u.get("melee_attack_time", u.get("attack_time", 1))))


static func values(u: Dictionary, rules: Dictionary) -> Array:
	## One troop's numbers, in the order of HEAD.
	var walk := float(u.get("speed", 3)) * float(rules.get("walk_mult", 0.6))
	return [float(u.get("hp", 0)), float(u.get("armor", 0)), float(u.get("damage", 0)), float(u.get("attack_time", 0)),
		dps(u), float(u.get("range", 0)), melee_dps(u, rules), walk, float(u.get("speed", 3)) * float(rules.get("run_mult", 1.6))]


static func make(rows: Array, rules: Dictionary, second: String) -> GridContainer:
	## rows: [[unit, text of the second column], ...]. The best number of each column stands out.
	var grid := GridContainer.new()
	grid.columns = HEAD.size() + 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 6)
	for t: String in ["Troop", second] + HEAD:
		var l := _cell(t, HudArt.INK_SOFT, 17, t in HEAD)
		# The same widths in every table, so one under the other line up.
		l.custom_minimum_size.x = {"Troop": 190.0, second: 90.0}.get(t, 0.0)
		l.tooltip_text = String(HELP.get(t, ""))
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_child(l)
	var best: Array = []
	var all: Array = rows.map(func(r: Array) -> Array: return values(r[0], rules))
	for c in HEAD.size():
		var col: Array = all.map(func(v: Array) -> float: return v[c])
		var top: float = col.min() if HEAD[c] == "Seconds" else col.max()
		best.append(top if col.min() != col.max() else INF)
	for i in rows.size():
		grid.add_child(_cell(String(rows[i][0].get("name", rows[i][0].get("id", "?"))), HudArt.INK, 20, false))
		grid.add_child(_cell(String(rows[i][1]), HudArt.INK_SOFT, 20, false))
		for c in HEAD.size():
			var v: float = all[i][c]
			grid.add_child(_cell(text_of(v), BEST if v == best[c] else HudArt.INK, 20, true))
	return grid


static func text_of(v: float) -> String:
	return str(int(round(v))) if absf(v - round(v)) < 0.005 else ("%.1f" % v if v >= 10.0 else ("%.2f" % v).rstrip("0"))


static func _cell(text: String, col: Color, size: int, right: bool) -> Label:
	var l := HudArt.ink(Label.new(), size, col)
	l.text = text
	if right:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
