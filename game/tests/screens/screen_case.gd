class_name ScreenCase
extends TestCase
## What the tests of the screens have in common: opening scenes, pressing buttons and keys, and looking
## whether everything fits in windows of several shapes.

## The usual window, a squarer one (4:3) and a very wide one (21:9). The interface scales with the window,
## so only its shape matters.
const SHAPES := [Vector2i(1920, 1080), Vector2i(1600, 1200), Vector2i(2560, 1080)]

var tree: SceneTree


func frames(n := 2) -> void:
	for i in n:
		await tree.process_frame


func wait(seconds: float) -> void:
	await tree.create_timer(seconds).timeout


func until(what: Callable, seconds: float, message: String) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not what.call():
		if Time.get_ticks_msec() > end:
			check(false, "waited %.0f s in vain: %s" % [seconds, message])
			return false
		await tree.process_frame
	return true


func open(path: String) -> Node:
	# The veil of the change of screen the check before ended with would take the first clicks.
	var flow := tree.root.get_node_or_null("Screens") as Flow
	if flow != null and flow._busy:
		await until(func() -> bool: return not flow._busy, 20.0, "the last change of screen to end")
	tree.change_scene_to_file(path)
	await tree.scene_changed
	await frames(3)
	return tree.current_scene


func scene_is(path: String, seconds := 30.0) -> bool:
	return await until(func() -> bool: return tree.current_scene != null and tree.current_scene.scene_file_path == path, seconds, "to come to " + path)


func key(code: Key, letter := 0) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.unicode = letter
		e.physical_keycode = code
		e.pressed = down
		tree.root.push_input(e)
	await frames()


func write(words: String) -> void:
	for c in words:
		await key(OS.find_keycode_from_string(c), c.unicode_at(0))


