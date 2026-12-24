extends SceneTree
## Plays the real game with simulated fingers on a phone-shaped screen and saves screenshots.
## godot --path . --windowed --resolution 1600x720 -s tests/shots.gd -- <output folder>

const Data = preload("res://scripts/data.gd")
const HOME := Vector2(14, 108)
const LAIR := Vector2(110, 14)
var main
var out := ""


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	if not load("res://scripts/main.gd").can_instantiate():
		quit(1)
		return
	create_timer(40.0).timeout.connect(func(): print("FAIL timed out"); quit(1))
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 720)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_play()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func skip(seconds: float) -> void:
	for i in int(seconds * 30):
		main.sim.tick(1.0 / 30.0)


## Goes through the same path as a real touch, including emulated mouse for buttons.
func finger(p: Vector2, down: bool, index := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = down
	e.position = root.get_final_transform() * p
	Input.parse_input_event(e)
	await frames(2)


func slide(a: Vector2, b: Vector2, index := 0) -> void:
	for i in range(1, 6):
		var e := InputEventScreenDrag.new()
		e.index = index
		e.position = root.get_final_transform() * a.lerp(b, i / 5.0)
		e.relative = root.get_final_transform().basis_xform((b - a) / 5.0)
		Input.parse_input_event(e)
	await frames(2)


func tap(p: Vector2) -> void:
	await finger(p, true)
	await finger(p, false)


func swipe(a: Vector2, b: Vector2) -> void:
	await finger(a, true)
	await slide(a, b)
	await finger(b, false)


func at(cell: Vector2) -> Vector2:
	return main._to_view(main.View.to_screen(cell))


func mid(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func tile(kind: String) -> Vector2:
	return mid(main.hud.tiles[kind].button)


func shot(file: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file))


func expect(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])


func fits(what: String) -> void:
	var need: float = main.hud.panel.get_combined_minimum_size().y
	expect(need <= root.get_visible_rect().size.y, "%s page fits (%d of %d)" % [what, need, root.get_visible_rect().size.y])


