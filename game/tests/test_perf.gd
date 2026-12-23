extends TestCase
## Speed budget. tools/check_godot.sh runs this file by itself after the other parts, so nothing else
## competes for the processor.

## The cloud machine's limit for one step of 192 soldiers in the thick of it (José's PC is faster:
## CLAUDE.md asks for about 8 ms there).
const STEP_MS := 12.0


func test_perf_load_8x12_each_side() -> void:
	## The load-test battle: the average of the calmest half of its seconds, so a hiccup of the machine doesn't count.
	var sim := BattleSim.create(GameData.load_all(), GameData.read_json("res://data/common/load_battle.json"))
	check_eq(sim.groups.size(), 16, "8 groups a side")
	sim.start_battle()
	sim.run(20)  # the armies march up and meet
	var secs: Array[float] = []
	for i in 16:
		var t0 := Time.get_ticks_usec()
		sim.run(1)
		secs.append((Time.get_ticks_usec() - t0) / 1000.0 * sim.tick)
	secs.sort()
	var per_step := 0.0
	for i in 8:
		per_step += secs[i] / 8.0
	print("INFO load test: %.2f ms per step, worst second %.2f (%d soldiers)" % [per_step, secs[-1], 192])
	check(per_step < STEP_MS, "a step of 192 soldiers takes under %.0f ms here (%.2f ms)" % [STEP_MS, per_step])
