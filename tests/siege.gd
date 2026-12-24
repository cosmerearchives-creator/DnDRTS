extends SceneTree
## How well the warchief's base holds: godot --headless --path . -s tests/siege.gd -- level realm minute [army level] [seed]
## After so many minutes in peace, the same army of thirty comes for him and has five minutes.

const Sim = preload("res://scripts/sim.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var s = Sim.new(int(a[4]) if a.size() > 4 else 1)
	s.new_game()
	s.rival.play(s, a[1], a[0])
	while s.time < int(a[2]) * 60:
		s.tick(1.0 / 30.0)
	var strength := func(): return (s.rival.band(s) + s.rival.pack(s)).reduce(func(n, u): return n + s.rival.worth(u), 0.0)
	var had: float = strength.call()
	var line := "%-6s %s after %s min: %d people, %d beasts, strength %d, %d gold left;" % [a[0], a[1], a[2], s.rival.band(s).size(), s.rival.pack(s).size(), had, s.purse[1]]
	var stood: int = s.buildings.filter(func(b): return b.team == 1).size()
	var army: Array = []
	for i in 30:
		army.append(s.add_unit(["fighter", "ranger", "cleric", "wizard", "paladin"][i % 5], int(a[3]) if a.size() > 3 else 10, 0, Vector2(s.LAIR) + Vector2(-26 + i % 5, 14 + floori(i / 5.0))))
	var slowest := 0
	for i in 30 * 300:
		if i % 150 == 0:
			for u in army:
				if u.alive and u.order == "idle" and u.target == null:
					s.order_move([u], s.buildings.filter(func(b): return b.team == 1)[0].pos if s.result == "" else u.pos, true)
		var t := Time.get_ticks_usec()
		s.tick(1.0 / 30.0)
		slowest = maxi(slowest, Time.get_ticks_usec() - t)
		army = army.filter(func(u): return u.alive)
		if army.is_empty() or s.result != "":
			break
	print("%s thirty at level %s: %d of 30 live, he has lost %d%% of his strength and %d of %d buildings. Worst step %.1f ms" % [line, a[3] if a.size() > 3 else "10", army.size(), 100 - 100 * strength.call() / maxf(1.0, had),
		stood - s.buildings.filter(func(b): return b.team == 1).size(), stood, slowest / 1000.0])
	quit()
