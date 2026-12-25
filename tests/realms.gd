extends SceneTree
## Plays a match with one of the realms, with simulated fingers on a phone-shaped screen, and saves screenshots.
## godot --path . --windowed --resolution 1600x720 -s tests/realms.gd -- <output folder> <realm>

const Data = preload("res://scripts/data.gd")
const Realms = preload("res://scripts/realms.gd")
const HOME := Vector2(14, 108)
var main
var out := ""
var id := ""
# What each one calls the same step of the tree.
const NAMES := {
	"crown": {"build": ["house", "barracks", "house", "vault", "menagerie", "roost", "house", "chapel", "forge", "citadel", "manor", "tower", "beacon", "suntower", "altar"], "powers": ["rally", "mercy"], "locked": ["menagerie", "Barracks"], "roost": "roost",
		"wall": "wall", "people": ["man_at_arms", "priest", "templar", "marshal", "leira"], "beasts": ["hound", "bear", "griffin", "mammoth"], "ox": "aurochs", "look": ["barracks", "forge", "citadel", "vault"]},
	"ember": {"build": ["quarters", "pact", "quarters", "brandyard", "furnace", "pit", "spire", "quarters", "brandforge", "sanctum", "palace", "spitter", "brazier", "gloom", "pyre", "idol"], "powers": ["wings", "avatar"], "locked": ["pit", "Brand Yard"], "roost": "spire",
		"wall": "bonewall", "people": ["brandguard", "demonlock", "soulblade", "prophet", "raven"], "beasts": ["hellhound", "imp", "wyvern", "colossus"], "ox": "fiend", "more": ["witch"], "look": ["brandyard", "brandforge", "sanctum", "furnace"]},
	"horde": {"build": ["warren", "kennel", "warren", "warcamp", "loot", "batroost", "warren", "bombshop", "throne", "greatwarren", "lantern", "bombtower", "bombtower", "tunnel"], "powers": ["frenzy", "swarm"], "locked": ["batroost", "Kennels"], "roost": "batroost",
		"wall": "palisade", "people": ["skirmisher", "berserker", "bombardier", "terazora"], "beasts": ["gobhound", "gobbat"], "ox": "witch", "look": ["warcamp", "bombshop", "throne", "loot"]},
	"rune": {"build": ["boilerhouse", "skydock", "boilerhouse", "drillhall", "foundry", "works", "boilerhouse", "scriptorium", "lensworks", "grandworks", "gearhouse", "boltcaster", "searchlight", "thunder", "skymast"], "powers": ["repulse", "armada"], "locked": ["works", "Drill Hall"], "roost": "skydock",
		"wall": "ironwall", "people": ["rifleman", "tinker", "scribe", "artificer", "longeye"], "beasts": ["skyeye", "falcon", "rhino", "mechanist", "cannon", "spider", "marauder"], "ox": "scarab", "look": ["drillhall", "lensworks", "grandworks", "foundry"]},
}


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	id = OS.get_cmdline_user_args()[1]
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


