extends SceneTree
## Mouse and keyboard orders, with real events: godot --path . --windowed --resolution 1600x720 -s tests/controls.gd

const Realms = preload("res://scripts/realms.gd")
var main
var bad := 0
const KEYS := {"shift": KEY_SHIFT, "ctrl": KEY_CTRL, "alt": KEY_ALT}


func _initialize() -> void:
	create_timer(40.0).timeout.connect(func(): print("FAIL timed out"); quit(1))
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 720)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_play()


func expect(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	bad += 0 if ok else 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func hold(key: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.physical_keycode = key
	e.pressed = down
	Input.parse_input_event(e)
	await frames(2)


func at(cell: Vector2) -> Vector2:
	return root.get_canvas_transform() * main.View.to_screen(cell)


func point(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = root.get_final_transform() * p
	Input.parse_input_event(e)
	await frames(2)


func click(p: Vector2, held := "") -> void:
	await point(p)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = root.get_final_transform() * p
		e.shift_pressed = held == "shift"
		e.ctrl_pressed = held == "ctrl"
		e.alt_pressed = held == "alt"
		Input.parse_input_event(e)
		await frames(2)


func finger(p: Vector2, seconds: float) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.pressed = down
		e.position = root.get_final_transform() * p
		Input.parse_input_event(e)
		if down:
			await create_timer(seconds).timeout
		await frames(2)


func group(key: int) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.pressed = true
	e.ctrl_pressed = true
	Input.parse_input_event(e)
	await frames(2)


func _play() -> void:
	await frames(5)
	main.begin({"realm": "crown", "name": "The Crown"})
	main.sim.next_raid = INF
	await frames(3)
	main.paused = true  # orders still arrive, and nobody walks off
	var sim = main.sim
	var mid := Vector2(sim.HOME) + Vector2(8, 6)
	main.look_at_cell(mid)
	var mine: Array = range(3).map(func(i): return sim.add_unit("fighter", 5, 0, mid + Vector2(-4, i * 2 - 2)))
	var friend = sim.add_unit("commoner", 0, 0, mid + Vector2(2, -5))
	var foe = sim.add_unit("ogre", 0, 1, mid + Vector2(6, -4))
	foe.hidden = false
	await frames(3)
	var over := func(o) -> Vector2: return at(o.pos) - Vector2(0, 14) * main.camera.zoom
	var bare := at(mid + Vector2(0, -3))
	var where := {"ground": bare, "foe": over.call(foe), "friend": over.call(friend)}
	expect(main.view.pick(main.get_viewport().get_canvas_transform().affine_inverse() * where.foe) == foe, "the foe can be pointed at")

	await point(where.ground)
	expect(main.pointer == "", "nobody selected, the ordinary cursor")
	# held: [cursor, order, whether it has a target] for each place
	var want := {
		"": {"ground": ["move", "move"], "foe": ["attack", "attack"], "friend": ["", ""]},
		"shift": {"ground": ["move", "move"], "foe": ["move", "move"], "friend": ["move", "move"]},
		"ctrl": {"ground": ["attack", "force"], "foe": ["attack", "attack"], "friend": ["attack", "force"]},
		"alt": {"ground": ["amove", "amove"], "foe": ["amove", "amove"], "friend": ["amove", "amove"]},
	}
	for held in want:
		for place in want[held]:
			main.selected = mine.duplicate()
			sim.order_stop(mine)
			if held != "":
				await hold(KEYS[held], true)
			await point(where[place])
			var row: Array = want[held][place]
			var name := "%s on %s" % [held if held != "" else "no key", place]
			expect(main.pointer == row[0], "%s: cursor '%s'" % [name, main.pointer])
			await click(where[place], held)
			if held != "":
				await hold(KEYS[held], false)
			if row[1] == "":
				expect(main.selected == [friend], "%s: selects them" % name)
				continue
			expect(mine.all(func(u): return u.order == row[1]), "%s: order '%s'" % [name, mine[0].order])
			expect(main.selected.size() == 3, "%s: they stay selected" % name)
			if row[1] == "force":
				expect((mine[0].target == friend) == (place == "friend") and mine[0].target != null, "%s: at the right thing" % name)
			elif row[1] == "attack":
				expect(mine[0].target == foe, "%s: the foe" % name)
			else:
				expect(mine[0].target == null, "%s: no target" % name)
	# A first, then a click.
	main.selected = mine.duplicate()
	await hold(KEY_A, true)
	await hold(KEY_A, false)
	await point(where.ground)
	expect(main.pointer == "amove", "A turns the cursor yellow")
	await click(where.ground)
	expect(mine[0].order == "amove" and not main.attack_mode and main.pointer == "move", "for one click")
	await point(Vector2(root.get_visible_rect().size.x - 40, 300))
	expect(main.pointer == "", "the ordinary cursor over the sidebar")
	# Shift still adds to the selection when there is nobody to give orders to.
	main.selected = []
	await click(where.friend, "shift")
	expect(main.selected == [friend], "shift selects when nobody is")

	main.selected = mine.duplicate()
	await group(KEY_1)
	main.selected = [mine[0], friend]
	await group(KEY_2)
	expect(main.groups[KEY_1] == [mine[1], mine[2]] and main.groups[KEY_2] == [mine[0], friend], "a new group takes them out of the old one")
	await group(KEY_2)
	expect(main.groups[KEY_2].size() == 2, "and setting it again keeps them")
	# A finger still works as before.
	main.touch = true
	main.selected = mine.duplicate()
	await frames(2)
	expect(main.pointer == "", "no cursor for fingers")
	# The row of groups for fingers.
	main.groups = {}
	sim.order_stop(mine + [friend])
	foe.alive = false
	main.paused = false
	await frames(3)
	expect(main.hud.teams.visible, "the group row is there for fingers")
	var first: Vector2 = main.hud.team_buttons[KEY_1].get_global_rect().get_center()
	var second: Vector2 = main.hud.team_buttons[KEY_2].get_global_rect().get_center()
	await finger(first, 0.8)
	expect(main.groups.get(KEY_1, []).size() == 3, "holding 1 makes the selected troops group 1")
	main.selected = [mine[2], friend]
	await finger(second, 0.8)
	expect(main.groups[KEY_1].size() == 2 and main.groups.get(KEY_2, []).size() == 2, "holding 2 takes one of them over")
	await finger(first, 0.05)
	expect(main.selected.size() == 2 and mine[0] in main.selected and mine[1] in main.selected, "a tap selects the group")
	expect(main.hud.team_buttons[KEY_1].text == "1: 2" and main.hud.team_buttons[KEY_3].text == "3", "each button says how many there are")
	expect(main.hud.teams.get_global_rect().end.y <= main.hud.actions.get_global_rect().position.y, "the row stands above the other buttons")
	main.selected = []
	await frames(3)
	await finger(main.hud.team_buttons[KEY_5].get_global_rect().get_center(), 0.8)
	expect(not main.groups.has(KEY_5), "nobody selected, no group")
	if OS.get_cmdline_user_args().size() > 1:
		main.selected = mine.duplicate()
		await frames(4)
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[1])
	if not OS.get_cmdline_user_args().is_empty():
		var sheet := Image.create(120, 40, false, Image.FORMAT_RGBA8)
		sheet.fill(Color("4a5a3a"))
		for i in 3:
			var img: Image = main.Pointers.picture(["attack", "move", "amove"][i]).get_image()
			img.convert(Image.FORMAT_RGBA8)
			sheet.blend_rect(img, Rect2i(0, 0, 40, 40), Vector2i(i * 40, 0))
		sheet.resize(720, 240, Image.INTERPOLATE_NEAREST)
		sheet.save_png(OS.get_cmdline_user_args()[0])
	print("%d failed" % bad)
	quit(1 if bad > 0 else 0)
