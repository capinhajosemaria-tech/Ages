class_name Guide
extends RefCounted
## Teaches one thing at a time: a list of steps (data/common/story/), each on the screen until the player
## has done what it asks, and tips that speak up only when something goes wrong. Rules only: what is true
## in the game it asks a witness; showing it is the work of others (AdvisorCard, BattleTeacher, CityTeacher).
##
## A step (all but id and say may be left out):
##  id, say       its name, and what the advisor says
##  tasks         [{"when": condition, "text", "keys"}]: what to do; each is ticked off once. With its own
##                "glow" and "marks" if they are not the same for all of the step
##  until         condition that ends a step without tasks (else it ends by its time)
##  only          shown only if this is true when its turn comes
##  when          waits, unseen, until this is true
##  drop          the moment this is true there is nothing left to teach here: on to the next
##  first, again  only the first time; only when a battle is fought again
##  calls         the number of the wave that comes as it begins, if it has not come yet
##  time          s on the screen at least
##  hint, patience   more help after so many s without getting anywhere
##  gives_up      s until it lets go by itself, so nobody is ever stuck
##  tips          the tips may speak while it is on
##  glow, marks, slow   for whoever shows it: what lights up, places on the ground, and whether time slows
## A tip: {"id", "when", "say", "glow", "slow", "stay": s on the screen, "times": how often at most,
##  "after": s it must be true first}. The first in the list matter most: they take the place of the others.
## A condition: words for the witness, joined by & and | (& first), with ! for not.

## How long the ticks stay before the next step.
const PRAISE := 1.3
const GAP := 5.0

enum {WAITING, SHOWN, DONE}

var steps: Array
var tips: Array
## Asked with one word of a condition; true or false.
var witness: Callable
## The battle is being fought again: what he knows by now is left out.
var again := false
## The highest number any step has called for.
var called := 0

var _at := -1
var _state := WAITING
var _since := 0.0
var _running := 0.0
var _ticked: Array[bool] = []
var _tip: Dictionary = {}
var _tip_left := 0.0
var _tip_rest := 0.0
## Tip id -> [times shown, s its condition has been true].
var _tip_log: Dictionary = {}


func _init(lessons: Dictionary, asks: Callable, is_again := false) -> void:
	steps = lessons.get("steps", [])
	tips = lessons.get("tips", [])
	witness = asks
	again = is_again


func finished() -> bool:
	return _at >= steps.size()


func step(dt: float, running := true) -> void:
	## Real seconds. running: the game's own clock is not stopped (nothing gives up while it is).
	if _at < 0:
		_enter(0)
	if not finished():
		_since += dt
		if running:
			_running += dt
		_mind_step()
	_mind_tips(dt)


func step_id() -> String:
	return "" if _at < 0 or finished() else String(steps[_at]["id"])


func now() -> Dictionary:
	## What the advisor shows at this moment: the step or tip, {} for nothing.
	if not _tip.is_empty():
		return _tip
	if _at < 0 or finished() or _state == WAITING:
		return {}
	return steps[_at]


func ticked() -> Array[bool]:
	## Which tasks of the step on the screen are done.
	return _ticked if _tip.is_empty() else ([] as Array[bool])


func pointer() -> Dictionary:
	## Where to look for what is to be done now: {"glow", "marks"} of the first open task, else of the step.
	var s := now()
	if s.is_empty() or praising():
		return {}
	var done := ticked()
	var tasks: Array = s.get("tasks", [])
	for i in tasks.size():
		var t: Dictionary = tasks[i]
		if (i >= done.size() or not done[i]) and (t.has("glow") or t.has("marks")):
			return t
	return s


func praising() -> bool:
	## Everything of this step is done, and its ticks are being shown.
	return _state == DONE and _tip.is_empty()


func hint() -> String:
	var s := now()
	if not s.has("hint") or _state != SHOWN or _since < float(s.get("patience", 12.0)):
		return ""
	return String(s["hint"])


func slows() -> bool:
	## Time should run slowly: something new, in the middle of a fight. Not for longer than it takes to read.
	if not _tip.is_empty():
		return bool(_tip.get("slow", false))
	return _state == SHOWN and _since < 14.0 and bool(now().get("slow", false))


