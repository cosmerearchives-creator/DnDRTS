extends SceneTree
## Makes a unit in the built-in creator and recruits it, with taps on a phone-shaped window:
## godot --path . --windowed --resolution 1600x720 -s tests/workshop.gd -- folder

const Builds = preload("res://scripts/builds.gd")
const UNITS := "user://profiles/units/characters/"
const Heroes = preload("res://creator/core/heroes.gd")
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
	expect(main.workshop != null and not main.visible, "Create unit opens the creator")
	await shot("w1_wide.png")
	root.size = Vector2i(450, 1000)  # as a phone does when it is turned
	await frames(6)
	var app = main.workshop.app
	when = main.sim.time
	expect(app.page == app.LIBRARY and app.size.x > 380.0 and app.box.get_global_rect().end.x <= 400.0, "it fills an upright screen (%s)" % app.size)
	expect(app.box.find_children("*", "Label", true, false).any(func(l): return l.text == "Missile Wizard"), "Missile Wizard is in the library")
	await shot("w2_library.png")
	await tap(named(app, "New"))
	expect(app.page == app.BUILDER, "New starts a unit")
	await shot("w3_new.png")
	var ui = app.creator
	ui.c.level = 20
	Heroes.roll(ui.rules, "all")
	ui.c["class"] = "sorcerer"
	for key in ["specialty", "gear", "points"]:
		Heroes.roll(ui.rules, key)
	ui.c.name = "Test Hero"
	ui.go("specialty")
	await frames(4)
	await shot("w8_specialty.png")
	expect(app.box.get_global_rect().end.x <= 400.0, "the specialty page fits")
	ui.go("attacks")
	await frames(4)
	# Choose the spell of every tier by hand: always the last one offered.
	var wanted: Array = []
	var picker = app.box.get_child(-1)
	for i in picker.steps.size():
		var spells: Array = picker.grid.get_children()
		await tap(spells[-1])
		wanted.append(picker.steps[picker.index].pool[-1].id)
		if i == 0:
			await shot("w4_attack.png")
		await tap(picker.get_child(1).get_child(2))
	wanted.sort()
	ui.go("sheet")
	await frames(4)
	var problems: Array = ui.rules.calculate(ui.c).issues
	expect(problems.is_empty(), "the unit is complete %s" % [problems])
	await shot("w5_review.png")
	await tap(ui.banner.forward)
	for i in 60:
		await process_frame
		if main.sim.builds.has(ui.draft_id):
			break
	var id: String = ui.draft_id
	var kind: String = ui.c["class"]
	expect(main.sim.builds.has(id), "Save unit puts it on the Recruit page")
	expect(main.sim.time == when, "the battle waits meanwhile")
	await tap(ui.banner.menu)
	await shot("w6_menu.png")
	await tap(named(app, "Back to the Game"))
	root.size = Vector2i(1600, 720)
	await frames(6)
	expect(main.workshop == null and main.visible and main.hud_layer.visible, "Back to the Game returns")
	expect(root.get_visible_rect().size.y == 720.0, "and the game has its own size back (%s)" % root.get_visible_rect().size)
	expect(main.hud.tiles.has(id) and main.hud.tiles.size() == had.size() + 1 + 8, "the new tile is there (%d)" % main.hud.tiles.size())
	await shot("w7_recruit.png")
	if main.sim.builds.has(id):
		var b: Dictionary = main.sim.builds[id]
		expect(b.kind == kind and b.max_level == 20 and b.plan.size() > 0 and b.unknown.is_empty() and b.portrait != null, "with its class, level, attacks and portrait (%s %s, %d attacks, unknown %s)" % [kind, b.kind, b.plan.size(), b.unknown])
		expect(b.special == ui.c.specialty and not b.perks.is_empty(), "and its specialty (%s)" % b.special)
		var got: Array = b.plan.map(func(step): return step.skill)
		got.sort()
		expect(got == wanted and got.size() == 9, "each spell is the one chosen by hand (%d)" % got.size())
		main.sim.gold = 9000
		main.sim.add_building("house", 0, main.sim.HOME + Vector2i(4, -1))
		main.sim.add_building(load("res://scripts/data.gd").school_of(kind), 0, main.sim.HOME + Vector2i(7, 3))
		expect(main.sim.queue_recruit(id), "and can be bought")
	await frames(20)
	expect(main.sim.time > when, "the battle goes on")
	# Deleting it in the library takes it off the Recruit page.
	main.open_workshop()
	await frames(4)
	app = main.workshop.app
	var page = app.box.get_children().filter(func(c): return c.has_method("remove_record"))[0]
	page.remove_record({"id": id})
	expect(not main.sim.builds.has(id) and not FileAccess.file_exists(Builds.FOLDER + "/" + id + ".zip"), "deleting it removes it from the game")
	# Leaving with unsaved edits keeps them as a draft.
	app.open_draft({})
	app.creator.c.name = "Half Done"
	app.close()
	await frames(4)
	var after: Array = Array(DirAccess.get_files_at(UNITS)).filter(func(f): return not f in before and not had.any(func(h): return f == h + ".json"))
	expect(after.size() == 1 and FileAccess.get_file_as_string(UNITS + after[0]).contains("Half Done"), "unfinished work is kept as a draft")
	for f in after:
		DirAccess.remove_absolute(UNITS + f)
	quit(bad)
