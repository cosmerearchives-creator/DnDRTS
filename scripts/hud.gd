extends Control
## Touch-first interface: a Red Alert style sidebar on the right with tabs,
## and thumb buttons for army commands at the bottom left.

const Data = preload("res://scripts/data.gd")
const Skills = preload("res://scripts/skills.gd")
const Perks = preload("res://scripts/perks.gd")
const Minimap = preload("res://scripts/minimap.gd")
const WIDTH := 280.0
const HOLD := 0.5          # seconds to hold a tile to cancel it

var main
var wide := WIDTH          # sidebar width including any camera cutout
var panel := PanelContainer.new()
var gold_label := Label.new()
var house_label := Label.new()
var pages := {}
var tabs := {}
var page := "build"
var last_menu := "build"
var last_selection: Array = []

var info := Label.new()
var school := VBoxContainer.new()
var level_label := Label.new()
var class_grid: GridContainer
var class_buttons := {}
var create_button: Button
var recruit_grid: GridContainer
var build_ids: Array = []     # the builds that have tiles now
var face := TextureRect.new() # portrait of the one selected
var doomed := ""              # build that one more hold will remove
var doomed_at := -10.0
var upgrade_button: Button
var eject_button: Button
var sell_button: Button
var tiles := {}
var held := ""
var held_for := 0.0

var actions := HBoxContainer.new()
var act := {}
var pause_button: Button
var messages := Label.new()
var banner := Label.new()
var again: Button
var own_grid: GridContainer   # Your units and Import ZIP
var quitting := false         # one more tap leaves the match
var shown_gold := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var inset := _insets()
	wide = WIDTH + inset.y

	var style := StyleBoxFlat.new()
	style.bg_color = Color("23262d")
	style.border_color = Color("8a6d3b")
	style.border_width_left = 4
	style.set_content_margin_all(10)
	style.content_margin_right = 10 + inset.y
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = MOUSE_FILTER_STOP
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	panel.offset_left = -wide

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	_text(gold_label, 26, Color.GOLD)
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(gold_label)
	var map := Minimap.new()
	map.main = main
	map.custom_minimum_size = Vector2(0, 128)
	col.add_child(map)
	_text(house_label, 16, Color.WHITE)
	house_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(house_label)

	var row := HBoxContainer.new()
	col.add_child(row)
	for t in [["build", "Build"], ["recruit", "Recruit"], ["info", "Info"]]:
		var b := _button(t[1], show_page.bind(t[0]), Vector2(0, 58))
		b.toggle_mode = true
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(b)
		tabs[t[0]] = b
	pages.build = _grid(col)
	for kind in Data.BUILD_MENU:
		_tile(pages.build, kind, Data.BUILDINGS[kind])
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	var first := _grid(list)
	for kind in Data.RECRUITS:
		_tile(first, kind, Data.RECRUITS[kind])
	var own := _grid(list)
	own_grid = own
	own.add_theme_constant_override("h_separation", 6)
	create_button = _button("Your\nunits", func(): main.open_workshop(), Vector2(118, 58))
	own.add_child(create_button)
	own.add_child(_button("Import\nZIP", func(): main.pick_build(), Vector2(118, 58)))
	recruit_grid = _grid(list)
	recruit_grid.add_theme_constant_override("h_separation", 6)
	pages.recruit = _scroller(list, 0)
	pages.recruit.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(pages.recruit)
	pages.info = _info_page()
	col.add_child(pages.info)

	pause_button = _button("II", func(): main.paused = not main.paused, Vector2(64, 60))
	pause_button.position = Vector2(12 + inset.x, 12)
	add_child(pause_button)
	_text(messages, 18, Color.WHITE)
	messages.add_theme_constant_override("outline_size", 6)
	messages.add_theme_color_override("font_outline_color", Color.BLACK)
	messages.position = Vector2(90 + inset.x, 14)
	add_child(messages)

	add_child(actions)
	actions.add_theme_constant_override("separation", 10)
	actions.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	actions.grow_vertical = GROW_DIRECTION_BEGIN
	actions.offset_left = 12 + inset.x
	actions.offset_bottom = -14
	_action("place", "Place here", func(): main.confirm_place())
	_action("cancel", "Cancel", func(): main.placing = false)
	_action("army", "All\narmy", func(): main.select_army())
	_action("attack", "Attack\nmove", func(): main.attack_mode = not main.attack_mode)
	_action("stop", "Stop", func(): main.sim.order_stop(main.army()))
	_action("clear", "Deselect", func(): main.clear_selection())

	_text(banner, 50, Color.WHITE)
	banner.add_theme_constant_override("outline_size", 14)
	banner.add_theme_color_override("font_outline_color", Color.BLACK)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(banner)
	banner.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	banner.offset_right = -wide
	again = _button("Play again", _leave_match, Vector2(220, 80))
	add_child(again)
	again.set_anchors_and_offsets_preset(PRESET_CENTER)
	again.position += Vector2(-wide * 0.5, 90)
	shown_gold = main.sim.gold
	refresh_builds()
	show_page("build")


