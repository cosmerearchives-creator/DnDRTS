extends Control
## Touch-first interface: a Red Alert style sidebar on the right with tabs,
## and thumb buttons for army commands at the bottom left.

const Data = preload("res://scripts/data.gd")
const Skills = preload("res://scripts/skills.gd")
const Perks = preload("res://scripts/perks.gd")
const Realms = preload("res://scripts/realms.gd")
const Minimap = preload("res://scripts/minimap.gd")
const WIDTH := 280.0
const HOLD := 0.5          # seconds to hold a tile to cancel it
const CREAM := Color("f6e2b3")
# The frames, cut from the user's mockup by tools/ui.py.
const PLATE := preload("res://art/ui/chip.png")
const PLATE_ON := preload("res://art/ui/chip_on.png")
const GROUP := preload("res://art/ui/group.png")
const SIDE := preload("res://art/ui/side.png")

var main
var wide := WIDTH          # sidebar width including any camera cutout
var panel := PanelContainer.new()
var map: Control      # the small one in the sidebar
var gold_label := Label.new()
var clock := Control.new()   # the time of day, with a sun or a moon
var house_label := Label.new()
var pages := {}
var tabs := {}
var tab_words := {}
var page := "operational"  # one of the four tabs, or info while something is selected
var last_menu := "operational"
var last_selection: Array = []

var info := Label.new()
var school := VBoxContainer.new()
var level_label := Label.new()
var class_grid: GridContainer
var class_buttons := {}
var create_button: Button
var grids := {}               # tab -> where its tiles go
var recruit_grid: GridContainer
var craft_buttons := {}
var build_ids: Array = []     # the builds that have tiles now
var face := TextureRect.new() # portrait of the one selected
var doomed := ""              # build that one more hold will remove
var doomed_at := -10.0
var upgrade_button: Button
var classes_list: ScrollContainer
var eject_button: Button
var sell_button: Button
var tiles := {}
var held := ""
var held_for := 0.0
var teams := HBoxContainer.new()   # number groups for fingers: tap to select one, hold to make one
var team_buttons := {}
var joining := 0
var joining_for := 0.0

var powers := VBoxContainer.new()   # quick buttons for what is unlocked, on the left
var quick := {}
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

	var style := _skin(SIDE, 0, 0)
	style.texture_margin_left = 12
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	style.set_content_margin_all(10)
	style.content_margin_left = 16
	style.content_margin_right = 8 + inset.y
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
	var top := HBoxContainer.new()
	var purse := PanelContainer.new()
	var frame := _skin(GROUP, 8, 8)
	frame.set_content_margin_all(2)
	purse.add_theme_stylebox_override("panel", frame)
	purse.add_child(top)
	col.add_child(purse)
	clock.custom_minimum_size = Vector2(66, 30)
	clock.mouse_filter = MOUSE_FILTER_IGNORE
	clock.draw.connect(_draw_clock)
	top.add_child(clock)
	gold_label.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(gold_label)
	var even := Control.new()   # as wide as the clock, so the gold stays in the middle
	even.custom_minimum_size = Vector2(30, 0)
	top.add_child(even)
	map = Minimap.new()
	map.main = main
	map.custom_minimum_size = Vector2(0, 122)
	col.add_child(map)
	_text(house_label, 16, Color.WHITE)
	house_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(house_label)

	var row := HBoxContainer.new()
	col.add_child(row)
	row.add_theme_constant_override("separation", 5)
	for t in Realms.TABS:
		var b := _button("", show_page.bind(t), Vector2(0, 60))
		b.toggle_mode = true
		b.clip_text = true
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(b)
		tabs[t] = b
		b.add_theme_stylebox_override("pressed", _skin(PLATE_ON, 18, 16, Color(0.62, 0.55, 0.5)))
		var icon := Control.new()
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(icon)
		icon.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		icon.draw.connect(_tab_icon.bind(icon, t))
		var word := Label.new()
		_text(word, 10, Color.WHITE)
		word.text = Realms.TABS[t]
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		b.add_child(word)
		word.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		word.offset_bottom = -3
		tab_words[t] = word
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 8)
		grids[t] = _grid(list)
		if t == "intelligent":
			own_grid = _grid(list)
			own_grid.add_theme_constant_override("h_separation", 6)
			create_button = _button("Your\nunits", func(): main.open_workshop(), Vector2(118, 58))
			own_grid.add_child(create_button)
			own_grid.add_child(_button("Import\nZIP", func(): main.pick_build(), Vector2(118, 58)))
			recruit_grid = _grid(list)
			recruit_grid.add_theme_constant_override("h_separation", 6)
		pages[t] = _scroller(list, 0)
		pages[t].size_flags_vertical = SIZE_EXPAND_FILL
		col.add_child(pages[t])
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

	add_child(powers)
	powers.position = Vector2(12 + inset.x, 88)
	powers.add_theme_constant_override("separation", 8)
	add_child(actions)
	actions.add_theme_constant_override("separation", 10)
	actions.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	actions.grow_vertical = GROW_DIRECTION_BEGIN
	actions.offset_left = 12 + inset.x
	actions.offset_bottom = -14
	add_child(teams)
	teams.add_theme_constant_override("separation", 6)
	teams.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	teams.grow_vertical = GROW_DIRECTION_BEGIN
	teams.offset_left = 12 + inset.x
	teams.offset_bottom = -102
	for i in 5:
		_team_button(KEY_1 + i)
	_action("place", "Place here", func(): main.confirm_place())
	_action("cancel", "Cancel", func(): main.stop_placing(); main.aiming = "")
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
	show_page("operational")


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
	for id in quick:
		if quick[id].visible and quick[id].get_global_rect().has_point(p):
			return true
	if teams.visible and teams.get_global_rect().has_point(p):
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
		if tabs.has(k):
			tabs[k].set_pressed_no_signal(k == page)


