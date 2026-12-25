extends SceneTree
## Pictures of the Runeforged at work: rockets in the air, all three Marks, the powers.
## python tools/hidden.py 90 godot --path . --windowed --resolution 1600x720 -s tests/machines.gd -- folder [night]

const Realms = preload("res://scripts/realms.gd")
const Data = preload("res://scripts/data.gd")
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


## Lets time pass by itself, without the screen.
func skip(seconds: float, until := Callable()) -> void:
	for i in int(seconds / DT):
		main.sim.tick(DT)
		if until.is_valid() and until.call():
			return


func _play() -> void:
	for i in 5:
		await process_frame
	main.begin({"realm": "rune", "name": "The Runeforged", "colour": 2})
	var sim = main.sim
	sim.rival = null
	main.hud.visible = false
	main.paused = true
	var night := "night" in OS.get_cmdline_user_args()
	sim.time = 430.0 if night else 60.0
	var tag := "n_" if night else "d_"
	var c := Vector2(sim.HOME) + Vector2(14, 6)
	for y in range(-14, 15):
		for x in range(-14, 24):
			var cell := Vector2i(c) + Vector2i(x, y)
			if not Rect2i(0, 0, sim.SIZE, sim.SIZE).has_point(cell):
				continue
			if sim.blocked.get(cell, "") in ["tree", "rock", "water"]:
				sim.blocked.erase(cell)
				sim._solid(cell, false)
			sim.sights[0].found.set_pixelv(cell, Color.WHITE)
	for block in main.view.decor:
		main.view.decor[block] = main.view.decor[block].filter(func(d): return d.pos.distance_to(c) > 19.0)
	main.camera.zoom = Vector2(1.5, 1.5)
	# Every machine at every Mark.
	var row := 0
	for kind in ["skyeye", "falcon", "rhino", "mechanist", "cannon", "spider", "marauder"]:
		for mark in 3:
			var u = sim.add_unit(kind, 0, 0, c + Vector2(row * 1.5 - 7.0 + mark * 2.8, mark * 2.8 - row * 1.5 + 2.0))
			u.mark = mark + 1
			u.refresh(true)
			u.facing = Vector2(1, 1).normalized()
			u.stats.attacks = 0
		row += 1
	for kind in ["boilerhouse", "boilerhouse", "scriptorium", "skymast"]:
		sim.add_building(kind, 0, sim.nearest_free(Vector2i(sim.HOME) + Vector2i(-6, 6)))
	main.look_at_cell(c + Vector2(1.5, 1))
	skip(0.3)
	await shot(tag + "marks.png")
	sim.units = sim.units.filter(func(u): return u.level > 0 and u.pos.distance_to(c) > 40.0)
	# A cannon, a spider and what they do to an orc camp.
	var gun = sim.add_unit("cannon", 0, 0, c + Vector2(-6, 0))
	var spider = sim.add_unit("spider", 0, 0, c + Vector2(-4, 4))
	sim.add_unit("skyeye", 0, 0, c + Vector2(2, 4)).stats.attacks = 0   # somebody has to see the camp at night
	for i in 3:
		sim.add_unit("mechanist", 0, 0, c + Vector2(-1, -3 + i * 2.5))
	var camp: Array = range(6).map(func(i): return sim.add_unit("ogre", 0, 1, c + Vector2(6 + i % 2 * 1.4, -1 + floori(i / 2.0) * 1.8)))
	for o in camp:
		o.stats.attacks = 0
		o.stats.speed = 0.0
		o.max_hp = 400
		o.hp = 400
	main.camera.zoom = Vector2(1.3, 1.3)
	main.look_at_cell(c + Vector2(0.5, 1))
	skip(8.0, func(): return sim.units.any(func(u): return u.rocket))
	skip(0.1)
	await shot(tag + "r1_launch.png")
	for i in 7:
		skip(0.45)
		await shot(tag + "r%d.png" % (i + 2))
	skip(6.0, func(): return sim.effects.any(func(e): return e.type == "impact" and e.t > 0.1))
	await shot(tag + "r9_impact.png")
	skip(0.3)
	await shot(tag + "r9_later.png")
	skip(9.0, func(): return sim.units.any(func(u): return u.rocket and u.flown() > 0.4))
	for u in sim.units:
		if u.rocket and u.flown() > 0.3:
			sim._kill(u, null)
			break
	skip(0.12)
	await shot(tag + "burst.png")
	for id in ["repulse", "armada"]:
		sim.charge[0][id] = 1.0
		var said: String = sim.use_power(id, c + (Vector2(6, 1) if id == "repulse" else Vector2(0, 2)))
		if said != "":
			print("FAIL ", id, ": ", said)
		skip(0.25)
		await shot(tag + id + ".png")
	skip(1.2)
	await shot(tag + "armada_later.png")
	var marauder = sim.units.filter(func(u): return u.kind == "marauder")
	skip(3.0, func(): return sim.effects.any(func(e): return e.type == "shell" and e.t > 0.3))
	if not marauder.is_empty():
		main.look_at_cell(marauder[0].pos)
	main.camera.zoom = Vector2(2, 2)
	await shot(tag + "shells.png")
	quit()
