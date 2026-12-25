extends SceneTree
## A whole match between players of the same skill, one of them in your place, with the warchief in the middle:
## godot --headless --path . -s tests/match.gd -- level rivals [seed] [minutes]

const Sim = preload("res://scripts/sim.gd")
const Rival = preload("res://scripts/rival.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var s = Sim.new(int(a[2]) if a.size() > 2 else 1, a[4] if a.size() > 4 else "ring")
	s.new_game(int(a[1]))
	# Everyone sits everywhere once in four seeds.
	var all := ["crown", "ember", "horde", "rune"]
	var realms: Array = range(3).map(func(i): return all[(i + s.rng.seed) % 4]) + [all[s.rng.randi() % 4]]
	s.partner = Rival.new(0)
	s.partner.play(s, realms[0], a[0])
	for u in s.units:
		if u.team == 0:
			u.guard = true
	for o in s.others:
		o.play(s, realms[o.me - 1], a[0])
	s.rival.play(s, realms[3], a[0])
	var players: Array = [s.partner, s.rival] + s.others
	var news: Array = []
	var aims := {}
	var slowest := 0
	var worked := 0
	var tolls := {}
	while s.result == "" and s.time < (float(a[3]) if a.size() > 3 else 45.0) * 60:
		var t := Time.get_ticks_usec()
		s.tick(1.0 / 30.0)
		t = Time.get_ticks_usec() - t
		worked += t
		slowest = maxi(slowest, t)
		for side in s.gone:
			if not tolls.has(side):
				tolls[side] = s.time
				news.append("%s out at %.1f" % [realms[[0, 3, 1, 2][side]] if side != 1 else "warchief", s.time / 60.0])
		if not tolls.has("hoard") and s.rival.hall(s) == null:
			tolls["hoard"] = true
			news.append("hoard taken at %.1f" % (s.time / 60.0))
		for p in players:
			if p.attacks > aims.get([p.me, "n"], 0):
				aims[[p.me, "n"]] = p.attacks
				aims[[p.me, p.aim]] = aims.get([p.me, p.aim], 0) + 1
	var line := ""
	for p in players:
		line += " | %d %s%s: %d+%d, %d buildings, attacks" % [p.me, realms[[0, 3, 1, 2][p.me]], "" if not p.me in s.gone else " (out)", p.band(s).size(), p.pack(s).size(), s.buildings.filter(func(b): return b.team == p.me).size()]
		for to in range(-1, s.sides):
			if aims.has([p.me, to]):
				line += " %dx%s" % [aims[[p.me, to]], "?" if to < 0 else str(to)]
	print("%s seed %s: %.1f min %s; %s%s | %.2f ms a step, worst %.0f" % [a[0], a[2] if a.size() > 2 else "1", s.time / 60.0, s.result, ", ".join(news), line, worked / 1000.0 / s.ticks, slowest / 1000.0])
	quit()