func _text(l: Label, size_: int, color: Color) -> void:
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = MOUSE_FILTER_IGNORE


func _wide(l: Label, letters: int) -> float:
	return l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x


func _box(color: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	return s


## A piece of the mockup that keeps its corners and stretches in between.
func _skin(texture: Texture2D, side: float, rim: float, shade: Color = Color.WHITE) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = texture
	s.texture_margin_left = side
	s.texture_margin_right = side
	s.texture_margin_top = rim
	s.texture_margin_bottom = rim
	s.modulate_color = shade
	s.set_content_margin_all(0)
	return s


func _button(text: String, action: Callable, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("normal", _skin(PLATE, 18, 16))
	b.add_theme_stylebox_override("hover", _skin(PLATE, 18, 16))
	b.add_theme_stylebox_override("pressed", _skin(PLATE_ON, 18, 16))
	b.add_theme_stylebox_override("disabled", _skin(PLATE, 18, 16, Color(0.62, 0.62, 0.68)))
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, CREAM)
	b.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.85))
	b.add_theme_constant_override("outline_size", 4)
	if action.is_valid():
		b.pressed.connect(action)
	return b


func _team_button(key: int) -> void:
	var b := _button("", Callable(), Vector2(66, 50))
	b.button_down.connect(func(): joining = key; joining_for = 0.0)
	b.pressed.connect(func():
		if joining == key:  # otherwise the hold has done its work
			if _team(key).is_empty():
				main.sim.say("Hold %d to make the selected troops group %d" % [key - KEY_0, key - KEY_0])
			else:
				main.recall_group(key)
		joining = 0)
	teams.add_child(b)
	team_buttons[key] = b


func _team(key: int) -> Array:
	return main.groups.get(key, []).filter(func(u): return u.alive)


func _update_teams(delta: float) -> void:
	if joining != 0 and not team_buttons[joining].is_pressed():
		joining = 0
	if joining != 0:
		joining_for += delta
		if joining_for >= HOLD:
			if main.army().is_empty():
				main.sim.say("Select the troops for group %d first" % (joining - KEY_0))
			else:
				main.set_group(joining, main.army())
				main.sim.say("Group %d: %d" % [joining - KEY_0, main.army().size()])
			joining = 0
	teams.visible = main.touch and act.army.visible and (not main.army().is_empty() or team_buttons.keys().any(func(k): return not _team(k).is_empty()))
	for key in team_buttons:
		var who := _team(key)
		var b: Button = team_buttons[key]
		b.text = "%d" % (key - KEY_0) if who.is_empty() else "%d: %d" % [key - KEY_0, who.size()]
		_lit(b, not who.is_empty() and main.selected.size() == who.size() and who.all(func(u): return u in main.selected))
		if who.is_empty():
			b.modulate = Color(1, 1, 1, 0.55)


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


