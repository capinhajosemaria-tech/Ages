class_name BattleSoldier
extends RefCounted
## One soldier of a group. Pure data; BattleSim moves it.

## Weak link back to the group, so groups and soldiers do not keep each other alive.
var group: BattleGroup:
	get:
		return _group.get_ref() as BattleGroup if _group != null else null
	set(value):
		_group = weakref(value) if value != null else null
		if value != null:
			team = value.team
			gid = value.id
var _group: WeakRef
## Copies of group.team and group.id: hot loops read these instead of the weak link.
var team := 0
var gid := -1
## His own number (his instance id, kept so the hot loops need no call).
var iid := get_instance_id()
var pos := Vector2.ZERO
## Where he stood before the last sim step (the scene draws him between the two, so motion is
## smooth at any speed, slow motion too).
var prev_pos := Vector2.INF
var facing := Vector2(0, -1)
var hp := 100.0
var max_hp := 100.0
var cooldown := 0.0
var alive := true
## True once a fleeing or retreating soldier has left the map (survived).
var left := false
## Seconds since this soldier last struck (for the attack animation).
var swing := 99.0
## Charge: the first blow of a charge hits harder, then the soldier falls back a little.
var charge_ready := true
var fallback := 0.0
var fallback_to := Vector2.ZERO
## Friends within arm's length this step: a packed crowd fights worse and is easier to hit.
var crowd := 0
## Standing its ground (holding, defending, shield wall): hard to shove aside.
var planted := false
## Seconds without getting closer to where he walks; past a limit he steps aside for a moment.
var stuck := 0.0
## Cached route (waypoints) toward path_goal, refreshed every few tenths of a second or when the goal moves.
var path: Array[Vector2] = []
var path_goal := Vector2.INF
var path_time := -1.0
## The foe this man is fighting man to man (weak); he keeps him while both stand within reach, so
## blows are not spread thinly over a whole line (0.1.22). claimed: he holds a place on that foe this step.
var foe_ref: WeakRef
var claimed := false
var unstick_until := -1.0
## Walking velocity (0.1.23, zé: groups should flow like water, not shake as a blob). Men speed up
## and slow down instead of jumping between steps; vel_step is the sim step it was last set in.
var vel := Vector2.ZERO
var vel_step := -10
var unstick_dir := Vector2.ZERO
## Encircle (0.1.28): which way round the ring he walks (kept, so he never turns back half-way),
## and whether he has reached the ring (from then on he fights freely instead of walking back to it).
var ring_way := 0.0
var ring_in := false
## 1 or -1: which way he circles a fight he cannot get into yet.
var side := 1


func foe() -> BattleSoldier:
	return foe_ref.get_ref() as BattleSoldier if foe_ref != null else null


func on_field() -> bool:
	return alive and not left