func lessons() -> Vector2i:
	## (which one, of how many): steps with something to do, for the row of dots.
	var n := 0
	var all := 0
	for i in steps.size():
		if (steps[i] as Dictionary).has("tasks"):
			all += 1
			if i < _at or (i == _at and _state == DONE):
				n += 1
	return Vector2i(n, all)


func pass_on() -> void:
	## The player waves this one away.
	if not _tip.is_empty():
		_end_tip()
	elif not finished() and _at >= 0 and _state != WAITING:
		_enter(_at + 1)


func holds(condition: String) -> bool:
	for either: String in condition.split("|"):
		var all := true
		for word: String in either.split("&"):
			var w := word.strip_edges()
			all = all and (not bool(witness.call(w.substr(1))) if w.begins_with("!") else bool(witness.call(w)))
		if all:
			return true
	return false


func _enter(i: int) -> void:
	## The next step that still has something to say.
	_at = i
	while not finished():
		var s: Dictionary = steps[_at]
		_state = WAITING
		_since = 0.0
		_running = 0.0
		_ticked.clear()
		for t in s.get("tasks", []):
			_ticked.append(false)
		var wanted: bool = not s.has("first" if again else "again") and (not s.has("only") or holds(s["only"]))
		if wanted and s.has("calls"):
			called = maxi(called, int(s["calls"]))
		elif wanted and _knows(s):
			wanted = false
		if wanted:
			_mind_step()
			return
		_at += 1


func _knows(s: Dictionary) -> bool:
	## He has done all of it already, unasked.
	if not s.has("tasks") or s.has("when"):
		return false
	return (s["tasks"] as Array).all(func(t: Dictionary) -> bool: return holds(t["when"]))


func _mind_step() -> void:
	var s: Dictionary = steps[_at]
	if _state != DONE and s.has("drop") and holds(s["drop"]):
		_enter(_at + 1)
		return
	match _state:
		WAITING:
			if not s.has("when") or holds(s["when"]):
				_state = SHOWN
				_since = 0.0
				_running = 0.0
		SHOWN:
			var over := false
			if s.has("tasks"):
				over = true
				for i in _ticked.size():
					if not _ticked[i] and holds(s["tasks"][i]["when"]):
						_ticked[i] = true
						# Getting somewhere: the hint can wait again.
						_since = minf(_since, float(s.get("patience", 12.0)) * 0.5)
					over = over and _ticked[i]
			else:
				over = _since >= float(s.get("time", 4.0)) and (not s.has("until") or holds(s["until"]))
			if over:
				_state = DONE
				_since = 0.0 if s.has("tasks") else PRAISE
			elif _running >= float(s.get("gives_up", 90.0)):
				_enter(_at + 1)
		DONE:
			if _since >= PRAISE:
				_enter(_at + 1)


# --- Tips -----------------------------------------------------------------------

func _tips_may_speak() -> bool:
	return finished() or (_at >= 0 and bool((steps[_at] as Dictionary).get("tips", false)) \
		and (_state == WAITING or _since >= float((steps[_at] as Dictionary).get("time", 4.0))))


func _mind_tips(dt: float) -> void:
	_tip_rest = maxf(0.0, _tip_rest - dt)
	if not _tip.is_empty():
		_tip_left -= dt
		if _tip_left <= 0.0 or (_tip.has("until") and holds(_tip["until"])):
			_end_tip()
	if not _tips_may_speak():
		return
	for t: Dictionary in tips:
		var log: Array = _tip_log.get_or_add(t["id"], [0, 0.0])
		log[1] = float(log[1]) + dt if holds(t["when"]) else 0.0
	for t: Dictionary in tips:
		if t == _tip:
			return
		var log: Array = _tip_log[t["id"]]
		if int(log[0]) < int(t.get("times", 1)) and float(log[1]) > float(t.get("after", 0.5)) \
				and (_tip_rest <= 0.0 or not _tip.is_empty()):
			log[0] = int(log[0]) + 1
			log[1] = 0.0
			_tip = t
			_tip_left = float(t.get("stay", 7.0))
			return


func _end_tip() -> void:
	_tip = {}
	_tip_rest = GAP