## Makes the tiles and the school buttons match the realm, or the saved builds.
func refresh_builds() -> void:
	held = ""
	for id in tiles:
		tiles[id].button.queue_free()
	tiles = {}
	for id in build_ids:
		class_buttons[id].queue_free()
		class_buttons.erase(id)
	var realm: Dictionary = main.sim.realm
	own_grid.visible = main.faction.is_empty()
	var menu: Dictionary = realm.get("menu", Realms.FREE)
	for t in menu:
		for kind in menu[t]:
			if main.sim.dry(kind):
				continue
			if Data.BUILDINGS.has(kind):
				_tile(grids[t], kind, Data.BUILDINGS[kind], Realms.building(kind))
			else:
				_tile(grids[t], kind, main.sim.recruit_def(kind), Realms.face(kind))
	for id in quick:
		quick[id].queue_free()
	quick = {}
	for id in realm.get("powers", []):
		_tile(grids.tactical, id, Data.POWERS[id], null)
		_power_icon(tiles[id].button, id, Vector2(61, 29))
		tiles[id].button.move_child(tiles[id].bar, -1)
		var b := _button("", func(): main.aim(id), Vector2(76, 76))
		powers.add_child(b)
		quick[id] = b
		_power_icon(b, id, Vector2(38, 31))
		var word := Label.new()
		_text(word, 13, Color.WHITE)
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		b.add_child(word)
		word.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		word.offset_bottom = -3
		b.set_meta("word", word)
	build_ids = main.sim.builds.keys()
	if realm.is_empty():
		build_ids.sort_custom(func(a, b): return main.sim.builds[a].name.naturalnocasecmp_to(main.sim.builds[b].name) < 0)
	for i in build_ids.size():
		var id: String = build_ids[i]
		var who: Dictionary = main.sim.builds[id]
		_tile(recruit_grid, id, main.sim.recruit_def(id), who.portrait, realm.is_empty())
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


## House, tower, helmet or paw.
func _tab_icon(on: Control, t: String) -> void:
	var c := Vector2(on.size.x * 0.5, 22)
	var col := Color("f0cf8a")
	match t:
		"operational":
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-15, 0), c + Vector2(0, -14), c + Vector2(15, 0)]), col)
			on.draw_rect(Rect2(c + Vector2(-10, 1), Vector2(7, 12)), col)
			on.draw_rect(Rect2(c + Vector2(3, 1), Vector2(7, 12)), col)
			on.draw_rect(Rect2(c + Vector2(-4, 1), Vector2(8, 4)), col)
		"tactical":
			on.draw_rect(Rect2(c + Vector2(-8, -4), Vector2(16, 17)), col)
			for x in [-11, -3, 5]:
				on.draw_rect(Rect2(c + Vector2(x, -13), Vector2(6, 7)), col)
			on.draw_rect(Rect2(c + Vector2(-11, -8), Vector2(22, 5)), col)
		"intelligent":
			on.draw_circle(c + Vector2(0, -7), 6.5, col)
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-13, 13), c + Vector2(-9, 2), c + Vector2(9, 2), c + Vector2(13, 13)]), col)
		"monstrous":
			on.draw_circle(c + Vector2(0, 6), 7.5, col)
			for p in [Vector2(-11, -1), Vector2(-4, -9), Vector2(4, -9), Vector2(11, -1)]:
				on.draw_circle(c + p, 3.8, col)


## A shield, a sun, wings or a horned head of fire.
func _power_icon(on: Control, id: String, c: Vector2) -> void:
	var icon := Control.new()
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	on.add_child(icon)
	icon.draw.connect(_draw_power.bind(icon, id, c))


