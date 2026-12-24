extends SceneTree
## Pictures of the lights by day and at night: python tools/hidden.py 60 godot --path . --windowed --resolution 1600x720 -s tests/night.gd -- folder

const Realms = preload("res://scripts/realms.gd")
var main
var out := ""


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_play()


func shot(file: String, cell: Vector2) -> void:
	main.look_at_cell(cell)
	for i in 8:
		main.sim.tick(1.0 / 30.0)
		await process_frame
	await create_timer(0.4 if not file.contains("towers") else 3.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file))


func _play() -> void:
	for i in 5:
		await process_frame
	main.begin({"realm": "crown", "name": "The Crown", "colour": 0})
	var sim = main.sim
	sim.next_raid = INF
	sim.rival = null
	var home := Vector2(sim.HOME)
	for i in 6:
		sim._enlist(sim.add_unit("commoner", 0, 0, home + Vector2(9 + i % 3, 1 + floori(i / 3.0))), sim.builds[["man_at_arms", "longbowman", "priest"][i % 3]], 6)
	sim.add_building("roost", 0, sim.HOME + Vector2i(5, -4))
	var spots := {}
	for l in sim.lights:
		if not spots.has(l.kind):
			spots[l.kind] = l.pos
			sim.add_unit("fighter", 6, 0, l.pos + Vector2(3, 1))
			sim.add_unit("orc", 0, 1, l.pos + Vector2(-3, -9)).stats.attacks = 0
			sim.add_building("hut", 1, Vector2i(l.pos) + Vector2i(2, -8))
	for when in [["day", 60.0], ["dusk", 395.0], ["night", 430.0]]:
		sim.time = when[1]
		await shot("home_%s.png" % when[0], home + Vector2(6, 1))
		if when[0] != "dusk":
			for kind in spots:
				await shot("%s_%s.png" % [kind, when[0]], spots[kind])
	var row := 0
	for kind in ["house", "barracks", "vault", "chapel", "tower", "citadel", "menagerie", "forge", "suntower", "wall"]:
		sim.add_building(kind, 0, sim.HOME + Vector2i(-1 + (row % 4) * 4, 5 + floori(row / 4.0) * 4))
		row += 1
	await shot("base_night.png", home + Vector2(6, 8))
	# The light towers, side by side on open ground.
	var open := Vector2(sim.HOME) + Vector2(26, 6)
	for i in 3:
		var at: Vector2i = sim.nearest_free(Vector2i(open + Vector2(9 * i, -9 * i)))
		sim.add_building(["beacon", "brazier", "lantern"][i], 0, at)
		sim.add_unit("fighter", 6, 0, Vector2(at) + Vector2(2, 2))
	sim.time = 60.0
	await shot("towers_day.png", open + Vector2(9, -9))
	sim.time = 450.0
	await shot("towers_night.png", open + Vector2(9, -9))
	for i in 3:
		await shot("%s_night.png" % ["beacon", "brazier", "lantern"][i], open + Vector2(9 * i, -9 * i))
	sim.add_unit("gobbat", 0, 0, spots.torch + Vector2(1, 4)).stats.attacks = 0
	sim.time = 440.0
	await shot("sonar.png", spots.torch)
	quit()