## Space taken by notches and rounded corners (left, right), in interface units.
func _insets() -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var safe := DisplayServer.get_display_safe_area()
	var window := Vector2(DisplayServer.window_get_size())
	var unit := get_viewport_rect().size.x / maxf(window.x, 1.0)
	return Vector2(maxf(0.0, safe.position.x), maxf(0.0, window.x - safe.end.x)) * unit


## True when a touch at this point belongs to the interface, not the map.
func covers(p: Vector2) -> bool:
	if panel.get_global_rect().has_point(p) or pause_button.get_global_rect().has_point(p):
		return true
	if again.visible and again.get_global_rect().has_point(p):
		return true
	for k in act:
		if act[k].visible and act[k].get_global_rect().has_point(p):
			return true
	return false


func field_center() -> Vector2:
	return (get_viewport_rect().size - Vector2(wide, 0)) * 0.5


func show_page(name_: String) -> void:
	page = name_
	if page != "info":
		last_menu = page
	for k in pages:
		pages[k].visible = k == page
		tabs[k].set_pressed_no_signal(k == page)


func _text(l: Label, size_: int, color: Color) -> void:
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = MOUSE_FILTER_IGNORE


func _box(color: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	return s


func _button(text: String, action: Callable, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("normal", _box(Color("343944"), Color("565d6b")))
	b.add_theme_stylebox_override("hover", _box(Color("343944"), Color("565d6b")))
	b.add_theme_stylebox_override("pressed", _box(Color("8a6d3b"), Color("e0b96a")))
	b.add_theme_stylebox_override("disabled", _box(Color("282b32"), Color("34383f")))
	if action.is_valid():
		b.pressed.connect(action)
	return b


func _action(key: String, text: String, action: Callable) -> void:
	var b := _button(text, action, Vector2(100, 78))
	act[key] = b
	actions.add_child(b)


func _grid(parent: Control) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	parent.add_child(g)
	return g


func _scroller(inside: Control, tall: float) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.scroll_deadzone = 12
	s.custom_minimum_size = Vector2(0, tall)
	s.add_child(inside)
	return s


func _picture(texture: Texture2D, size_: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size_, size_)
	t.mouse_filter = MOUSE_FILTER_IGNORE
	return t


## Makes the portrait tiles and the school buttons match the saved builds.
func refresh_builds() -> void:
	held = ""
	for id in build_ids:
		tiles[id].button.queue_free()
		tiles.erase(id)
		class_buttons[id].queue_free()
		class_buttons.erase(id)
	own_grid.visible = main.faction.is_empty()
	build_ids = main.sim.builds.keys()
	build_ids.sort_custom(func(a, b): return main.sim.builds[a].name.naturalnocasecmp_to(main.sim.builds[b].name) < 0)
	for i in build_ids.size():
		var id: String = build_ids[i]
		var who: Dictionary = main.sim.builds[id]
		_tile(recruit_grid, id, main.sim.recruit_def(id), who.portrait)
		var b := _button(who.name, func(): main.learn(_building(), id), Vector2(118, 44))
		b.icon = who.portrait
		b.expand_icon = true
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.text = who.name.left(22)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_constant_override("icon_max_width", 34)
		b.mouse_filter = MOUSE_FILTER_PASS
		class_grid.add_child(b)
		class_grid.move_child(b, i)
		class_buttons[id] = b


func _tile(parent: Control, kind: String, def: Dictionary, portrait: Texture2D = null) -> void:
	var b := _button("", Callable(), Vector2(123, 90))
	b.mouse_filter = MOUSE_FILTER_PASS
	if portrait != null:
		b.custom_minimum_size = Vector2(118, 136)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		var pic := _picture(portrait, 78)
		b.add_child(pic)
		pic.position = Vector2(20, 4)
		pic.size = Vector2(78, 78)
		var caption := Label.new()
		_text(caption, 14, Color.WHITE)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.clip_text = true
		caption.position = Vector2(4, 84)
		caption.size = Vector2(110, 48)
		b.add_child(caption)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 16 if portrait == null else 14)
	b.button_down.connect(func(): held = kind; held_for = 0.0)
	b.pressed.connect(func():
		if held == kind:
			_use_tile(kind)
		held = "")
	b.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			_cancel_tile(kind))
	var bar := ColorRect.new()
	bar.color = Color(0.3, 0.9, 0.4, 0.35)
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(bar)
	parent.add_child(b)
	tiles[kind] = {"button": b, "bar": bar, "def": def, "caption": b.get_child(1) if portrait != null else null}