func _draw_power(icon: Control, id: String, c: Vector2) -> void:
	var gold := Color("f0cf8a")
	var fire := Color("ff8a3c")
	match id:
		"rally":
			icon.draw_colored_polygon(PackedVector2Array([c + Vector2(-15, -16), c + Vector2(0, -20), c + Vector2(15, -16), c + Vector2(14, 3), c + Vector2(0, 19), c + Vector2(-14, 3)]), gold)
			icon.draw_line(c + Vector2(0, -13), c + Vector2(0, 11), Color("4a5a86"), 4.0)
			icon.draw_line(c + Vector2(-9, -5), c + Vector2(9, -5), Color("4a5a86"), 4.0)
		"mercy":
			icon.draw_circle(c, 9.0, gold)
			for k in 12:
				var way := Vector2.from_angle(k * TAU / 12.0)
				icon.draw_line(c + way * 12.0, c + way * (21.0 if k % 2 == 0 else 17.0), gold, 3.0)
		"wings":
			for s in [-1, 1]:
				icon.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 3, 6), c + Vector2(s * 9, -12), c + Vector2(s * 27, -17), c + Vector2(s * 24, -4), c + Vector2(s * 18, 0), c + Vector2(s * 17, 9), c + Vector2(s * 10, 6), c + Vector2(s * 6, 15)]), fire)
		"avatar":
			icon.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -7), c + Vector2(11, -7), c + Vector2(8, 10), c + Vector2(0, 19), c + Vector2(-8, 10)]), fire)
			for s in [-1, 1]:
				icon.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 7, -7), c + Vector2(s * 19, -9), c + Vector2(s * 21, -21), c + Vector2(s * 26, -9), c + Vector2(s * 18, -1), c + Vector2(s * 10, -1)]), fire)
				icon.draw_circle(c + Vector2(s * 5, 0), 2.6, Color("2a1410"))
		"frenzy":
			# Two crossed blades over drops of blood.
			for s in [-1, 1]:
				icon.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 15, 15), c + Vector2(s * 11, 18), c + Vector2(-s * 14, -13), c + Vector2(-s * 17, -21), c + Vector2(-s * 9, -17)]), fire)
				icon.draw_line(c + Vector2(s * 5, 14), c + Vector2(s * 14, 5), gold, 4.0)
		"repulse":
			# A rune that pushes in every direction.
			var blue := Color("7fcaff")
			icon.draw_arc(c, 8.0, 0, TAU, 24, blue, 3.0)
			for k in 8:
				var way := Vector2.from_angle(k * TAU / 8.0)
				icon.draw_line(c + way * 12.0, c + way * 20.0, gold, 3.0)
				icon.draw_colored_polygon(PackedVector2Array([c + way * 25.0, c + way * 18.0 + way.orthogonal() * 4.5, c + way * 18.0 - way.orthogonal() * 4.5]), gold)
		"armada":
			# Three ships, one behind the other.
			for s in [Vector2(-15, -9), Vector2(15, -9), Vector2(0, 5)]:
				var big := 1.35 if s.x == 0.0 else 0.8
				icon.draw_colored_polygon(PackedVector2Array([c + s + Vector2(-17, -4) * big, c + s + Vector2(17, -4) * big, c + s + Vector2(9, 6) * big, c + s + Vector2(-9, 6) * big]), gold if big > 1.0 else Color("b08d4e"))
				icon.draw_rect(Rect2(c + s + Vector2(-5, -11) * big, Vector2(10, 7) * big), gold if big > 1.0 else Color("b08d4e"))
				for x in [-8, 6]:
					icon.draw_rect(Rect2(c + s + Vector2(x, 7) * big, Vector2(3, 5) * big), Color("7fcaff"))
		"swarm":
			# Eyes in a hole in the ground.
			icon.draw_set_transform(c + Vector2(0, 2), 0.0, Vector2(1.0, 0.72))
			icon.draw_circle(Vector2.ZERO, 24.0, Color("8a6a45"))
			icon.draw_circle(Vector2.ZERO, 18.0, Color("120d08"))
			icon.draw_set_transform(Vector2.ZERO)
			for p in [Vector2(-9, -2), Vector2(3, -5), Vector2(1, 5)]:
				icon.draw_circle(c + p, 2.3, Color("c8f03a"))
				icon.draw_circle(c + p + Vector2(6, 0), 2.3, Color("c8f03a"))


## The corner map needs a building of its own in some realms, and housing enough to run it.
func map_state() -> String:
	var realm: Dictionary = main.sim.realm
	if realm.is_empty():
		return ""
	if not main.sim.buildings.any(func(b): return b.team == Data.PLAYER and b.alive and b.def.has("map")):
		for kind in realm.menu.operational:
			if Data.BUILDINGS[kind].has("map"):
				return "No map yet: build a\n" + Data.BUILDINGS[kind].name
	return "" if main.sim.work_rate() >= 1.0 else "The map is dark:\nshort of housing"


