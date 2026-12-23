extends SceneTree
## Pictures of the techniques: godot --path . --windowed --resolution 1600x720 -s tests/techniques.gd -- folder

const Skills = preload("res://scripts/skills.gd")
const SHOW := [["fighter", 6], ["fighter", 15], ["barbarian", 20], ["monk", 10], ["rogue", 10], ["rogue", 20]]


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
	main.hud.banner.modulate.a = 0.0
	var at := Vector2(24, 112)
	for c in sim.blocked.keys():
		if Vector2(c).distance_to(at) < 14:
			sim.blocked.erase(c)
			sim.astar.set_point_solid(c, false)
	main.view.decor.clear()
	main.camera.zoom = Vector2(2.2, 2.2)
	for x in SHOW:
		sim.units.clear()
		sim.effects.clear()
		var u = sim.add_unit(x[0], x[1], 0, at)
		var far: float = 3.5 if u.stats.technique.range > 3.0 else 1.0
		for i in 5:
			var o = sim.add_unit("orc", 0, 1, at + Vector2(far + i % 2, -1.5 + i * 0.7))
			o.max_hp = 9999
			o.hp = 9999
			o.rooted = INF
		main.look_at_cell(at + Vector2(1.5, 0))
		main.selected = [u]
		for i in 40:
			sim.tick(1.0 / 30.0)
			if u.tech_ready > sim.time:
				break
		for i in 5:
			sim.tick(1.0 / 30.0)
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/t_%s_%d.png" % [OS.get_cmdline_user_args()[0], x[0], x[1]])
	quit()
