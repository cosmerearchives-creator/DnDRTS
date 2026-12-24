extends SceneTree
## Times the simulation in a 120 unit battle: godot --headless --path . -s tests/bench.gd

const Sim = preload("res://scripts/sim.gd")


func _initialize() -> void:
	for spread in [["marching", 40, 0.0], ["fighting", 6, 0.0], ["marching at night", 40, 430.0], ["fighting at night", 6, 430.0]]:
		var s = Sim.new(4)
		s.new_game()
		s.time = spread[2]
		s.next_raid = INF
		var mine: Array = []
		for i in 60:
			mine.append(s.add_unit("fighter", 10, 0, Vector2(10 + i % 8, 20 + floori(i / 8.0))))
			var foe = s.add_unit("ogre", 0, 1, Vector2(10 + spread[1] + i % 8, 20 + floori(i / 8.0)))
			foe.max_hp = 5000
			foe.hp = 5000
		s.order_move(mine, Vector2(30, 24), true)
		var worst := 0
		var start := Time.get_ticks_usec()
		for i in 150:
			var t := Time.get_ticks_usec()
			s.tick(1.0 / 30.0)
			worst = maxi(worst, Time.get_ticks_usec() - t)
		print("%s: %d units, average %.2f ms, worst %.2f ms" % [spread[0], s.units.size(), (Time.get_ticks_usec() - start) / 150000.0, worst / 1000.0])
	quit()