## A picture with a name and a price. Saved units get a bigger one, because their portrait is how you know them.
func _tile(parent: Control, kind: String, def: Dictionary, portrait: Texture2D, big := false) -> void:
	var b := _button("", Callable(), Vector2(118, 136) if big else Vector2(123, 92))
	b.mouse_filter = MOUSE_FILTER_PASS
	var pic := _picture(portrait, 0)
	b.add_child(pic)
	pic.position = Vector2(20, 4) if big else Vector2(8, 3)
	pic.size = Vector2(78, 78) if big else Vector2(107, 52)
	var caption := Label.new()
	_text(caption, 14 if big else 13, Color.WHITE)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.clip_text = true
	caption.add_theme_constant_override("line_spacing", -1)
	caption.position = Vector2(4, 84 if big else 55)
	caption.size = Vector2(110 if big else 115, 48 if big else 36)
	b.add_child(caption)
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
	tiles[kind] = {"button": b, "bar": bar, "def": def, "caption": caption}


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
	classes_list = _scroller(classes, 148)
	school.add_child(classes_list)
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
	for id in Data.CRAFTS:
		var b := _button("", func():
			if _building() != null and not main.sim.start_craft(_building(), id):
				main.sim.say(main.sim.craft_block(_building(), id)), Vector2(0, 84))
		box.add_child(b)
		craft_buttons[id] = b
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
	var lacks: Array = sim.missing(kind)
	if not lacks.is_empty():
		sim.say("%s needs: %s" % [tiles[kind].def.name, ", ".join(lacks)])
	elif Data.POWERS.has(kind):
		main.aim(kind)
	elif not Data.BUILDINGS.has(kind):
		if sim.taken(kind):
			sim.say("There is only one %s" % tiles[kind].def.name)
		else:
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
	if Data.POWERS.has(kind):
		sim.say("%s: %s" % [Data.POWERS[kind].name, Data.POWERS[kind].about])
	elif sim.builds.has(kind) and not kind in sim.recruits:
		if not main.faction.is_empty():
			return  # a faction is changed before a match, not during one
		if doomed == kind and sim.time - doomed_at < 6.0:
			main.remove_build(kind)
		else:
			doomed = kind
			doomed_at = sim.time
			sim.say("Hold %s again to remove it from the list" % sim.builds[kind].name)
	elif not Data.BUILDINGS.has(kind):
		sim.cancel_recruit(kind)
	elif not sim.build.is_empty() and sim.build.kind == kind:
		sim.cancel_build()
		sim.say("Cancelled, gold refunded")


func _building():
	if main.selected.size() == 1 and main.selected[0].is_building and main.selected[0].team == Data.PLAYER:
		return main.selected[0]
	return null