func point_at(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	tree.root.push_input(e, true)


func click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.position = at
		e.global_position = at
		e.pressed = down
		tree.root.push_input(e, true)
	await frames()


static func name_of(b: Control) -> String:
	if b is RoundButton:
		return (b as RoundButton).tooltip_text.get_slice("\n", 0)
	return (b as Button).text if b is Button and (b as Button).text != "" else String(b.name)


static func buttons(under: Node) -> Array[Control]:
	## Everything that can be pressed there now.
	var out: Array[Control] = []
	for n: Node in under.find_children("*", "Control", true, false):
		var c := n as Control
		if (c is BaseButton or c is RoundButton) and c.is_visible_in_tree() and not c.get("disabled") and not c.is_queued_for_deletion():
			out.append(c)
	return out


func press(under: Node, text: String) -> bool:
	## Presses the button with that name (or beginning of a name).
	for b in buttons(under):
		if name_of(b).begins_with(text):
			await push(b)
			return true
	check(false, "no button \"%s\"" % text)
	return false


func push(b: Control) -> void:
	if b is BaseButton and (b as BaseButton).toggle_mode:
		(b as BaseButton).button_pressed = not (b as BaseButton).button_pressed
	b.emit_signal("pressed")
	await frames()


func press_all(under: Callable, skip: Array, reopen := Callable(), where := "") -> int:
	## Presses every button of a sheet, one after the other. under() gives the sheet, null once it has gone:
	## then reopen() brings it back. skip: beginnings of the names of those to leave alone.
	var done := 0
	var i := 0
	while i < 400:
		if under.call() == null and reopen.is_valid():
			reopen.call()
			await frames(3)
		var sheet: Node = under.call()
		if sheet == null:
			check(false, where + " did not come back")
			break
		var all := buttons(sheet)
		if i >= all.size():
			break
		var b := all[i]
		i += 1
		if skip.any(func(s: String) -> bool: return name_of(b).begins_with(s)):
			continue
		await push(b)
		done += 1
	return done


func fits(where: String) -> void:
	## In each shape of window: nothing with words or a button on it hangs over the edge, and the mouse
	## gets to every button.
	for shape: Vector2i in SHAPES:
		tree.root.size = shape
		# The panels slide in from outside; a second is enough for all of them.
		await wait(0.1)
		await frames(3)
		var view := tree.root.get_visible_rect().grow(1.5)
		for n: Node in tree.root.find_children("*", "Control", true, false):
			var c := n as Control
			if not c.is_visible_in_tree() or c.size.x < 1.0 or c.size.y < 1.0 or _hidden(c):
				continue
			var says := c is BaseButton or c is RoundButton or c is PanelContainer or (c is Label and (c as Label).text != "")
			if says and not view.encloses(c.get_global_rect()):
				check(false, "%s, %d×%d: %s \"%s\" hangs over the edge at %s" % [where, shape.x, shape.y, c.get_class(),
					(c as Label).text.left(30) if c is Label else name_of(c) if not c is PanelContainer else String(c.name), c.get_global_rect()])
		# The tooltip of the button the mouse rested on goes one frame after the mouse has left it.
		point_at(Vector2(-10, -10))
		await frames()
		within_reach("%s, %d×%d" % [where, shape.x, shape.y])
	tree.root.size = SHAPES[0]
	await frames(2)


func within_reach(where: String) -> void:
	## The mouse over a button finds the button, or something the player sees lying over it (a sheet and its
	## shade). From 0.2.4.2 to 0.2.5.8 an unseen picture of the transitions took the clicks in the middle of
	## every screen; the tests pressed the buttons without the mouse and never knew.
	for b in buttons(tree.root):
		if _hidden(b) or not tree.root.get_visible_rect().encloses(b.get_global_rect()):
			continue
		var at := b.get_global_rect().get_center()
		if b is RoundButton:
			at.y = b.get_global_rect().position.y + (b as RoundButton).diameter * 0.5
		point_at(at)
		var over := tree.root.gui_get_hovered_control()
		if over == null:
			check(false, "%s: the mouse does not find the button \"%s\"" % [where, name_of(b)])
		elif over != b and not b.is_ancestor_of(over) and _unseen(over) and not _painted_over(b, at):
			check(false, "%s: %s, which nobody sees, lies over the button \"%s\"" % [where, over.get_path(), name_of(b)])


static func _unseen(c: Control) -> bool:
	## Faded out, or a bare container that is not part of a sheet.
	var a := c.self_modulate.a
	var bare := true
	var p: Node = c
	while p is CanvasItem:
		a *= (p as CanvasItem).modulate.a
		bare = bare and p.get_script() == null and p.get_class() in ["Control", "MarginContainer", "CenterContainer", "VBoxContainer", "HBoxContainer", "GridContainer"]
		p = p.get_parent()
	return a < 0.02 or bare


func _painted_over(b: Control, at: Vector2) -> bool:
	## A picture, a colour or a plate hides the button there (the loading screen over the menu).
	for n: Node in tree.root.find_children("*", "Control", true, false):
		var c := n as Control
		if (c is ColorRect or c is TextureRect or c is Panel or c is PanelContainer) and c.is_visible_in_tree() \
				and not b.is_ancestor_of(c) and not c.is_ancestor_of(b) and _above(c, b) and c.get_global_rect().has_point(at):
			var a := c.self_modulate.a
			var p: Node = c
			while p is CanvasItem:
				a *= (p as CanvasItem).modulate.a
				p = p.get_parent()
			if a > 0.3:
				return true
	return false


static func _above(c: Control, b: Control) -> bool:
	var of_c := c.get_canvas_layer_node()
	var of_b := b.get_canvas_layer_node()
	var one := of_c.layer if of_c != null else 0
	var other := of_b.layer if of_b != null else 0
	return one > other if one != other else b.is_greater_than(c)


static func _hidden(c: Control) -> bool:
	## Inside something that scrolls or cuts, or a tag that hangs over a place on the land.
	var p: Node = c
	while p is Control:
		if p is HudMarkers or p.name == "Marks" or (p as Control).modulate.a < 0.02:
			return true
		if p != c and (p is ScrollContainer or (p as Control).clip_contents):
			return true
		p = p.get_parent()
	return false


func apart(where: String, parts: Dictionary) -> void:
	## In each shape of window: the panels that stay on the screen do not lie over one another.
	for shape: Vector2i in SHAPES:
		tree.root.size = shape
		await frames(4)
		var names := parts.keys()
		for i in names.size():
			for k in range(i + 1, names.size()):
				var a := parts[names[i]] as Control
				var b := parts[names[k]] as Control
				if a.is_visible_in_tree() and b.is_visible_in_tree():
					var both := a.get_global_rect().intersection(b.get_global_rect())
					check(both.size.x < 3.0 or both.size.y < 3.0, "%s, %d×%d: %s lies over %s by %s" % [where, shape.x, shape.y, names[i], names[k], both.size])
	tree.root.size = SHAPES[0]
	await frames(2)


func arrow_free(where: String, light: Beacon) -> void:
	## The arrow of the Shaman's light lies on no other button (in 0.2.5.9 it did, on "Skip the battle").
	for shape: Vector2i in SHAPES:
		tree.root.size = shape
		await frames(3)
		for r in light._rects:
			var box := r.grow(6.5)
			var arrow := Beacon.place(box, Beacon.side(box, light.size, light._near))
			for b in buttons(tree.root):
				var at := b.get_global_rect()
				check(at.intersects(r) or not at.intersects(arrow), "%s (%dx%d): the arrow lies on %s" % [where, shape.x, shape.y, name_of(b)])


func each_quality(check_it: Callable) -> void:
	## Goes through the three qualities without leaving the screen, as the Settings do, and back.
	for q: String in ["low", "medium", "high", "medium"]:
		GameSettings.quality = q
		GameSettings.apply_graphics(tree.root)
		await frames(2)
		check_it.call(q)
