extends SceneTree
## Pictures of the sea: the whole map, the four yards, the fleets, a sub hidden and firing.
## python tools/hidden.py 90 godot --path . --windowed --resolution 1600x720 -s tests/sea.gd -- folder [night]

const DT := 1.0 / 30.0
var main
var out := ""


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_play()


func shot(file: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file))


func skip(seconds: float, until := Callable()) -> void:
	for i in int(seconds / DT):
		main.sim.tick(DT)
		if until.is_valid() and until.call():
			return


func _play() -> void:
	for i in 5:
		await process_frame
	main.begin({"realm": "rune", "name": "The Runeforged", "colour": 2}, "normal", 1, true)
	var sim = main.sim
	sim.rival = null
	sim.others = []
	sim.time = 430.0 if "night" in OS.get_cmdline_user_args() else 60.0
	sim.gold = 50000
	for y in sim.SIZE:
		for x in sim.SIZE:
			sim.sights[0].found.set_pixel(x, y, Color.WHITE)
	sim.sights[0].known.copy_from(sim.sights[0].found)
	# A yard from home.
	var spot := Vector2i(-1, -1)
	var near := INF
	for y in range(-20, 21):
		for x in range(-20, 21):
			var c: Vector2i = sim.HOME + Vector2i(x, y)
			if sim.can_place("runeyard", c) and Vector2(x, y).length() < near:
				near = Vector2(x, y).length()
				spot = c
	print("PASS yard spot" if spot.x >= 0 else "FAIL yard spot")
	sim.add_building("drillhall", 0, sim.nearest_free(sim.HOME + Vector2i(-6, 4)))
	sim.add_building("runeyard", 0, spot)
	print("PASS the yard is offered" if main.hud.tiles.has("runeyard") and main.hud.tiles.has("sub") else "FAIL the yard is offered")
	main.hud.show_page("monstrous")
	print("PASS a sub can be ordered" if sim.queue_recruit("sub") else "FAIL a sub can be ordered")
	skip(40.0, func(): return sim.units.any(func(u): return u.kind == "sub"))
	print("PASS the sub arrives afloat" if sim.units.any(func(u): return u.kind == "sub" and sim.is_water(Vector2i(u.pos.floor()))) else "FAIL the sub arrives afloat")
	main.look_at_cell(Vector2(spot) + Vector2(2, -2))
	main.camera.zoom = Vector2(1.5, 1.5)
	skip(6.0)
	await shot("s1_yard.png")
	# The other three yards and everything that swims, out on the open water.
	var c := Vector2(74, 74)
	var k := 0
	for kind in ["crownyard", "emberyard", "hordeyard"]:
		var at := Vector2i(-1, -1)
		for y in range(20, 124):
			var cell := Vector2i(46 + k * 10, y)
			if at.x < 0 and sim.is_free(cell) and sim.is_free(cell + Vector2i(1, 1)) and sim.on_shore(cell, 2):
				at = cell
		if at.x >= 0:
			sim.add_building(kind, 0, at)
			main.look_at_cell(Vector2(at) + Vector2(1, 1))
			main.camera.zoom = Vector2(1.8, 1.8)
			skip(0.2)
			await shot("s2_%s.png" % kind)
		k += 1
	var row := 0
	for kind in ["serpent", "eel", "turtle", "sub"]:
		var u = sim.add_unit(kind, 0, 0, c + Vector2(row * 2.2 - 4.0, -row * 0.6))
		u.facing = Vector2(1, 0.4).normalized()
		u.stats.attacks = 0
		row += 1
	main.look_at_cell(c)
	main.camera.zoom = Vector2(2, 2)
	skip(0.5)
	await shot("s3_fleet.png")
	# A foe's sub, unseen until it shoots.
	var theirs = sim.add_unit("sub", 0, 2, c + Vector2(2, 9))
	var post = sim.add_building("boltcaster", 0, sim.nearest_free(Vector2i(92, 98)))
	skip(0.5)
	await shot("s4_fire_before.png")
	var mine = sim.units.filter(func(u): return u.team == 0 and u.kind == "sub").back()
	mine.stats.attacks = 1
	sim.order_attack([mine], post)
	post.team = 2
	skip(12.0, func(): return sim.effects.any(func(e): return e.type == "shell" and e.t > 0.15))
	main.look_at_cell(mine.pos)
	await shot("s5_shell.png")
	theirs.pos = mine.pos + Vector2(-4, 1)
	post.alive = false
	mine.target = null
	sim.order_attack([mine], theirs)
	skip(8.0, func(): return sim.effects.any(func(e): return e.type == "torpedo" and e.t > 0.15))
	await shot("s6_torpedo.png")
	main.camera.zoom = Vector2(0.55, 0.55)
	main.look_at_cell(Vector2(72, 72))
	skip(0.2)
	await shot("s7_map.png")
	quit()
