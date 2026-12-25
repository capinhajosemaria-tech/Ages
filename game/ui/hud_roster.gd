class_name HudRoster
extends VBoxContainer
## The stone cards down the left side: one per group of yours, with its number key, men, morale and what
## it is doing; a red line says when it fights badly. A click picks the group.

signal pressed(group: BattleGroup, add: bool)
## A double click on a card: take the camera to the group.
signal sought(group: BattleGroup)

## With more groups than this the cards leave out the line on what each is doing (its marker says it too).
const ROOMY := 6
## Seconds a card shows that its men were struck.
const STRUCK := 1.5

var _cards: Dictionary = {}


func _init() -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func card_of(g: BattleGroup) -> Control:
	return _cards[g]["card"] if _cards.has(g) else null


func rebuild(sim: BattleSim) -> void:
	## One small stone card per group of yours: number key, name, men and morale bars, state.
	for c in get_children():
		c.queue_free()
	_cards.clear()
	var n := 0
	for g in sim.groups_of(BattleSim.PLAYER):
		if not g.on_field():
			continue
		n += 1
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_style(false))
		card.custom_minimum_size = Vector2(326, 0)
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.tooltip_text = "Double click to go there"
		var grp := g
		card.gui_input.connect(func(e: InputEvent) -> void:
			var mb := e as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.double_click:
					sought.emit(grp)
				else:
					pressed.emit(grp, mb.shift_pressed)
				card.accept_event())
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(box)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(top)
		var key := HudArt.ink(Label.new(), 20, HudArt.INK_RED)
		key.text = str(n) if n <= 8 else ""
		key.custom_minimum_size.x = 22
		top.add_child(key)
		top.add_child(HudArt.icon_rect(HudArt.unit_icon(String(g.unit.get("id", ""))), 26))
		var name := HudArt.ink(Label.new(), 20)
		name.text = g.display_name()
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.clip_text = true
		top.add_child(name)
		var count := HudArt.ink(Label.new(), 20)
		top.add_child(count)
		top.add_child(HudArt.icon_rect(HudArt.rank_icon(String(g.rank)), 24))
		var bars := []
		for fill_name in ["hud2/fill_green", "hud2/fill_gold"]:
			var bg := HudTheme.groove(fill_name)
			bg.custom_minimum_size = Vector2(0, 10)
			box.add_child(bg)
			bars.append(bg.get_child(0))
		var state := HudArt.ink(Label.new(), 17, HudArt.INK_SOFT)
		state.clip_text = true
		state.custom_minimum_size.x = 230
		box.add_child(state)
		for l: Label in [key, name, count, state]:
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(card)
		# How well the group fights, in its own line and colour when it is not at full strength.
		var fight := HudArt.ink(Label.new(), 17, HudArt.INK_RED)
		fight.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fight.visible = false
		box.add_child(fight)
		_cards[g] = {"fight": fight, "card": card, "count": count, "hp": bars[0], "morale": bars[1], "state": state}


func fit(height: float) -> void:
	## Many cards are drawn smaller, so the last one is never under the order bar or off the screen.
	reset_size()
	scale = Vector2.ONE * clampf(height / maxf(1.0, get_combined_minimum_size().y), 0.4, 1.0)


func refresh(sim: BattleSim, selected: Array[BattleGroup]) -> void:
	var live := 0
	for g in sim.groups_of(BattleSim.PLAYER):
		if g.on_field():
			live += 1
			if not _cards.has(g):
				rebuild(sim)
				return
	if live != _cards.size():
		rebuild(sim)
		return
	for g: BattleGroup in _cards:
		var r: Dictionary = _cards[g]
		(r["count"] as Label).text = "%d/%d" % [g.alive_count(), g.start_size]
		var w: float = ((r["hp"] as Control).get_parent() as Control).size.x
		(r["hp"] as Control).size = Vector2(w * float(g.alive_count()) / maxf(1.0, g.start_size), 10)
		(r["morale"] as Control).size = Vector2(w * clampf(g.morale / g.max_morale, 0.0, 1.0), 10)
		var weak := g.fight < 0.9
		var fight: Label = r["fight"]
		fight.visible = weak
		if weak:
			var word := HudMarkers.fight_text(g)
			fight.text = word.substr(0, 1).to_upper() + word.substr(1)
			fight.add_theme_color_override("font_color", HudArt.INK_RED if g.fight < 0.7 else Color(0.6, 0.35, 0.02))
		var st := HudMarkers.state_text(sim, g, false)
		if st == "":
			st = "Ready"
		(r["state"] as Label).text = st if g.rank == "recruit" else "%s · %s" % [String(g.rank).capitalize(), st]
		(r["state"] as Label).visible = _cards.size() <= ROOMY
		var card: PanelContainer = r["card"]
		# A card whose men are being struck glows red, and jumps when it starts.
		var struck := sim.time - g.last_hit < STRUCK
		if struck and not card.get_meta("struck", false):
			Motion.beat(card, 1.05)
		card.set_meta("struck", struck)
		card.self_modulate = Color(1.0, 0.72, 0.66) if struck else Color.WHITE
		var lit := g in selected
		if card.get_meta("lit", false) != lit:
			card.set_meta("lit", lit)
			card.add_theme_stylebox_override("panel", _card_style(lit))


static func _card_style(lit: bool) -> StyleBoxTexture:
	return HudArt.card(lit, 10)
