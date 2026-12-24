extends SceneTree
## Makes a unit in the built-in creator and recruits it, with taps on a phone-shaped window:
## godot --path . --windowed --resolution 1600x720 -s tests/workshop.gd -- folder

const Builds = preload("res://scripts/builds.gd")
const UNITS := "user://profiles/units/characters/"
var main
var bad := 0


func _initialize() -> void:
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


func _play() -> void:
	await frames(5)
	main.begin()
	await frames(3)
	var before: Array = Array(DirAccess.get_files_at(UNITS)) if DirAccess.dir_exists_absolute(UNITS) else []
	var had: Array = main.sim.builds.keys()
	var when: float = main.sim.time
	await tap(main.hud.tabs.recruit)
	await shot("w0_recruit.png")
	await tap(main.hud.create_button)
	expect(main.workshop != null and not main.visible, "Your units opens the builder")
	await shot("w1_units.png")
	var app = main.workshop.app
	when = main.sim.time
	expect(root.get_visible_rect().size.y == 720.0 and app.size == root.get_visible_rect().size, "it keeps the screen sideways and fills it (%s)" % app.size)
	expect(app.library.find_children("*", "Label", true, false).any(func(l): return l.text == "Missile Wizard"), "Missile Wizard is among the units")
	await tap(named(app, "New"))
	expect(app.builder != null, "New starts a unit")
	var ui = app.builder
	var picture := func(kind: String, i: int): return ui.page.get_child(0).get_child(i) if kind == "class" else ui.lower.get_child(i)
	var sorcerer: int = ui.rules.options("class").find_custom(func(e): return e.id == "sorcerer")
	await tap(picture.call("class", sorcerer))
	await tap(picture.call("specialty", 2))
	expect(ui.c["class"] == "sorcerer" and ui.c.specialty == "lucky_star", "class and specialty on one page")
	await shot("w2_class.png")
	await tap(ui.next)
	await tap(ui.page.get_child(1).get_child(1))
	await tap(ui.page.get_child(3).get_child(2))
	await tap(ui.page.get_child(5).get_child(1))
	expect(ui.c.race == "hill" and ui.c.background == "courier" and ui.c.focus == "tough", "race, background and focus on the next")
	await shot("w3_origin.png")
	await tap(ui.next)
	var wanted_gear := {"main": "storm_rod", "off": "skull", "armor": "ember_robe", "trinket": "blood_ring"}
	for i in 4:
		await tap(ui.pinned.get_child(i))
		for b in ui.page.get_child(0).get_children():
			if b.get_meta("item") == wanted_gear.values()[i]:
				ui.scroll.ensure_control_visible(b)
				await frames(3)
				await tap(b)
				break
		await shot("w4_gear%d.png" % i)
	expect(ui.c.gear == wanted_gear, "then gear for all four slots (%s)" % ui.c.gear)
	await tap(ui.next)
	# Choose the spell of every tier by hand: always the last one offered.
	var wanted: Array = []
	for i in 9:
		await tap(ui.page.get_child(i).get_child(-1))
		wanted.append(ui.rules.tiers()[i].pool[-1].id)
	wanted.sort()
	await shot("w5_spells.png")
	await tap(ui.next)
	ui.name_field.text = "Test Hero"
	ui.name_field.text_changed.emit("Test Hero")
	await tap(ui.page.get_child(1).get_child(2))
	expect(ui.c.look.fit == "fantasy_m", "looks last")
	await shot("w6_looks.png")
	var said: Dictionary = ui.rules.shown()
	var id: String = ui.id
	var kind := "sorcerer"
	await tap(ui.next)
	for i in 60:
		await process_frame
		if main.sim.builds.has(id):
			break
	expect(app.library != null and app.title.text == "Test Hero is saved", "Save returns to your units")
	expect(main.sim.builds.has(id), "and puts it on the Recruit page")
	expect(main.sim.time == when, "the battle waits meanwhile")
	await shot("w7_saved.png")
	await tap(named(app, "Back to the game"))
	expect(main.workshop == null and main.visible and main.hud_layer.visible, "Back to the game returns")
	expect(main.hud.tiles.has(id) and main.hud.tiles.size() == had.size() + 1 + main.Data.BUILD_MENU.size() + main.Data.RECRUITS.size(), "the new tile is there (%d)" % main.hud.tiles.size())
	await shot("w8_recruit.png")
	if main.sim.builds.has(id):
		var b: Dictionary = main.sim.builds[id]
		expect(b.kind == kind and b.max_level == 20 and b.plan.size() > 0 and b.unknown.is_empty() and b.portrait != null, "with its class, level, attacks and portrait (%s %s, %d attacks, unknown %s)" % [kind, b.kind, b.plan.size(), b.unknown])
		var real: Dictionary = Builds.stats(b, 20)
		expect(str(real.hp) == said.Health and "%d%%" % roundi(real.guard[0] * 100) == said.Physical and b.gear == wanted_gear and main.sim.recruit_def(id).cost == 550, "with the health, resistance, gear and price the builder promised (%s)" % said)
		expect(b.special == "lucky_star" and not b.perks.is_empty(), "and its specialty (%s)" % b.special)
		var got: Array = b.plan.map(func(step): return step.skill)
		got.sort()
		expect(got == wanted and got.size() == 9, "each spell is the one chosen by hand (%d)" % got.size())
		main.sim.gold = 9000
		main.sim.add_building("house", 0, main.sim.HOME + Vector2i(4, -1))
		main.sim.add_building(load("res://scripts/data.gd").school_of(kind), 0, main.sim.HOME + Vector2i(7, 3))
		expect(main.sim.queue_recruit(id), "and can be bought")
	await frames(20)
	expect(main.sim.time > when, "the battle goes on")
	# Deleting it there takes it off the Recruit page.
	main.open_workshop()
	await frames(4)
	app = main.workshop.app
	app.library.remove_record({"id": id})
	expect(not main.sim.builds.has(id) and not FileAccess.file_exists(Builds.FOLDER + "/" + id + ".zip"), "deleting it removes it from the game")
	# Leaving with unsaved edits keeps them.
	app.open_unit({})
	app.builder.c.name = "Half Done"
	app.close()
	await frames(4)
	var after: Array = Array(DirAccess.get_files_at(UNITS)).filter(func(f): return not f in before and not had.any(func(h): return f == h + ".json"))
	expect(after.size() == 1 and FileAccess.get_file_as_string(UNITS + after[0]).contains("Half Done"), "unfinished work is kept")
	for f in after:
		DirAccess.remove_absolute(UNITS + f)
	quit(bad)
