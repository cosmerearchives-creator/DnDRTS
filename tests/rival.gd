extends SceneTree
## How the warchief grows when you leave him alone: godot --headless --path . -s tests/rival.gd -- realm level [seed...]

const Sim = preload("res://scripts/sim.gd")


func _initialize() -> void:
	var realm := OS.get_cmdline_user_args()[0]
	for word in OS.get_cmdline_user_args().slice(2):
		var s = Sim.new(int(word))
		s.new_game()
		s.rival.play(s, realm, OS.get_cmdline_user_args()[1])
		var hall = s.buildings[0]
		var start := Time.get_ticks_msec()
		var brought := 0
		for i in 30 * 1200:
			s.tick(1.0 / 30.0)
			hall.hp = hall.max_hp
			if i % 30 == 0 and s.time > 60.0:   # nobody survives near the hall, so attacks do not pile up
				for u in s.units:
					if u.team == 1 and u.pos.distance_to(hall.pos) < 6.0 and not u in s.rival.scouts:
						u.alive = false
						brought += u.level
			if i % (30 * 150) == 30 * 150 - 1:
				var band: Array = s.rival.band(s)
				print("seed %s %4d s: found %d s, %d attacks, %d trained, %d beasts, levels %d, sent %d, gold %d, housing %s, %s" % [word, s.time, s.rival.found_at, s.rival.attacks, band.size(), s.rival.pack(s).size(), band.reduce(func(a, u): return a + u.level, 0), brought, s.purse[1], s.housing(1),
					s.buildings.filter(func(b): return b.team == 1).map(func(b): return b.kind.left(5) + (str(b.tier) if b.def.has("teaches") else ""))])
		print("seed %s took %d ms" % [word, Time.get_ticks_msec() - start])
	quit()