func names_fit(when: String) -> void:
	var cut: Array = main.hud.tiles.keys().filter(func(k): return main.hud._wide(main.hud.tiles[k].caption, main.hud.tiles[k].caption.get_theme_font_size("font_size")) > main.hud.tiles[k].caption.size.x)
	expect(cut.is_empty(), "every tile shows its whole text %s %s" % [when, cut])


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
	var n: Dictionary = NAMES[id]
	await frames(5)
	expect(main.muster.all.chosen == "crown", "the Crown is chosen at first")
	await tap(mid(main.muster.cards[id]))
	await shot("c0_choose.png")
	await tap(mid(main.muster.start_button))
	await frames(4)
	var sim = main.sim
	var hud = main.hud
	sim.gold = 60000
	expect(sim.realm == Realms.ALL[id] and main.army().is_empty(), "the match is played as " + id)
	expect(sim.rival.realm != Realms.ALL[id] and sim.rival.realm in Realms.ALL.values(), "against one of the others")
	expect(hud.map_state().begins_with("No map"), "without a map to begin with")
	fits("operational")
	await shot("c1_start.png")
	await tap(tile(n.locked[0]))
	expect(sim.build.is_empty() and n.locked[1] in sim.messages[-1].text, "a locked tile says what it needs")
	names_fit("at the start")
	for kind in n.build:
		await build(kind)
		if kind == n.roost:
			expect(hud.map_state() == "", "the roost draws the map")
	await tap(mid(hud.tabs.operational))
	await shot("c2_operational.png")
	for t in Realms.TABS:
		await tap(mid(hud.tabs[t]))
		expect(hud.page == t and hud.pages[t].visible, "tab " + t)
		fits(t)
		await shot("c3_%s.png" % t)
	names_fit("once everything stands")
	# Walls: one tap for each end.
	await tap(mid(hud.tabs.tactical))
	await tap(tile(n.wall))
	skip(3)
	await tap(tile(n.wall))
	expect(main.placing, "walls are placed like buildings")
	var row := Vector2i(-1, -1)
	for y in range(3, 12):
		for x in range(-6, 12):
			if row.x < 0 and range(6).all(func(i): return sim.can_place(n.wall, sim.HOME + Vector2i(x + i, y))):
				row = sim.HOME + Vector2i(x, y)
	main.look_at_cell(Vector2(row) + Vector2(3, 0))
	await frames(2)
	for i in [0, 5]:
		var from: Vector2 = main.mouse
		var goal := at(Vector2(row) + Vector2(i + 0.5, 0.5))
		await swipe(Vector2(300, 400), Vector2(300, 400) + goal - from)
		await tap(mid(hud.act.place))
	expect(sim.buildings.filter(func(b): return b.kind == n.wall).size() == 6 and main.placing, "two ends make a wall, and placing goes on (%d)" % sim.buildings.filter(func(b): return b.kind == n.wall).size())
	var g: int = sim.gold
	await tap(mid(hud.act.cancel))
	expect(not main.placing and sim.build.is_empty() and sim.gold >= g + Data.BUILDINGS[n.wall].cost, "Cancel stops it and gives the last piece back")
	# People and beasts.
	await tap(mid(hud.tabs.intelligent))
	for who in n.people:
		hud.pages.intelligent.ensure_control_visible(hud.tiles[who].button)
		await frames(2)
		await tap(tile(who))
	expect(sim.recruits.size() == n.people.size(), "people are ordered with taps")
	await tap(mid(hud.tabs.monstrous))
	for who in n.beasts + [n.ox] + n.get("more", []):
		hud.pages.monstrous.ensure_control_visible(hud.tiles[who].button)
		await frames(2)
		await tap(tile(who))
	await shot("c4_orders.png")
	skip(100 if id == "rune" else 70)
	for who in n.beasts:
		expect(sim.units.any(func(u): return u.team == 0 and u.kind == who), who + " is tamed")
	expect(sim.units.filter(func(u): return u.team == 0 and u.kind == n.ox).size() == 2, "and a second one fetches gold (%d)" % sim.units.filter(func(u): return u.team == 0 and u.kind == n.ox).size())
	await tap(mid(hud.act.army))
	expect(main.army().any(func(u): return u.kind == n.beasts[-1]) and not main.army().any(func(u): return u.kind == n.ox), "All army takes beasts along, but not those who fetch gold")
	var hero = sim.units.filter(func(u): return u.build.get("id", "") == n.people[3])
	expect(hero.size() == 1, "the hero has come")
	for pair in [["school", n.look[0]], ["forge", n.look[1]], ["citadel", n.look[2]], ["vault", n.look[3]]]:
		main.selected = [sim.buildings.filter(func(b): return b.team == 0 and b.kind == pair[1])[0]]
		await frames(3)
		fits(pair[0] + " info")
		await shot("c5_%s.png" % pair[0])
	if true:
		var raven = sim.units.filter(func(u): return u.look == n.people[-1])
		expect(raven.size() == 1, n.people[-1] + " has come too")
		main.selected = raven
		main.look_at_cell(raven[0].pos)
		await frames(3)
		fits("second hero info")
		await shot("c6_%s.png" % n.people[-1])
	main.selected = [sim.buildings.filter(func(b): return b.team == 0 and b.kind == n.look[1])[0]]
	await frames(3)
	await tap(mid(hud.craft_buttons.blades))
	expect(main.selected[0].making == "blades", "the forge starts with a tap")
	for who in [n.beasts[-1], n.ox]:
		main.selected = [sim.units.filter(func(u): return u.kind == who)[0]]
		await frames(3)
		fits(who + " info")
		await shot("c6_%s.png" % who)
	# A parade, close up.
	main.selected = []
	var x := 0
	var spot: Vector2 = HOME + Vector2(8, 10)
	for t in sim.units.filter(func(u): return u.team == 0 and u.inside == null):
		t.pos = Vector2(sim.nearest_free(Vector2i(spot + Vector2(x % 6 * 1.7, floori(x / 6.0) * 1.8)))) + Vector2(0.5, 0.5)
		t.facing = Vector2(1, 1).normalized()
		sim._clear_orders(t)
		if t.gathers():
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
	# The ability and the superpower, on that same army.
	var easy: String = n.powers[0]
	var great: String = n.powers[1]
	main.paused = false
	main.camera.zoom = Vector2(1.6, 1.6)
	main.look_at_cell(spot + Vector2(3, 2))
	await frames(3)
	expect(hud.quick[easy].visible and hud.quick[great].visible, "both have a button on the left")
	expect(sim.power_ready(easy) and not sim.power_ready(great), "one is ready, the other gathers strength")
	await tap(mid(hud.quick[great]))
	expect(main.aiming == "", "a tap on one that is not ready does nothing")
	await tap(mid(hud.quick[easy]))
	expect(main.aiming == easy and hud.act.cancel.visible, "a tap picks it")
	await tap(mid(hud.act.cancel))
	expect(main.aiming == "" and sim.power_ready(easy), "Cancel puts it back")
	await tap(mid(hud.tabs.tactical))
	hud.pages.tactical.ensure_control_visible(hud.tiles[easy].button)
	await frames(3)
	await shot("c9_tab.png")
	await tap(tile(easy))
	expect(main.aiming == easy, "its tile in the tab picks it too")
	if easy == "repulse":   # it needs somebody to push
		for i in 5:
			sim.add_unit("orc", 0, 1, spot + Vector2(2 + i % 3, 1.5 + floori(i / 3.0))).hp = 5000
		skip(0.3)
	await tap(at(spot + Vector2(3, 2)))
	expect(main.aiming == "" and not sim.power_ready(easy), "a tap on the map uses it")
	await frames(10)
	await shot("c9_%s.png" % easy)
	sim.charge[0][great] = 1.0
	await tap(mid(hud.quick[great]))
	await tap(at(spot + Vector2(3, 2)))
	expect(not sim.power_ready(great), "so does the superpower")
	await frames(12)
	await shot("c9_%s.png" % great)
	await frames(60)
	await shot("c9_after.png")
	quit()
