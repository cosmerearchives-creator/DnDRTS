extends SceneTree
## Puts a faction together with taps, plays with it and deletes it again:
## godot --path . --windowed --resolution 1600x720 -s tests/factions.gd -- folder

const Factions = preload("res://scripts/factions.gd")
const Data = preload("res://scripts/data.gd")
const View = preload("res://scripts/view.gd")
const FILE := "user://test_factions.json"   # never the real ones
var main
var bad := 0


func _initialize() -> void:
	create_timer(50.0).timeout.connect(func(): print("FAIL timed out"); quit(1))
	Factions.path = FILE
	DirAccess.remove_absolute(FILE)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_play.call_deferred()


func expect(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	bad += 0 if ok else 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func tap(c: Control) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = root.get_final_transform() * c.get_global_rect().get_center()
		e.pressed = down
		Input.parse_input_event(e)
		await frames(2)
	await frames(4)


func named(at: Node, text: String) -> Button:
	for b in at.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	print("   no button called ", text)
	return Button.new()


func shot(file: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(file))


func inside(what: String) -> void:
	var screen := root.get_visible_rect()
	var out: Array = main.muster.page.find_children("*", "Button", true, false).filter(func(b):
		return not main.muster.list.is_ancestor_of(b) and not screen.encloses(b.get_global_rect()))
	expect(out.is_empty() and main.muster.page.size.x <= screen.size.x, "%s fits the screen" % what)


func _play() -> void:
	await frames(5)
	var m = main.muster
	var time: float = main.sim.time
	expect(m != null and not main.hud.visible, "the game opens on the faction screen")
	# Ten units to choose from, made from the bundled one and kept in memory only.
	var hero: Dictionary = main.library.values()[0]
	main.library = {}
	var kinds := ["wizard", "fighter", "ranger", "cleric", "rogue", "druid", "bard", "warlock", "monk", "paladin"]
	for i in kinds.size():
		var u: Dictionary = hero.duplicate(true)
		u.id = "unit_%d" % i
		u.kind = kinds[i]
		u.name = "Test %s" % Data.CLASSES[kinds[i]].name
		main.library[u.id] = u
	m.refresh()
	await frames(3)
	expect(m.cards.size() == 5 and m.all.chosen == "crown" and not m.start_button.disabled, "the four realms and free play are always there, the Crown first")
	expect(m.all.level == "normal" and m.levels.size() == 3, "the warchief plays on normal at first")
	await tap(m.levels.hard)
	expect(m.all.level == "hard" and m.level_about.text != "", "tapping Hard chooses it")
	expect(m.all.rivals == 1, "against one rival at first")
	await tap(m.rivals[2])
	expect(m.all.rivals == 2, "tapping Two makes it two")
	await shot("f0_levels.png")
	await shot("f1_empty.png")
	await tap(named(m, "New faction"))
	expect(m.start_button.disabled, "an empty faction cannot be saved")
	inside("the builder")
	await tap(m.colour_buttons[1])
	for id in ["unit_0", "unit_1", "unit_2"]:
		await tap(m.unit_tiles[id])
	await tap(m.unit_tiles.unit_2)
	expect(m.editing.units == ["unit_0", "unit_1"], "tapping adds a unit and tapping again takes it out")
	m.name_field.text = "Green Company"
	m.name_field.text_changed.emit("Green Company")
	for i in range(2, 10):
		m.toggle("unit_%d" % i)
	expect(m.editing.units.size() == 8 and not "unit_9" in m.editing.units, "eight units at most")
	await shot("f2_edit.png")
	for i in range(3, 8):
		m.toggle("unit_%d" % i)
	m.toggle("unit_2")
	await tap(named(m, "Save faction"))
	var saved: Dictionary = Factions.load_all()
	expect(saved.factions.size() == 1 and saved.factions[0].name == "Green Company" and saved.factions[0].units == ["unit_0", "unit_1"] and saved.factions[0].colour == 1, "it is saved")
	expect(saved.chosen == saved.factions[0].id and m.cards.size() == 6, "and chosen")
	await frames(3)
	expect(m.list.get_global_rect().encloses(m.cards[saved.chosen].get_global_rect()), "and in view, below the others")
	inside("the first page")
	await shot("f3_choose.png")
	m.edit(m.all.factions[0])
	await frames(3)
	m.toggle("unit_5")
	await tap(named(m, "Cancel"))
	expect(m.all.factions[0].units.size() == 2, "Cancel leaves the faction alone")
	expect(main.sim.time == time, "the battle has not begun")
	await tap(m.start_button)
	await frames(10)
	expect(main.muster == null and main.hud.visible and main.sim.time > time, "Start begins the match")
	expect(main.sim.rival.level.name == "Hard" and Factions.load_all().level == "hard", "on the level chosen, which is kept for the next one")
	expect(main.sim.builds.keys() == ["unit_0", "unit_1"], "with only the faction's units")
	expect(main.sim.sides == 4 and main.sim.others.all(func(o): return o.level.name == "Hard") and Factions.load_all().rivals == 2, "against two rivals on the same level")
	expect(View.TEAM[2] != View.TEAM[3] and not View.TEAM[0] in View.TEAM.slice(1), "each with a colour of its own")
	await shot("f4_rivals.png")
	expect(View.TEAM[0] == Factions.COLOURS[1] and View.TEAM[1] != Factions.COLOURS[1], "under its own colour")
	var sim = main.sim
	sim.gold = 9000
	sim.add_building("shrine", 0, sim.HOME + Vector2i(7, 3))
	sim.add_building("barracks", 0, sim.HOME + Vector2i(7, -1))
	var yard = sim.add_building("range", 0, sim.HOME + Vector2i(10, 2))
	await tap(main.hud.tabs.intelligent)
	expect(not main.hud.own_grid.visible and main.hud.tiles.has("unit_0") and main.hud.tiles.has("commoner") and main.hud.tiles.has("wagon"), "Recruit offers them, commoners and wagons")
	expect(sim.queue_recruit("unit_0") and sim.queue_recruit("unit_1"), "they can be bought")
	await shot("f4_match.png")
	var barracks = sim.buildings.filter(func(b): return b.kind == "barracks")[0]
	main.selected = [barracks]
	await frames(3)
	var shown: Array = main.hud.class_buttons.keys().filter(func(k): return main.hud.class_buttons[k].visible)
	expect(shown == ["unit_1"], "a school teaches only the faction's units (%s)" % [shown])
	main.selected = [yard]
	await frames(3)
	expect("Nobody in your faction" in main.hud.info.text, "and says so when it has none")
	main.selected = []
	main.hud._cancel_tile("unit_1")
	main.hud._cancel_tile("unit_1")
	main.hud._cancel_tile("unit_1")
	expect(sim.builds.has("unit_1"), "holding a tile does not delete a faction's unit")
	var extra: Dictionary = hero.duplicate(true)
	Factions.store({"factions": [{"id": "x", "name": "X", "colour": 0, "units": [extra.id, "unit_1"]}], "chosen": "x"})
	Factions.forget(extra.id)
	expect(Factions.load_all().factions[0].units == ["unit_1"], "a deleted unit leaves its factions")
	for text in ["not json", "[]", '{"factions": 4}', '{"factions": [3, {"id": "a"}, {"id": "b", "units": [1, "u"], "colour": "red"}]}']:
		var f := FileAccess.open(FILE, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		expect(Factions.load_all().factions.size() <= 1, "a damaged file does no harm")
	Factions.store(saved)
	await tap(main.hud.pause_button)
	expect(main.paused and main.hud.again.visible, "pausing offers to quit")
	await shot("f5_paused.png")
	await tap(main.hud.again)
	expect(is_instance_valid(main) and main.muster == null and main.hud.again.text == "Tap again to quit", "and asks once more")
	await tap(main.hud.pause_button)
	expect(not main.paused and not main.hud.quitting, "going on forgets it")
	# Reloading the scene needs it to be the current one, as in the real game.
	current_scene = main
	await tap(main.hud.pause_button)
	await tap(main.hud.again)
	await tap(main.hud.again)
	await frames(5)
	main = current_scene
	expect(main.muster != null and main.muster.all.chosen == saved.chosen, "quitting returns to the faction screen, with the last one chosen")
	expect(main.muster.start_button.disabled, "a faction whose units are all gone cannot start")
	main.muster.edit(main.muster.all.factions[0])
	await frames(3)
	await tap(main.muster.delete_button)
	expect(Factions.load_all().factions.size() == 1, "Delete asks first")
	await tap(main.muster.delete_button)
	expect(Factions.load_all().factions.is_empty() and main.muster.cards.size() == 5, "and then removes it")
	main.open_workshop()
	await frames(4)
	expect(main.workshop != null, "the unit builder opens from here")
	main.workshop.app.close()
	await frames(4)
	expect(main.muster.is_visible_in_tree(), "and comes back here")
	DirAccess.remove_absolute(FILE)
	quit(bad)
