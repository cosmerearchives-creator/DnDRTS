extends SceneTree
## Pictures of all twelve classes fighting: godot --path . --windowed --resolution 1600x720 -s tests/classes.gd -- folder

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
	var at := Vector2(24, 112)
	for c in sim.blocked.keys():
		if Vector2(c).distance_to(at) < 12:
			sim.blocked.erase(c)
			sim.astar.set_point_solid(c, false)
	var i := 0
	for kind in Data.CLASSES:
		var far: float = 0.9 if Data.CLASSES[kind].range < 2.0 else 3.5
		var side := Vector2(1, -1) * (i % 6 - 2.5) * 1.5 + Vector2(1, 1) * (3.2 * floori(i / 6.0) - 2.0)
		var u = sim.add_unit(kind, 7, 0, at + side)
		var o = sim.add_unit("orc", 0, 1, at + side + Vector2(far, 0).rotated(0.8) * 0.6)
		o.max_hp = 9999
		o.hp = 9999
		u.target = o
		i += 1
	main.camera.zoom = Vector2(2.4, 2.4)
	main.look_at_cell(at)
	main.paused = true
	for shot in 4:
		for t in [40, 6, 45, 55][shot]:
			sim.tick(1.0 / 30.0)
		for k in 4:
			await process_frame
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/c%d.png" % shot)
	quit()