func _info_page() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	face = _picture(null, 104)
	box.add_child(face)
	_text(info, 16, Color.WHITE)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(info)
	box.add_child(school)
	school.add_theme_constant_override("separation", 8)
	var classes := VBoxContainer.new()
	class_grid = _grid(classes)
	class_grid.add_theme_constant_override("h_separation", 6)
	school.add_child(_scroller(classes, 148))
	for kind in Data.CLASSES:
		var b := _button(Data.CLASSES[kind].name, func(): main.learn(_building(), kind), Vector2(118, 44))
		b.mouse_filter = MOUSE_FILTER_PASS
		class_grid.add_child(b)
		class_buttons[kind] = b
	var row := HBoxContainer.new()
	school.add_child(row)
	row.add_child(_button("-", func(): _change_target(-1), Vector2(62, 54)))
	_text(level_label, 17, Color.WHITE)
	level_label.size_flags_horizontal = SIZE_EXPAND_FILL
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(level_label)
	row.add_child(_button("+", func(): _change_target(1), Vector2(62, 54)))
	upgrade_button = _button("", func():
		if _building() != null and not main.sim.upgrade(_building()):
			main.sim.say("Not enough gold"), Vector2(0, 50))
	school.add_child(upgrade_button)
	eject_button = _button("Send all\nout", func():
		if _building() != null:
			main.sim.eject(_building()), Vector2(0, 58))
	sell_button = _button("", func():
		if _building() != null:
			main.sim.sell(_building()), Vector2(0, 58))
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 8)
	box.add_child(last)
	for x in [eject_button, sell_button]:
		x.size_flags_horizontal = SIZE_EXPAND_FILL
		last.add_child(x)
	return box


## Back to the faction screen. A match that is still going asks for a second tap.
func _leave_match() -> void:
	if main.sim.result == "" and not quitting:
		quitting = true
		return
	get_tree().reload_current_scene()


func _use_tile(kind: String) -> void:
	var sim = main.sim
	if sim.builds.has(kind) and not sim.can_recruit(kind):
		sim.say("%s needs %s" % [sim.builds[kind].name, Data.BUILDINGS[sim.recruit_def(kind).school].name])
	elif Data.RECRUITS.has(kind) or sim.builds.has(kind):
		sim.queue_recruit(kind)
	elif not sim.build.is_empty() and sim.build.kind == kind:
		if sim.build.ready:
			main.begin_place()
		else:
			sim.say("Hold the button to cancel")
	elif not sim.start_build(kind):
		sim.say("Already building something")


func _cancel_tile(kind: String) -> void:
	var sim = main.sim
	if sim.builds.has(kind) and not kind in sim.recruits:
		if not main.faction.is_empty():
			return  # a faction is changed before a match, not during one
		if doomed == kind and sim.time - doomed_at < 6.0:
			main.remove_build(kind)
		else:
			doomed = kind
			doomed_at = sim.time
			sim.say("Hold %s again to remove it from the list" % sim.builds[kind].name)
	elif Data.RECRUITS.has(kind) or sim.builds.has(kind):
		sim.cancel_recruit(kind)
	elif not sim.build.is_empty() and sim.build.kind == kind:
		sim.cancel_build()
		sim.say("Cancelled, gold refunded")


