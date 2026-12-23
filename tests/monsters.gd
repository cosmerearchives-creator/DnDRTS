extends SceneTree
## Pictures of the monsters: godot --path . --windowed --resolution 1600x720 -s tests/monsters.gd -- folder

const Data = preload("res://scripts/data.gd")


func _initialize() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_play.call_deferred(main)


func _play(main) -> void:
	for i in 5:
		await process_frame
	main.begin()
	var sim = main.sim
	main.paused = true
	sim.next_raid = INF
	var at := Vector2(sim.LAIR) + Vector2(-3, 5)
	main.camera.zoom = Vector2(1.3, 1.3)
	main.look_at_cell(at)
	await _save("m_lair.png")
	at = Vector2(24, 112)
	for c in sim.blocked.keys():
		if Vector2(c).distance_to(at) < 12:
			sim.blocked.erase(c)
			sim.astar.set_point_solid(c, false)
	var i := 0
	for kind in ["skeleton", "shaman", "lich", "troll", "giant", "dragon"]:
		var side := Vector2(1, -1) * (i % 3 - 1.0) * 3.6 + Vector2(1, 1) * (4.0 * floori(i / 3.0) - 2.5)
		var u = sim.add_unit(kind, 0, 1, at + side)
		var o = sim.add_unit("fighter", 20, 0, at + side + Vector2(minf(u.stats.range, 3.0), 0).rotated(0.8))
		o.max_hp = 99999
		o.hp = 99999
		u.target = o
		i += 1
	main.camera.zoom = Vector2(1.9, 1.9)
	main.look_at_cell(at)
	for shot in 5:
		for t in [6, 6, 8, 40, 40][shot]:
			sim.tick(1.0 / 30.0)
		await _save("m%d.png" % shot)
	quit()


func _save(file: String) -> void:
	for k in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + file)
