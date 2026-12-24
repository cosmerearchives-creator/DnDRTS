extends SceneTree
## Plays a match as the Crown with simulated fingers on a phone-shaped screen, and saves screenshots.
## godot --path . --windowed --resolution 1600x720 -s tests/crown.gd -- <output folder>

const Data = preload("res://scripts/data.gd")
const Realms = preload("res://scripts/realms.gd")
const HOME := Vector2(14, 108)
var main
var out := ""


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	create_timer(45.0).timeout.connect(func(): print("FAIL timed out"); quit(1))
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


## Buys a building through its tile and puts it on the nearest spot with room around it.
func build(kind: String) -> void:
	var hud = main.hud
	var sim = main.sim
	for t in Realms.TABS:
		if kind in sim.realm.menu[t]:
			await tap(mid(hud.tabs[t]))
			hud.pages[t].ensure_control_visible(hud.tiles[kind].button)
	await frames(2)
	await tap(tile(kind))
	skip(Data.BUILDINGS[kind].time + 1)
	for r in range(3, 14):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var c: Vector2i = sim.HOME + Vector2i(x, y)
				var room := Rect2i(c, Vector2i.ONE * Data.BUILDINGS[kind].size).grow(1)
				if maxi(absi(x), absi(y)) == r and sim.build.get("ready", false) and sim.can_place(kind, c) and not sim.buildings.any(func(b): return Rect2i(b.cell, Vector2i.ONE * b.size).intersects(room)):
					expect(sim.place_build(c), "%s is bought with a tap and placed" % kind)
					return
	expect(false, kind + " was not placed (%s)" % [sim.messages.map(func(m): return m.text)])


func _play() -> void:
	await frames(5)
	await shot("c0_choose.png")
	expect(main.muster.all.chosen == "crown", "the Crown is chosen at first")
	await tap(mid(main.muster.start_button))
	await frames(4)
	var sim = main.sim
	var hud = main.hud
	sim.gold = 60000
	sim.next_raid = INF
	expect(sim.realm.name == "The Crown" and main.army().is_empty(), "the match is played as the Crown")
	expect(hud.map_state().begins_with("No map"), "without a map to begin with")
	fits("operational")
	await shot("c1_start.png")
	await tap(tile("menagerie"))
	expect(sim.build.is_empty() and "Barracks" in sim.messages[-1].text, "a locked tile says what it needs")
	await build("house")
	await build("barracks")
	await build("house")
	await build("vault")
	await build("menagerie")
	await build("roost")
	expect(hud.map_state() == "", "the roost draws the map")
	await build("house")
	await build("chapel")
	await build("forge")
	await build("citadel")
	await build("manor")
	await build("tower")
	await build("suntower")
	await tap(mid(hud.tabs.operational))
	await shot("c2_operational.png")
	for t in Realms.TABS:
		await tap(mid(hud.tabs[t]))
		expect(hud.page == t and hud.pages[t].visible, "tab " + t)
		fits(t)
		await shot("c3_%s.png" % t)
	# Walls: one tap for each end.
	await tap(mid(hud.tabs.tactical))
	await tap(tile("wall"))
	skip(3)
	await tap(tile("wall"))
	expect(main.placing, "walls are placed like buildings")
	var row := Vector2i(-1, -1)
	for y in range(3, 12):
		for x in range(-6, 12):
			if row.x < 0 and range(6).all(func(i): return sim.can_place("wall", sim.HOME + Vector2i(x + i, y))):
				row = sim.HOME + Vector2i(x, y)
	main.look_at_cell(Vector2(row) + Vector2(3, 0))
	await frames(2)
	for i in [0, 5]:
		var from: Vector2 = main.mouse
		var goal := at(Vector2(row) + Vector2(i + 0.5, 0.5))
		await swipe(Vector2(300, 400), Vector2(300, 400) + goal - from)
		await tap(mid(hud.act.place))
	expect(sim.buildings.filter(func(b): return b.kind == "wall").size() == 6 and main.placing, "two ends make a wall, and placing goes on (%d)" % sim.buildings.filter(func(b): return b.kind == "wall").size())
	var g: int = sim.gold
	await tap(mid(hud.act.cancel))
	expect(not main.placing and sim.build.is_empty() and sim.gold == g + 50, "Cancel stops it and gives the last piece back")
	# People and beasts.
	await tap(mid(hud.tabs.intelligent))
	for id in ["man_at_arms", "priest", "templar", "marshal"]:
		hud.pages.intelligent.ensure_control_visible(hud.tiles[id].button)
		await frames(2)
		await tap(tile(id))
	expect(sim.recruits.size() == 4, "people are ordered with taps")
	await tap(mid(hud.tabs.monstrous))
	for id in ["hound", "bear", "griffin", "mammoth", "aurochs"]:
		hud.pages.monstrous.ensure_control_visible(hud.tiles[id].button)
		await frames(2)
		await tap(tile(id))
	await shot("c4_orders.png")
	skip(70)
	for id in ["hound", "bear", "griffin", "mammoth"]:
		expect(sim.units.any(func(u): return u.team == 0 and u.kind == id), id + " is tamed")
	expect(sim.units.filter(func(u): return u.team == 0 and u.kind == "aurochs").size() == 2, "and a second aurochs fetches gold")
	await tap(mid(hud.act.army))
	expect(main.army().any(func(u): return u.kind == "mammoth") and not main.army().any(func(u): return u.kind == "aurochs"), "All army takes beasts along, but not the aurochs")
	var hero = sim.units.filter(func(u): return u.build.get("id", "") == "marshal")
	expect(hero.size() == 1, "the High Marshal has come")
	for pair in [["school", "barracks"], ["forge", "forge"], ["citadel", "citadel"], ["vault", "vault"]]:
		main.selected = [sim.buildings.filter(func(b): return b.team == 0 and b.kind == pair[1])[0]]
		await frames(3)
		fits(pair[0] + " info")
		await shot("c5_%s.png" % pair[0])
	main.selected = [sim.buildings.filter(func(b): return b.kind == "forge")[0]]
	await frames(3)
	await tap(mid(hud.craft_buttons.blades))
	expect(main.selected[0].making == "blades", "the forge starts with a tap")
	for id in ["mammoth", "aurochs"]:
		main.selected = [sim.units.filter(func(u): return u.kind == id)[0]]
		await frames(3)
		fits(id + " info")
		await shot("c6_%s.png" % id)
	# A parade, close up.
	main.selected = []
	var x := 0
	var spot: Vector2 = HOME + Vector2(8, 10)
	for t in sim.units.filter(func(u): return u.team == 0 and u.inside == null):
		t.pos = Vector2(sim.nearest_free(Vector2i(spot + Vector2(x % 6 * 1.7, floori(x / 6.0) * 1.8)))) + Vector2(0.5, 0.5)
		t.facing = Vector2(1, 1).normalized()
		sim._clear_orders(t)
		if t.kind == "aurochs":
			t.cargo = 100
		x += 1
	main.paused = true
	hud.show_page("monstrous")
	main.camera.zoom = Vector2(1.6, 1.6)
	main.look_at_cell(spot + Vector2(4, 2.5))
	await frames(3)
	hud.visible = false
	await shot("c7_parade.png")
	hud.visible = true
	main.camera.zoom = Vector2(0.8, 0.8)
	main.look_at_cell(HOME + Vector2(3, 0))
	await shot("c8_base.png")
	quit()