func _draw_clock() -> void:
	var h: float = main.sim.hour()
	var night: bool = main.sim.is_night()
	var at := Vector2(9, 16)
	if night:
		clock.draw_circle(at, 8, Color("c9d6ff"))
		clock.draw_circle(at + Vector2(4, -3), 7, Color("23262d"))
	else:
		clock.draw_circle(at, 5.5, Color("ffcf5a"))
		for i in 8:
			var way := Vector2.from_angle(TAU * i / 8.0)
			clock.draw_line(at + way * 7.0, at + way * 9.5, Color("ffcf5a"), 1.5)
	clock.draw_string(ThemeDB.fallback_font, Vector2(22, 22), "%02d:%02d" % [floori(h), floori(fmod(h, 1.0) * 6.0) * 10], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("c9d6ff") if night else Color("ffb070") if main.sim.darkness() > 0.0 else Color("e8d3a2"))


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
	clock.queue_redraw()
	var rooms: Vector2i = sim.housing()
	house_label.text = "HOUSING %d / %d: half speed" % [rooms.y, rooms.x] if rooms.y > rooms.x else "Housing %d / %d used" % [rooms.y, rooms.x]
	house_label.modulate = Color.TOMATO if rooms.y > rooms.x else Color("e8d3a2")
	for kind in tiles:
		_update_tile(kind)
	for t in tabs:
		var ready: bool = not sim.build.is_empty() and sim.build.ready and sim.build.kind in sim.realm.get("menu", Realms.FREE)[t]
		tab_words[t].text = "READY" if ready else Realms.TABS[t]
		_lit(tabs[t], ready)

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
	act.cancel.visible = main.placing or main.aiming != ""
	act.place.disabled = not main.placing or not sim.can_place(sim.build.kind, main.placing_cell())
	act.army.visible = not main.placing and main.aiming == ""
	act.attack.visible = troops and act.army.visible
	act.stop.visible = troops and act.army.visible
	act.clear.visible = not main.selected.is_empty() and act.army.visible
	_lit(act.attack, main.attack_mode)
	_update_teams(delta)

	messages.text = "\n".join(sim.messages.filter(func(m): return sim.time - m.time < 7.0).map(func(m): return m.text))
	if main.placing:
		messages.text = "Drag to position the building"
	elif main.attack_mode:
		messages.text = "Tap where to attack"
	elif main.aiming != "":
		messages.text = "Tap where to use %s\n%s" % [Data.POWERS[main.aiming].name, Data.POWERS[main.aiming].about]
	for id in quick:
		var ready_now: bool = sim.power_ready(id)
		quick[id].visible = sim.missing(id).is_empty()
		quick[id].get_meta("word").text = "Ready" if ready_now else _until(id)
		quick[id].modulate = Color.WHITE if ready_now else Color(1, 1, 1, 0.55)
		_lit_power(quick[id], main.aiming == id)
	banner.text = "PAUSED" if main.paused else ""
	again.visible = sim.result != "" or main.paused
	quitting = quitting and main.paused
	again.text = "New match" if sim.result != "" else ("Tap again to quit" if quitting else "Quit match")
	if sim.result != "":
		banner.text = sim.result.to_upper()
		banner.modulate = Color.GOLD if sim.result == "victory" else Color.TOMATO


## Time until a power can be used, at the speed it gathers now.
func _until(id: String) -> String:
	var left := ceili((1.0 - main.sim.charge[Data.PLAYER].get(id, 0.0)) * Data.POWERS[id].every / main.sim.work_rate())
	return "%d:%02d" % [floori(left / 60.0), left % 60]


func _lit_power(b: Button, on: bool) -> void:
	if on:
		b.modulate = Color(1.6, 1.35, 0.7)


func _lit(b: Button, on: bool) -> void:
	b.modulate = Color(1.6, 1.35, 0.7) if on else Color.WHITE


func _update_tile(kind: String) -> void:
	var sim = main.sim
	var t: Dictionary = tiles[kind]
	var b: Button = t.button
	if not b.is_visible_in_tree():
		return
	var progress := 0.0
	var second := "%d" % t.def.get("cost", 0)
	var lacks: Array = sim.missing(kind)
	if Data.POWERS.has(kind):
		progress = sim.charge[Data.PLAYER].get(kind, 0.0)
		second = "Aiming" if main.aiming == kind else "Ready" if progress >= 1.0 else _until(kind)
		progress = 0.0 if progress >= 1.0 or not lacks.is_empty() else progress
	elif not Data.BUILDINGS.has(kind):
		var line: Dictionary = sim.line_of(kind)
		var n: int = line.list.count(kind)
		if n > 0:
			second += "  x%d" % n
			if line.list[0] == kind:
				progress = line.progress
		elif sim.taken(kind):
			second = "In the field"
	elif not sim.build.is_empty() and sim.build.kind == kind:
		progress = sim.build.progress
		second = "PLACE" if sim.build.ready else "%d%%" % int(progress * 100)
	if not lacks.is_empty() and progress == 0.0:
		second = "Needs " + lacks[0]
	b.modulate = Color.WHITE if lacks.is_empty() else Color(1, 1, 1, 0.45)
	var words := "%s\n%s" % [t.def.get("short", t.def.name), second]
	if t.caption.text != words:
		t.caption.text = words
		# Long lines get smaller letters instead of losing their ends.
		var letters := 14 if t.caption.size.x < 112 else 13
		while letters > 8 and _wide(t.caption, letters) > t.caption.size.x:
			letters -= 1
		t.caption.add_theme_font_size_override("font_size", letters)
	t.bar.size = Vector2(b.size.x * progress, b.size.y)


