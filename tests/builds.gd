extends SceneTree
## Pictures of imported builds and their attacks: godot --path . --windowed --resolution 1600x720 -s tests/builds.gd -- folder

const Skills = preload("res://scripts/skills.gd")
const SHOW := ["spell_burning_hands", "spell_lightning_bolt", "spell_fireball", "spell_chain_lightning", "spell_wall_of_fire", "spell_animate_objects", "spell_meteor_swarm", "spell_eyebite", "rts_thorn_cyclone"]

var main


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_play.call_deferred()


func shot(name: String) -> void:
	for k in 4:
		await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + name)


func _play() -> void:
	for i in 5:
		await process_frame
	main.begin()
	var sim = main.sim
	main.paused = true
	var id: String = sim.builds.keys()[0]
	var hero: Dictionary = sim.builds[id]
	sim.gold = 50000
	sim.add_building("barracks", 0, sim.HOME + Vector2i(7, -1))
	sim.add_building("house", 0, sim.HOME + Vector2i(4, -1))
	var school = sim.add_building("shrine", 0, sim.HOME + Vector2i(7, 3))
	for i in 3:
		sim.queue_recruit(id)
	for i in 30 * 7:
		sim.tick(1.0 / 30.0)
	main.hud.show_page("recruit")
	await shot("b_recruit.png")
	main.selected = [school]
	await shot("b_school.png")
	var at := Vector2(24, 112)
	for c in sim.blocked.keys():
		if Vector2(c).distance_to(at) < 14:
			sim.blocked.erase(c)
			sim.astar.set_point_solid(c, false)
	main.view.decor.clear()
	main.view.near_decor.clear()
	main.hud.banner.modulate.a = 0.0
	main.camera.zoom = Vector2(1.6, 1.6)
	for skill in SHOW:
		sim.units.clear()
		sim.zones.clear()
		sim.effects.clear()
		var b: Dictionary = hero.duplicate()
		b.plan = [{"level": 1, "skill": skill}]
		var u = sim.add_unit("commoner", 0, 0, at)
		u.build = b
		u.kind = "wizard"
		u.level = 20
		u.refresh(true)
		var far := minf(5.0, u.stats.range - 0.5)
		for i in 7:
			var o = sim.add_unit("orc", 0, 1, at + Vector2(far + i % 3 * 0.8, -1.0 + i * 0.4))
			o.max_hp = 9999
			o.hp = 9999
			o.rooted = INF
		main.look_at_cell(at + Vector2(2.5, 0))
		main.selected = [u]
		for i in 12:
			sim.tick(1.0 / 30.0)
			if u.struck > 0.0 and sim.time - u.struck < 1.0:
				break
		for i in 35 if Skills.ROWS[skill][2] in ["zone", "spirit"] or skill == "spell_eyebite" else 5:
			sim.tick(1.0 / 30.0)
		await shot("b_%s.png" % skill)
	quit()
