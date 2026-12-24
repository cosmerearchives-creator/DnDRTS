extends SceneTree
## How long the same defender holds out against a hostile warchief, which no match has now: godot --headless --path . -s tests/duel.gd -- level his_realm your_realm [seed]
## Your side is played by the warchief's own code on normal. It never attacks, so nobody can win, only last longer.

const Sim = preload("res://scripts/sim.gd")
const Rival = preload("res://scripts/rival.gd")
const LAST := 900   # seconds of the match at most


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var s = Sim.new(int(a[3]) if a.size() > 3 else 1)
	s.new_game()
	s.rival.play(s, a[1], a[0])
	s.rival.hostile = true
	s.partner = Rival.new(0)
	s.partner.play(s, a[2], "normal")
	for u in s.units:
		if u.team == 0:
			u.guard = true
	var lost := 0
	var sent := 0.0
	var out := {}
	var standing := {}
	while s.result == "" and s.time < LAST:
		s.tick(1.0 / 30.0)
		if s.ticks % 30 > 0:
			continue
		for u in s.units:
			if u.team == 1 and (s.rival.band(s).has(u) or s.rival.pack(s).has(u)) and not u.guard and not out.has(u.id):
				out[u.id] = true
				sent += s.rival.worth(u)
		var now := {}
		for b in s.buildings:
			if b.team == 0:
				now[b.id] = true
		for id in standing:
			if not now.has(id):
				lost += 1
		standing = now
	print("%-6s %s against %s, seed %s: %s after %d s, %d buildings lost, sent %d, he has %d people and %d beasts, you %d and %d" % [a[0], a[1], a[2], a[3] if a.size() > 3 else "1",
		"your base fell" if s.result == "defeat" else "you still stand", s.time, lost, sent, s.rival.band(s).size(), s.rival.pack(s).size(), s.partner.band(s).size(), s.partner.pack(s).size()])
	quit()
