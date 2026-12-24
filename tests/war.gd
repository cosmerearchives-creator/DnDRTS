extends SceneTree
## When the warchief goes to war if nobody touches him, and with what: godot --headless --path . -s tests/war.gd -- level realm [seed]

const Sim = preload("res://scripts/sim.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var s = Sim.new(int(a[2]) if a.size() > 2 else 1)
	s.new_game()
	s.rival.play(s, a[1], a[0])
	var stirred := 0.0
	while s.rival.attacks == 0 and s.time < 3600.0:
		s.tick(1.0 / 30.0)
		if s.rival.stirred and stirred == 0.0:
			stirred = s.time
	var left: float = s.time
	var sent: int = s.rival.war.size()
	while s.result == "" and s.time < left + 420.0:
		s.tick(1.0 / 30.0)
	print("%-6s %s: scouts after %.1f min, war after %.1f min with %d (strength %d), %s" % [a[0], a[1], stirred / 60.0, left / 60.0, sent, s.rival.war_strength,
		"your base fell %.1f min later" % ((s.time - left) / 60.0) if s.result == "defeat" else "you still stand"])
	quit()