func _building():
	if main.selected.size() == 1 and main.selected[0].is_building and main.selected[0].team == Data.PLAYER:
		return main.selected[0]
	return null


func _change_target(by: int) -> void:
	var b = _building()
	if b != null:
		b.target_level = clampi(b.target_level + by, 1, b.cap())


func _process(delta: float) -> void:
	var sim = main.sim
	if held != "" and not (tiles.has(held) and tiles[held].button.is_pressed()):
		held = ""  # it turned into a scroll
	if held != "":
		held_for += delta
		if held_for >= HOLD:
			_cancel_tile(held)
			held = ""
	shown_gold = move_toward(shown_gold, sim.gold, maxf(200.0, absf(sim.gold - shown_gold) * 6.0) * delta)
	gold_label.text = "%d gold" % roundi(shown_gold)
	var rooms: Vector2i = sim.housing()
	house_label.text = "HOUSING %d / %d: half speed" % [rooms.y, rooms.x] if rooms.y > rooms.x else "Housing %d / %d used" % [rooms.y, rooms.x]
	house_label.modulate = Color.TOMATO if rooms.y > rooms.x else Color("e8d3a2")
	for kind in tiles:
		_update_tile(kind)
	tabs.build.text = "Ready!" if not sim.build.is_empty() and sim.build.ready else "Build"

	# Follow the selection, and return to the last menu when it is cleared.
	if main.selected != last_selection:
		if main.selected.is_empty() and page == "info":
			show_page(last_menu)
		elif not main.selected.is_empty():
			show_page("info")
		last_selection = main.selected.duplicate()
	_update_selection()

	var troops: bool = not main.army().is_empty()
	act.place.visible = main.placing
	act.cancel.visible = main.placing
	act.place.disabled = not main.placing or not sim.can_place(sim.build.kind, main.placing_cell())
	act.army.visible = not main.placing
	act.attack.visible = troops and not main.placing
	act.stop.visible = troops and not main.placing
	act.clear.visible = not main.selected.is_empty() and not main.placing
	_lit(act.attack, main.attack_mode)

	messages.text = "\n".join(sim.messages.filter(func(m): return sim.time - m.time < 7.0).map(func(m): return m.text))
	if main.placing:
		messages.text = "Drag to position the building"
	elif main.attack_mode:
		messages.text = "Tap where to attack"
	banner.text = "PAUSED" if main.paused else ""
	again.visible = sim.result != "" or main.paused
	quitting = quitting and main.paused
	again.text = "New match" if sim.result != "" else ("Tap again to quit" if quitting else "Quit match")
	if sim.result != "":
		banner.text = sim.result.to_upper()
		banner.modulate = Color.GOLD if sim.result == "victory" else Color.TOMATO


func _lit(b: Button, on: bool) -> void:
	b.modulate = Color(1.6, 1.35, 0.7) if on else Color.WHITE


func _update_tile(kind: String) -> void:
	var sim = main.sim
	var t: Dictionary = tiles[kind]
	var b: Button = t.button
	var progress := 0.0
	var second := "%d" % t.def.cost
	if Data.RECRUITS.has(kind) or sim.builds.has(kind):
		b.disabled = Data.RECRUITS.has(kind) and not sim.can_recruit(kind)
		b.modulate = Color.WHITE if sim.can_recruit(kind) else Color(1, 1, 1, 0.5)
		var n: int = sim.recruits.count(kind)
		if n > 0:
			second += "  x%d" % n
			if sim.recruits[0] == kind:
				progress = sim.recruit_progress
	else:
		b.disabled = not sim.unlocked(kind)
		if not sim.build.is_empty() and sim.build.kind == kind:
			progress = sim.build.progress
			second = "PLACE" if sim.build.ready else "%d%%" % int(progress * 100)
	if t.caption != null:
		t.caption.text = "%s\n%s" % [t.def.name, second]
	else:
		b.text = "%s\n%s" % [t.def.name, second]
	t.bar.size = Vector2(b.size.x * progress, b.size.y)


