class_name Teacher
extends Node
## The advisor at work: asks the Guide what comes next, shows her card in the corner, and lights the one
## button, person or place she speaks of; what can't be seen she brings into view. What is taught is data
## (common/story/). Whoever knows the game she speaks in (BattleTeacher, CityTeacher) tells her where
## things are: the methods under "Where things are". Turned off in Settings she is silent.

## The view goes to what he is told of when he can't see it for so long (s), unless he moved it himself lately.
const FOLLOW := 0.5
const PATIENCE := 2.5
## A breath before the first word.
const BREATH := 1.0
## Height (px) of the card's place: just under the music button.
const CORNER := 98.0
## How much of each it takes to have looked round: metres, radians, metres nearer or farther.
const ENOUGH := {"move": 6.0, "turn": 0.4, "zoom": 5.0}

var guide: Guide
var _card: AdvisorCard
var _beacon: Beacon
## Place -> the ring on the ground there.
var _marks: Dictionary = {}
var _waited := 0.0
## Seconds that what she speaks of has been out of sight, and since he last moved the view himself.
var _lost := 0.0
var _hands_off := 99.0
var _view_was: Array = []
var _moved := {"move": 0.0, "turn": 0.0, "zoom": 0.0}


func _prepare(lessons: Dictionary, asks: Callable, again: bool) -> void:
	guide = Guide.new(lessons, asks, again)
	_beacon = Beacon.new()
	_card = AdvisorCard.new()
	_card.waved.connect(func() -> void: guide.pass_on())


func _exit_tree() -> void:
	_card.queue_free()
	_beacon.queue_free()


func _show(delta: float, quiet: bool) -> void:
	## Every frame, after the guide's step.
	_card.refresh(guide, quiet)
	_place_card()
	var gone: Variant = _point({} if quiet else guide.pointer())
	_lost = _lost + delta if gone != null else 0.0
	if gone != null and _lost > FOLLOW and _hands_off > PATIENCE:
		# He would be looking for it: the view glides there. His own hand on it comes first.
		_glide(gone)
		_lost = -1.0


func _place_card() -> void:
	## In the corner, under the music button; lower where the bar at the top reaches that far.
	var view := _card.get_viewport_rect().size
	var top := _top_bar()
	_card.position = Vector2(view.x - _card.size.x - 12, CORNER)
	if top.end.x > _card.position.x - 8:
		_card.position.y = maxf(CORNER, top.end.y + 8)


func _watch_view(delta: float) -> Array[String]:
	## What he has done with the view so far: "move", "turn", "zoom".
	var cam := _view()
	var now := [Vector2(cam.position.x, cam.position.z), cam.yaw, cam.distance]
	# What the view does by itself is not his doing.
	if not _view_was.is_empty() and _waited > BREATH and delta > 0.0 and not cam.led():
		_moved["move"] += (now[0] as Vector2).distance_to(_view_was[0])
		_moved["turn"] += absf(now[1] - _view_was[1])
		_moved["zoom"] += absf(now[2] - _view_was[2])
	_hands_off = 0.0 if cam.hand_on() else _hands_off + delta
	_view_was = now
	var out: Array[String] = []
	for k: String in ENOUGH:
		if float(_moved[k]) >= float(ENOUGH[k]):
			out.append(k)
	return out


# --- Where to look --------------------------------------------------------------

func _point(s: Dictionary) -> Variant:
	## Lights the first thing on the list that is still to be done, so he is led by one light at a time.
	## Returns the middle of what can't be seen now (Vector2), null when there is no such thing.
	var rects: Array[Rect2] = []
	var beside: Array[Rect2] = []
	var gone: Array[Vector2] = []
	for what: String in s.get("glow", []):
		var c := _spot(what)
		if c != null and c.is_visible_in_tree():
			rects.append(c.get_global_rect())
			for other in c.get_parent().get_children():
				if other != c and other is Control and (other as Control).is_visible_in_tree():
					beside.append((other as Control).get_global_rect())
			break
		var unseen: Variant = _nearest_unseen(what) if c == null else null
		if unseen != null and gone.is_empty():
			gone.append(unseen)
	var wanted := {}
	for what: String in s.get("marks", []):
		var place := _place(what)
		if not place.is_empty():
			wanted[what] = place
	for what: String in _marks.keys():
		if not wanted.has(what) or (_marks[what] as GroundMark).at.distance_to(wanted[what]["at"]) > 0.5:
			(_marks[what] as Node).queue_free()
			_marks.erase(what)
	for what: String in wanted:
		if not _marks.has(what):
			_marks[what] = GroundMark.make(wanted[what]["at"], float(wanted[what]["r"]), _height)
			_lay(_marks[what])
		if _out_of_sight((_marks[what] as GroundMark).at) != null:
			gone.append((_marks[what] as GroundMark).at)
	var far: Array[Vector2] = []
	var middle := Vector2.ZERO
	for p in gone:
		far.append(_out_of_sight(p))
		middle += p / gone.size()
	_beacon.light(rects, far, beside)
	return null if gone.is_empty() else middle


func _out_of_sight(p: Vector2) -> Variant:
	## Where on the screen a place that can't be seen would be, null when it is in view.
	var cam := _view().camera
	var at := Vector3(p.x, _height(p), p.y)
	var view := _card.get_viewport_rect().size
	var on := cam.unproject_position(at)
	if cam.is_position_behind(at):
		return view - on
	var clear := Rect2(Vector2(40, 60), view - Vector2(80, 180)).has_point(on) and not _covered(Rect2(on - Vector2(20, 20), Vector2(40, 40)))
	return null if clear else on


func _covered(r: Rect2) -> bool:
	## Something of the interface lies over it: it can't be seen well, nor clicked.
	return _lies_over(r) or (_card.visible and _card.get_global_rect().intersects(r))


# --- Where things are -------------------------------------------------------------

func _view() -> BattleCamera:
	return null


func _height(_p: Vector2) -> float:
	return 0.0


func _spot(_what: String) -> Control:
	## The thing of the interface to be lit, null when that is done already or not on the screen.
	return null


func _nearest_unseen(_what: String) -> Variant:
	## For a light that has nothing to stand on: where on the ground it would be, if that is out of sight.
	return null


func _place(_what: String) -> Dictionary:
	## The place to be lit on the ground {"at", "r"}, {} when that is done or not to be done yet.
	return {}


func _lay(_mark: GroundMark) -> void:
	pass


func _glide(to: Vector2) -> void:
	_view().go_to(to)


func _top_bar() -> Rect2:
	return Rect2()


func _lies_over(_r: Rect2) -> bool:
	return false