func _update_selection() -> void:
	var sel: Array = main.selected
	var b = _building()
	school.visible = b != null and b.def.has("teaches")
	sell_button.visible = b != null
	face.texture = sel[0].build.get("portrait") if sel.size() == 1 and not sel[0].is_building else null
	face.visible = face.texture != null
	eject_button.visible = school.visible
	for id in craft_buttons:
		craft_buttons[id].visible = b != null and b.def.has("crafts")
	if b != null:
		sell_button.text = "Sell for\n%d" % floori(b.def.cost * 0.5)
	if sel.is_empty():
		info.text = "Nothing selected." if not main.sim.realm.is_empty() else "Nothing selected.\n\nSelect commoners, then tap a school to train them:\n\nBarracks: melee\nArchery Range: archers\nArcane Circle: spellcasters"
		return
	if sel.size() == 1:
		var s = sel[0]
		info.text = "%s\nHP %d / %d" % [s.title(), s.hp, s.max_hp]
		if not s.is_building:
			info.text += "\nResists %d%% / %d%% magic\nTenacity %d%%" % [roundi(s.stats.guard[0] * 100), roundi(s.stats.guard[1] * 100), roundi(s.stats.guard[2] * 100)]
		if s.is_building:
			info.text += "\n\n" + s.def.about if s.def.has("about") else ""
			if s.def.has("crafts"):
				info.text += "\n\nWhat is made here counts for everyone who fights for you."
				for id in craft_buttons:
					var c: Dictionary = Data.CRAFTS[id]
					var n: int = main.sim.crafted(id)
					var why: String = main.sim.craft_block(s, id)
					var word: String = why if why != "" and why != "Not enough gold" else "%d gold" % c.cost[mini(n, c.cost.size() - 1)]
					if s.making == id:
						word = "%d%%" % int(100.0 * (1.0 - s.upgrading / s.upgrade_time))
					craft_buttons[id].text = "%s\n%s\n%s" % [c.name, c.about % roundi(c.each * 100 * mini(n + 1, c.cost.size())), word]
					craft_buttons[id].disabled = why != "" and why != "Not enough gold"
			if school.visible:
				classes_list.visible = main.sim.realm.is_empty()
				level_label.text = "Train to\nLv %d" % s.target_level
				for kind in class_buttons:
					var own: bool = main.sim.builds.has(kind)
					class_buttons[kind].visible = main.sim.learns_at(main.sim.builds[kind] if own else {}, kind, s) and (own or main.faction.is_empty())
					_lit(class_buttons[kind], not main.pupils.is_empty())
				info.text = "%s\nTraining %d of %d\n%s" % [s.title(), s.trainees.size(), Data.TRAIN_SLOTS,
					"Pick a class for these %d:" % main.pupils.size() if not main.pupils.is_empty() else "Tap a class to train one:"]
				if not main.sim.realm.is_empty():
					info.text = "%s\nTraining %d of %d" % [s.title(), s.trainees.size(), Data.TRAIN_SLOTS]
					# A school that is a forge as well has no room for more words.
					if not s.def.has("crafts"):
						info.text += "\nNew recruits learn here on their own. To teach others more, select them and tap this building."
				elif not class_buttons.values().any(func(b2): return b2.visible):
					info.text = "%s\nNobody in your faction trains here." % s.title()
				var held_back: bool = s.tier < Data.TIER_CAP.size() - 1 and Data.TIER_CAP[s.tier] >= 10 and not main.sim.risen()
				upgrade_button.disabled = s.tier >= Data.TIER_CAP.size() - 1 or s.upgrading > 0.0 or held_back
				upgrade_button.text = "Highest tier" if s.tier >= Data.TIER_CAP.size() - 1 else ("Upgrading..." if s.upgrading > 0.0 \
					else "Lv %d needs a %s" % [Data.TIER_CAP[s.tier + 1], Data.BUILDINGS[main.sim.realm.last].name] if held_back \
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
		elif Data.BEASTS.has(s.kind):
			if s.stats.attacks > 0:
				info.text += "\n%d x %d damage" % [s.stats.get("rockets", s.stats.attacks), roundi((Skills.average(s.stats.dice) + s.stats.mod) * s.force())]
			else:
				info.text += "\nCarries %d of %d gold" % [s.cargo, s.stats.load]
			if s.next_mark() > 0.0:
				info.text += "\nExperience %d / %d" % [floori(s.earned), ceili(s.next_mark())]
			info.text += "\n" + Data.BEASTS[s.kind].about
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