func _update_selection() -> void:
	var sel: Array = main.selected
	var b = _building()
	school.visible = b != null and b.def.has("teaches")
	sell_button.visible = b != null
	face.texture = sel[0].build.get("portrait") if sel.size() == 1 and not sel[0].is_building else null
	face.visible = face.texture != null
	eject_button.visible = school.visible
	if b != null:
		sell_button.text = "Sell for\n%d" % floori(b.def.cost * 0.5)
	if sel.is_empty():
		info.text = "Nothing selected.\n\nSelect commoners, then tap a school to train them:\n\nBarracks: melee\nArchery Range: archers\nArcane Circle: spellcasters"
		return
	if sel.size() == 1:
		var s = sel[0]
		info.text = "%s\nHP %d / %d" % [s.title(), s.hp, s.max_hp]
		if not s.is_building:
			info.text += "\nResists %d%% / %d%% magic\nTenacity %d%%" % [roundi(s.stats.guard[0] * 100), roundi(s.stats.guard[1] * 100), roundi(s.stats.guard[2] * 100)]
		if s.is_building:
			info.text += "\n\n" + s.def.about if s.def.has("about") else ""
			if school.visible:
				level_label.text = "Train to\nLv %d" % s.target_level
				for kind in class_buttons:
					var own: bool = main.sim.builds.has(kind)
					class_buttons[kind].visible = (main.sim.builds[kind].kind if own else kind) in s.def.teaches and (own or main.faction.is_empty())
					_lit(class_buttons[kind], not main.pupils.is_empty())
				info.text = "%s\nTraining %d of %d\n%s" % [s.title(), s.trainees.size(), Data.TRAIN_SLOTS,
					"Pick a class for these %d:" % main.pupils.size() if not main.pupils.is_empty() else "Tap a class to train one:"]
				if not class_buttons.values().any(func(b2): return b2.visible):
					info.text = "%s\nNobody in your faction trains here." % s.title()
				upgrade_button.disabled = s.tier >= Data.TIER_CAP.size() - 1 or s.upgrading > 0.0
				upgrade_button.text = "Highest tier" if s.tier >= Data.TIER_CAP.size() - 1 else ("Upgrading..." if s.upgrading > 0.0 \
					else "Upgrade to Lv %d (%d)" % [Data.TIER_CAP[s.tier + 1], Data.UPGRADE_COST[s.tier]])
				eject_button.disabled = s.trainees.is_empty()
		elif not s.build.is_empty() and s.level > 0:
			if s.build.special != "":
				info.text += "\n" + Perks.title(s.build.special)
			if s.stats.skill.is_empty() or s.stats.skill.shape == "weapon":
				info.text += "\n%s: %d x %d damage" % [s.stats.weapon, s.stats.attacks, Skills.average(s.stats.dice) + s.stats.mod]
			if not s.stats.skill.is_empty():
				info.text += "\n" + Skills.describe(s.stats.skill)
			for step in s.build.plan:
				if step.level > s.level:
					info.text += "\nLv %d: %s" % [step.level, Skills.title(step.skill)]
					break
		elif Data.CLASSES.has(s.kind):
			var c: Dictionary = Data.CLASSES[s.kind]
			info.text += "\n%s: %d x %d damage\n%s" % [c.weapon, s.stats.attacks, Skills.average(s.stats.dice) + s.stats.mod, c.about]
		if not s.is_building and not s.stats.get("technique", {}).is_empty():
			info.text += "\n" + Skills.describe(s.stats.technique)
		if not s.is_building and s.level > 0 and s.level < s.cap():
			info.text += "\nXP %d / %d" % [s.xp, Data.xp_needed(s.level)]
		return
	var counts := {}
	for u in sel:
		counts[u.title()] = counts.get(u.title(), 0) + 1
	var lines: Array = []
	for k in counts:
		lines.append("%d x %s" % [counts[k], k])
	if lines.size() > 9:
		lines = lines.slice(0, 8) + ["and more"]
	info.text = "\n".join(lines)
