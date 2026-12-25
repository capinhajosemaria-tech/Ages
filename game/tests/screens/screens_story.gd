extends ScreenCase
## The story from the menu to the village: its paintings, the battle at the ford with the Shaman's cards,
## played by somebody who only does what the cards say, skipped, lost and tried again.

const BATTLE := "res://battle/battle.tscn"
const VILLAGE := "res://city/city.tscn"


func _ford() -> BattleScene:
	tree.root.size = SHAPES[0]
	BattleScene.encounter = StoryScene.FORD.duplicate()
	var b := await open(BATTLE) as BattleScene
	await until(func() -> bool: return b.sim != null and b._thread == null, 60.0, "the ford to load")
	await frames(3)
	return b


func _fight(b: BattleScene, hand: Apprentice, seconds: float) -> bool:
	## To the end of the battle, faster than the clock.
	Engine.time_scale = 6.0
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while b.sim.result == "" and Time.get_ticks_msec() < end:
		if hand != null:
			hand.act(b.get_process_delta_time())
		await tree.process_frame
	Engine.time_scale = 1.0
	return b.sim.result != ""


func test_the_ford_played_by_the_card() -> void:
	var b := await _ford()
	var hand := Apprentice.at(b)
	check(await _fight(b, hand, 120.0), "the battle comes to an end")
	print("INFO %s, men %d, %s, cards %s" % [b.sim.result, 32 - b.sim.losses[0], b.sim.time, hand.cards])
	print("INFO ", hand.did)
