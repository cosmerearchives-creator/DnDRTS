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
	for i in 4:
		main.sim.tick(1.0 / 30.0)
		await process_frame
	await create_timer(0.4).timeout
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
	sim.add_unit("gobbat", 0, 0, spots.torch + Vector2(1, 4)).stats.attacks = 0
	sim.time = 440.0
	await shot("sonar.png", spots.torch)
	quit()