func _play() -> void:
	await frames(5)
	main.begin()
	await frames(3)
	var sim = main.sim
	var hud = main.hud
	sim.gold = 30000
	print("screen ", root.get_visible_rect().size)
	fits("build")
	await tap(tile("house"))
	expect(not sim.build.is_empty(), "tapping a tile starts a building")
	expect(main.army().is_empty() and not main.placing, "the tap did not leak through to the map")
	var g: int = sim.gold + sim.build.spent
	await finger(tile("house"), true)
	await create_timer(0.7).timeout
	await finger(tile("house"), false)
	expect(sim.build.is_empty() and sim.gold == g, "holding a tile cancels and refunds")
	await tap(tile("house"))
	skip(7)
	await tap(tile("house"))
	expect(main.placing and hud.act.place.visible, "tapping a ready tile starts placement")
	var from: Vector2 = main.mouse
	var goal := at(HOME + Vector2(5, 0))
	await swipe(Vector2(300, 400), Vector2(300, 400) + goal - from)
	await shot("1_placing.png")
	await tap(mid(hud.act.place))
	expect(sim.has_building("house") and not main.placing, "drag, then Place here, builds it")
	for step in [["refinery", Vector2i(4, -6)], ["barracks", Vector2i(7, -1)], ["shrine", Vector2i(7, 3)], ["range", Vector2i(10, 2)], ["tower", Vector2i(10, 0)], ["gloom", Vector2i(5, 7)], ["house", Vector2i(1, -4)]]:
		sim.start_build(step[0])
		skip(13)
		# A tree or rock may stand on the spot, they differ every match: then the nearest one that is free.
		var spots := range(49).map(func(i): return step[1] + Vector2i(i % 7 - 3, floori(i / 7.0) - 3))
		spots.sort_custom(func(a, b): return (a - step[1]).length_squared() < (b - step[1]).length_squared())
		expect(spots.any(func(c): return sim.place_build(sim.HOME + c)), "place " + step[0])

	var cam: Vector2 = main.camera.position
	await finger(Vector2(400, 300), true, 0)
	await finger(Vector2(600, 300), true, 1)
	for i in range(1, 11):
		await slide(Vector2(400 + i * 10 - 10, 300), Vector2(400 + i * 10, 300), 0)
		await slide(Vector2(600 + i * 10 - 10, 300), Vector2(600 + i * 10, 300), 1)
	expect(main.camera.position.distance_to(cam - Vector2(100, 0) / main.camera.zoom.x) < 5.0, "two fingers move the map")
	expect(absf(main.camera.zoom.x - 1.0) < 0.03, "without zooming (%.2f)" % main.camera.zoom.x)
	await finger(Vector2(700, 300), false, 1)
	var rest: Vector2 = main.camera.position
	await slide(Vector2(500, 300), Vector2(200, 600), 0)
	expect(not main.dragging and main.camera.position == rest, "a leftover finger does nothing")
	await finger(Vector2(200, 600), false, 0)
	expect(main.selected.is_empty(), "and selects nothing")
	main.camera.zoom = Vector2.ONE
	main.camera.position = cam
	await frames(2)
	await finger(Vector2(400, 300), true, 0)
	await finger(Vector2(600, 300), true, 1)
	await frames(1)
	var ground: Vector2 = main.View.to_cell(root.get_canvas_transform().affine_inverse() * Vector2(400, 300))
	await slide(Vector2(600, 300), Vector2(700, 300), 1)
	expect(absf(main.camera.zoom.x - 1.5) < 0.02, "pinch zooms (%.2f)" % main.camera.zoom.x)
	expect(at(ground).distance_to(Vector2(400, 300)) < 4.0, "the ground stays under the still finger")
	await finger(Vector2(700, 300), false, 1)
	await finger(Vector2(400, 300), false, 0)
	expect(main.selected.is_empty(), "pinching selects nothing")
	main.camera.zoom = Vector2.ONE
	main.look_at_cell(HOME + Vector2(4, 1))
	await frames(2)

	cam = main.camera.position
	await swipe(at(HOME + Vector2(0, 4)) - Vector2(150, 40), at(HOME + Vector2(6, 6)) + Vector2(100, 40))
	expect(main.camera.position == cam, "one finger drag leaves the map still")
	expect(main.army().size() >= 5, "one finger drag picks up the commoners (%d)" % main.army().size())
	await swipe(Vector2(100, 200), Vector2(200, 260))
	expect(main.army().size() >= 5, "an empty swipe keeps the selection")
	var shrine = sim.buildings.filter(func(b): return b.kind == "shrine" and b.team == 0)[0]
	await tap(at(shrine.pos) - Vector2(0, 10))
	expect(main.pupils.size() >= 5 and hud.page == "info", "tapping the circle asks which class")
	await shot("2_classes.png")
	fits("info")
	var list = hud.class_grid.get_parent().get_parent()
	await swipe(mid(list) + Vector2(0, 50), mid(list) - Vector2(0, 60))
	expect(list.scroll_vertical > 0, "swiping scrolls the class list")
	expect(main.pupils.size() >= 5, "and picks nobody by accident")
	list.ensure_control_visible(hud.class_buttons.wizard)
	await frames(2)
	await tap(mid(hud.class_buttons.wizard))
	expect(sim.units.filter(func(u): return (u.goal_building == shrine or u.inside == shrine) and u.learn == "wizard").size() >= 5, "picking wizard sends them to train")
	skip(9)
	await tap(mid(hud.act.clear))
	expect(main.selected.is_empty() and hud.page == "operational", "Deselect works and the menu returns")
	await tap(at(shrine.pos) - Vector2(0, 10))
	expect(main.selected == [shrine] and hud.page == "info", "tapping the shrine opens its page")
	await shot("2_training.png")
	fits("school")
	await tap(mid(hud.upgrade_button))
	expect(shrine.upgrading > 0.0, "upgrade button works")

	var id: String = sim.builds.keys()[0]
	await tap(mid(hud.tabs.intelligent))
	await shot("6_recruit.png")
	fits("recruit")
	await tap(tile(id))
	await tap(tile(id))
	expect(sim.recruits.count(id) == 2, "tapping a portrait twice buys two")
	await finger(tile(id), true)
	await create_timer(0.7).timeout
	await finger(tile(id), false)
	expect(sim.recruits.count(id) == 1, "holding it cancels one")
	skip(4)
	expect(sim.units.any(func(u): return not u.build.is_empty() and u.order == "train"), "the new recruit heads for school alone")
	main.import_build("res://builds/%s.zip" % id)
	await frames(3)
	expect(sim.builds.size() == 1 and hud.tiles.has(id), "importing the same build again replaces it")

	# The dark: what nobody has found is not drawn and cannot be tapped.
	var foe = sim.units.filter(func(u): return u.team == 1)[0]
	expect(foe.hidden and main.view.pick(main.View.to_screen(foe.pos) - Vector2(0, 11)) == null, "a foe in the dark cannot be tapped")
	main.camera.zoom = Vector2(0.5, 0.5)
	main.look_at_cell(HOME + Vector2(10, -6))
	await shot("10_dark.png")
	main.camera.zoom = Vector2(1.0, 1.0)
	main.look_at_cell(HOME + Vector2(5, 7))
	main.selected = [sim.buildings.filter(func(b): return b.kind == "gloom" and b.team == 0)[0]]
	await shot("11_gloom.png")
	fits("gloom tower")
	main.selected = []

	var army: Array = []
	for i in 10:
		army.append(sim.add_unit("warlock", 20, 0, LAIR + Vector2(-11 + i % 2, 4 + i * 0.5)))
	for i in 6:
		army.append(sim.add_unit("fighter", 20, 0, LAIR + Vector2(-9, 3 + i)))
	var row := 0
	for kind in Data.CLASSES:
		army.append(sim.add_unit(kind, 20, 0, LAIR + Vector2(-13 + row % 2, 2 + row * 0.7)))
		row += 1
	main.look_at_cell(LAIR + Vector2(-5, 5))
	await frames(2)
	await tap(mid(hud.act.army))
	expect(main.army().size() >= 16, "All army selects trained troops")
	await tap(mid(hud.act.attack))
	await tap(at(LAIR + Vector2(-7, 8)))
	expect(army.all(func(u): return u.order in ["amove", "attack"]), "Attack move then tap sends them %s" % [army.filter(func(u): return u.order != "amove").map(func(u): return [u.kind, u.order, u.alive, main.attack_mode])])
	for i in 80:
		skip(0.1)
		if sim.effects.any(func(e): return e.type == "eldritch" and e.t >= 0.0 and e.t < 0.1):
			break
	await shot("3_battle.png")
	main.camera.zoom = Vector2(0.6, 0.6)
	await shot("12_their_gloom.png")
	# His base, as if there were no fog.
	for t in sim.units + sim.buildings:
		t.hidden = false
	main.view.get_child(1).visible = false
	main.paused = true
	main.camera.zoom = Vector2(0.75, 0.75)
	main.look_at_cell(LAIR + Vector2(0, 2))
	await shot("13_rival.png")
	main.paused = false
	main.view.get_child(1).visible = true
	main.camera.zoom = Vector2(2.2, 2.2)
	main.look_at_cell(army[0].pos + Vector2(3, 0))
	await shot("4_close.png")
	main.camera.zoom = Vector2.ONE
	main.look_at_cell(Vector2(sim.OUTPOST) + Vector2(3, 3))
	await shot("5_snow.png")
	main.look_at_cell(Vector2(66, 84))
	await shot("7_lake.png")
	main.camera.zoom = Vector2(0.5, 0.5)
	main.look_at_cell(Vector2(70, 58))
	await shot("8_borders.png")
	main.camera.zoom = Vector2(1.25, 1.25)
	main.look_at_cell(HOME + Vector2(5, 0))
	await shot("9_base.png")
	# Drawing cost with a big fight on screen.
	for i in 50:
		sim.add_unit("warlock", 10, 0, LAIR + Vector2(-9 + i % 10, 5 + i * 0.1))
		sim.add_unit("ogre", 0, 1, LAIR + Vector2(-8 + i % 10, 11 + i * 0.1))
	main.camera.zoom = Vector2(0.8, 0.8)
	main.look_at_cell(LAIR + Vector2(-5, 8))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await frames(10)
	var start := Time.get_ticks_usec()
	await frames(120)
	var total := (Time.get_ticks_usec() - start) / 120000.0
	main.paused = true
	await frames(3)
	start = Time.get_ticks_usec()
	await frames(120)
	print("drawing alone: %.1f ms per frame" % ((Time.get_ticks_usec() - start) / 120000.0))
	print("big fight: %d units, %d draw calls, %.1f ms per frame" % [sim.units.size(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), total])
	await shot("6_big_fight.png")
	quit()
