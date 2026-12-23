extends SceneTree
## Who wins when a raid meets an army in the open: godot --headless --path . -s tests/balance.gd -- [wave...]

const Data = preload("res://scripts/data.gd")
const Sim = preload("res://scripts/sim.gd")


func _initialize() -> void:
	var waves := OS.get_cmdline_user_args()
	for w in waves:
		var line := "wave %s (%d s)" % [w, 210 + 100 * (int(w) - 1)]
		var count := {}
		for k in Sim.new(1).raid_party(int(w)):
			count[k] = count.get(k, 0) + 1
		print(line, "  ", count)
		for army in [[8, 3], [10, 6], [15, 6], [12, 10], [20, 10], [12, 15], [20, 15], [12, 20], [20, 20]]:
			var won := 0
			var left := 0.0
			for seed_ in 4:
				var s = Sim.new(seed_)
				s.add_building("hall", 0, Vector2i(5, 5))
				s.add_building("stronghold", 1, Vector2i(110, 110))
				s.next_raid = INF
				var mine: Array = []
				var kinds: Array = Data.CLASSES.keys()
				for i in army[0]:
					mine.append(s.add_unit(kinds[(i * 5 + seed_) % 12], army[1], 0, Vector2(40 + i % 3, 40 + floori(i / 3.0))))
				var foes: Array = []
				for k in s.raid_party(int(w)):
					foes.append(s.add_unit(k, 0, 1, Vector2(56 + foes.size() % 5, 40 + floori(foes.size() / 5.0))))
				s.order_move(foes, Vector2(41, 42), true)
				for i in 30 * 90:
					s.tick(1.0 / 30.0)
					if not mine.any(func(u): return u.alive) or not s.units.any(func(u): return u.team == 1):
						break
				var alive := mine.filter(func(u): return u.alive).size()
				if alive > 0 and not s.units.any(func(u): return u.team == 1):
					won += 1
				left += float(alive) / army[0] / 4.0
			print("   %2d at level %2d: won %d of 4, %3d%% survive" % [army[0], army[1], won, left * 100])
	quit()
