extends Control
## The screen before a match: choose a faction, or put one together from your saved units.

const Data = preload("res://scripts/data.gd")
const Factions = preload("res://scripts/factions.gd")
const Perks = preload("res://scripts/perks.gd")
const Realms = preload("res://scripts/realms.gd")
const Version = preload("res://scripts/version.gd")
const Rival = preload("res://scripts/rival.gd")
const GOLD := Color("f0cf8a")
const FREE := "free"          # every class and every saved unit
const CREAM := Color("f6e2b3")
# The frames, cut from the user's mockup by tools/ui.py.
const BUTTON := preload("res://art/ui/button.png")
const CHIP := preload("res://art/ui/chip.png")
const CHIP_ON := preload("res://art/ui/chip_on.png")
const START := preload("res://art/ui/start.png")
const GROUP := preload("res://art/ui/group.png")
const NOTE := preload("res://art/ui/note.png")
const TITLE := preload("res://art/ui/title.png")
const PLINTH := preload("res://art/ui/plinth.png")
const WALL := preload("res://art/ui/wall.png")
const CARDS := {"crown": [preload("res://art/ui/card_crown.png"), preload("res://art/ui/gears_crown.png")],
	"ember": [preload("res://art/ui/card_ember.png"), preload("res://art/ui/gears_ember.png")],
	"horde": [preload("res://art/ui/card_horde.png"), preload("res://art/ui/gears_horde.png")],
	"rune": [preload("res://art/ui/card_rune.png"), preload("res://art/ui/gears_rune.png")],
	"plain": [preload("res://art/ui/card_plain.png"), preload("res://art/ui/gears_plain.png")]}

var main
var all := {}
var editing := {}            # the faction on the workbench, empty on the first page
var page := MarginContainer.new()
var levels := {}            # how well the warchief and the rivals play -> its button
var rivals: Array = []      # how many rivals there are -> its button
var map_button: Button
var level_about: Label
var cards := {}              # realm, faction id, or FREE -> its card
var unit_tiles := {}
var colour_buttons: Array = []
var name_field: LineEdit
var count_label: Label
var start_button: Button
var delete_button: Button
var list: ScrollContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var back := TextureRect.new()
	back.texture = WALL
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(back)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var inset: Vector2 = main.hud._insets()
	page.add_theme_constant_override("margin_left", int(24 + inset.x))
	page.add_theme_constant_override("margin_right", int(24 + inset.y))
	page.add_theme_constant_override("margin_top", 6)
	page.add_theme_constant_override("margin_bottom", 10)
	all = Factions.load_all()
	refresh()


## Draws the page again, for instance after a unit was made or deleted.
func refresh() -> void:
	if editing.is_empty():
		_choose_page()
	else:
		_edit_page()


func _fresh() -> VBoxContainer:
	for c in page.get_children():
		page.remove_child(c)
		c.queue_free()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	page.add_child(col)
	return col


func _label(text: String, size_: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	main.hud._text(l, size_, color)
	return l


func _button(text: String, action: Callable, wide: float) -> Button:
	var b: Button = main.hud._button(text, action, Vector2(wide, 58))
	_dress(b, main.hud._skin(BUTTON, 24, 20))
	b.add_theme_font_size_override("font_size", 18)
	return b


func _dress(b: Button, skin: StyleBoxTexture) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var s: StyleBoxTexture = skin.duplicate()
		if state == "pressed":
			s.modulate_color *= Color(1.45, 1.3, 1.05)
		elif state == "disabled":
			s.modulate_color *= Color(0.6, 0.6, 0.65)
		b.add_theme_stylebox_override(state, s)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, CREAM)
	b.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.85))
	b.add_theme_constant_override("outline_size", 4)


## A plate with something lying on it.
func _plate(inside: Control, skin: StyleBoxTexture, sides: float, ends: float) -> PanelContainer:
	var plate := PanelContainer.new()
	skin.content_margin_left = sides
	skin.content_margin_right = sides
	skin.content_margin_top = ends
	skin.content_margin_bottom = ends
	plate.add_theme_stylebox_override("panel", skin)
	plate.add_child(inside)
	return plate


func _shadowed(l: Label) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


func _list(col: VBoxContainer, inside: Control) -> void:
	list = main.hud._scroller(inside, 0)
	list.size_flags_vertical = SIZE_EXPAND_FILL
	inside.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_child(list)


func _gap(row: HBoxContainer) -> void:
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(gap)


# --- choosing ------------------------------------------------------------

func _choose_page() -> void:
	var col := _fresh()
	var title := _shadowed(_label("Choose your faction", 31, CREAM))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var skin: StyleBoxTexture = main.hud._skin(TITLE, 0, 0)
	skin.texture_margin_left = 84
	skin.texture_margin_right = 50
	var plate := _plate(title, skin, 88, 6)
	plate.custom_minimum_size.y = 63
	plate.size_flags_horizontal = SIZE_SHRINK_CENTER
	col.add_child(plate)
	var how := HBoxContainer.new()
	how.add_theme_constant_override("separation", 10)
	col.add_child(how)
	_word(how, "Rivals")
	rivals = []
	var group := HBoxContainer.new()
	for n in 3:
		rivals.append(_button(["None", "One", "Two"][n], set_rivals.bind(n), 76))
		group.add_child(rivals[n])
	how.add_child(_plate(group, main.hud._skin(GROUP, 8, 8), 6, 4))
	_word(how, "  Skill")
	levels = {}
	group = HBoxContainer.new()
	for id in Rival.LEVELS:
		levels[id] = _button(Rival.LEVELS[id].name, set_level.bind(id), 96)
		group.add_child(levels[id])
	how.add_child(_plate(group, main.hud._skin(GROUP, 8, 8), 6, 4))
	level_about = _label("", 15, Color("2a1c08"))
	level_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	level_about.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level_about.size_flags_horizontal = SIZE_EXPAND_FILL
	var note := _plate(level_about, main.hud._skin(NOTE, 14, 12), 16, 5)
	note.size_flags_horizontal = SIZE_EXPAND_FILL
	how.add_child(note)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	cards = {}
	for id in Realms.ALL:
		_realm_card(rows, id)
	for f in all.factions:
		_card(rows, f)
	_card(rows, {})
	_list(col, rows)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	row.add_child(_button("New faction", func(): edit(Factions.create(all.factions.size())), 180))
	row.add_child(_button("Your units", func(): main.open_workshop(), 180))
	row.add_child(_button("Import ZIP", func(): main.pick_build(), 160))
	var version := _label("Version " + Version.NAME, 15, Color("8b909b"))
	version.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	version.size_flags_vertical = SIZE_FILL
	row.add_child(version)
	_gap(row)
	map_button = _button("", func(): set_water(not all.water), 190)
	row.add_child(map_button)
	start_button = _button("Start", start, 260)
	_dress(start_button, main.hud._skin(START, 40, 22))
	start_button.add_theme_font_size_override("font_size", 26)
	row.add_child(start_button)
	if not all.factions.any(func(f): return f.id == all.chosen):
		if not Realms.ALL.has(all.chosen) and all.chosen != FREE:
			all.chosen = Realms.ALL.keys()[0]
	choose(all.chosen)
	set_level(all.level)
	set_rivals(all.rivals)
	set_water(all.water)
	_show_chosen()


## Brings the chosen one into view, once everything has its place.
func _show_chosen() -> void:
	for i in 2:
		await get_tree().process_frame
	if is_instance_valid(list) and is_instance_valid(cards.get(all.chosen)) and list.is_ancestor_of(cards[all.chosen]):
		list.ensure_control_visible(cards[all.chosen])


func _word(row: HBoxContainer, text: String) -> void:
	var l := _shadowed(_label(text, 20, CREAM))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = SIZE_FILL
	row.add_child(l)


## How many others play for themselves besides the warchief. It is kept for the next match.
func set_rivals(n: int) -> void:
	all.rivals = n
	for i in rivals.size():
		_mark(rivals[i], i == n)
	_tell()


## Whether the match is by the sea. It is kept for the next one.
func set_water(yes: bool) -> void:
	all.water = yes
	map_button.text = "Map: Sea" if yes else "Map: Land"
	_mark(map_button, yes)
	_tell()


## What the choices above mean.
func _tell() -> void:
	var hoard := "The warchief holds a corner of the sea with his hoard. " if all.water else "The warchief sits in the middle with his hoard. "
	level_about.text = (["Destroy the warchief. ", "Outlast your rival. " + hoard, "Outlast both rivals. " + hoard][all.rivals]) + Rival.LEVELS[all.level].about


func _mark(b: Button, on: bool) -> void:
	var skin: StyleBoxTexture = main.hud._skin(CHIP_ON if on else CHIP, 18, 16)
	b.add_theme_stylebox_override("normal", skin)
	b.add_theme_stylebox_override("hover", skin)


## How well the warchief and the rivals play. It is kept for the next match.
func set_level(id: String) -> void:
	all.level = id
	for k in levels:
		_mark(levels[k], k == id)
	_tell()


## A framed card with room on the left for words, then the gears, then whatever is put on the right.
func _frame(parent: Control, id: String, kind: String, words_wide: float) -> Array:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size.y = 112   # four of them fit on a phone
	b.mouse_filter = MOUSE_FILTER_PASS
	b.pressed.connect(choose.bind(id))
	var skin: StyleBoxTexture = main.hud._skin(CARDS[kind][0], 26, 0)
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, skin)
	parent.add_child(b)
	cards[id] = b
	# The ring of light around the chosen one.
	var ring := Panel.new()
	ring.name = "Ring"
	ring.mouse_filter = MOUSE_FILTER_IGNORE
	var glow: StyleBoxFlat = main.hud._box(Color(0, 0, 0, 0), Color("ffd477"))
	glow.set_border_width_all(3)
	glow.set_corner_radius_all(10)
	glow.draw_center = false
	glow.shadow_color = Color(1.0, 0.72, 0.25, 0.45)
	glow.shadow_size = 4
	ring.add_theme_stylebox_override("panel", glow)
	b.add_child(ring)
	ring.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	b.add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_left = 30
	row.offset_right = -30
	row.offset_top = 4
	row.offset_bottom = -4
	var words := VBoxContainer.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	words.custom_minimum_size.x = words_wide
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(words)
	var gears: TextureRect = main.hud._picture(CARDS[kind][1], 0)
	gears.custom_minimum_size = Vector2(CARDS[kind][1].get_width(), 0)
	row.add_child(gears)
	return [row, words]


## Somebody standing on a base of their own.
func _stand(texture: Texture2D, wide: float) -> Control:
	var spot := Control.new()
	spot.mouse_filter = MOUSE_FILTER_IGNORE
	spot.custom_minimum_size = Vector2(wide, 0)
	var base: TextureRect = main.hud._picture(PLINTH, 0)
	spot.add_child(base)
	base.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	base.offset_top = -62
	base.offset_bottom = -8
	var pic: TextureRect = main.hud._picture(texture, 0)
	spot.add_child(pic)
	pic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	pic.offset_top = 4
	pic.offset_bottom = -20
	return spot


func _card(parent: Control, f: Dictionary) -> void:
	var id: String = f.get("id", FREE)
	var made := _frame(parent, id, "plain", 330)
	var row: HBoxContainer = made[0]
	var words: VBoxContainer = made[1]
	if f.is_empty():
		words.add_child(_shadowed(_label("Free play", 23, CREAM)))
		words.add_child(_label("All 12 classes and every unit you saved", 15, Color("d5d8de")))
		return
	words.size_flags_horizontal = SIZE_FILL
	var stripe := ColorRect.new()
	stripe.color = Factions.COLOURS[f.get("colour", 0)]
	stripe.custom_minimum_size = Vector2(60, 4)
	stripe.size_flags_horizontal = SIZE_SHRINK_BEGIN
	stripe.mouse_filter = MOUSE_FILTER_IGNORE
	var name_label := _shadowed(_label(f.name, 23, CREAM))
	name_label.clip_text = true
	words.add_child(name_label)
	words.add_child(stripe)
	var team: Array = Factions.roster(f, main.library).values()
	var needs := _label(_schools(team), 14, Color("d5d8de"))
	needs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(needs)
	var faces := HBoxContainer.new()
	faces.mouse_filter = MOUSE_FILTER_IGNORE
	faces.size_flags_horizontal = SIZE_EXPAND_FILL
	faces.add_theme_constant_override("separation", 0)
	row.add_child(faces)
	for u in team:
		faces.add_child(main.hud._picture(u.portrait, 76))
	var change := _button("Edit", func(): edit(f), 90)
	change.mouse_filter = MOUSE_FILTER_PASS
	change.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(change)


func _realm_card(parent: Control, id: String) -> void:
	var realm: Dictionary = Realms.ALL[id]
	var made := _frame(parent, id, id if CARDS.has(id) else "plain", 360)
	for line in [[realm.name, 23, CREAM], [realm.about, 15, Color.WHITE], [realm.twist, 13, Color("e3cf9d")]]:
		var l := _shadowed(_label(line[0], line[1], line[2]))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		made[1].add_child(l)
	var faces := HBoxContainer.new()
	faces.mouse_filter = MOUSE_FILTER_IGNORE
	faces.add_theme_constant_override("separation", 0)
	made[0].add_child(faces)
	for pic in [Realms.building(realm.last)] + realm.get("shows", realm.menu.monstrous.filter(func(k): return not Data.BEASTS.get(k, {}).has("swims"))).map(func(k): return Realms.face(k)):
		faces.add_child(_stand(pic, 86))


## Which buildings these units train in.
func _schools(team: Array) -> String:
	if team.is_empty():
		return "No units left. Tap Edit to add some."
	var out: Array = []
	for u in team:
		var at: String = Data.BUILDINGS[Data.school_of(u.kind)].name
		if not at in out:
			out.append(at)
	return "Trains at: " + ", ".join(out)


func choose(id: String) -> void:
	all.chosen = id
	for k in cards:
		cards[k].get_node("Ring").visible = k == id
		cards[k].self_modulate = Color.WHITE if k == id else Color(0.82, 0.82, 0.86)
	start_button.disabled = id != FREE and not Realms.ALL.has(id) and Factions.roster(_chosen(), main.library).is_empty()


func _chosen() -> Dictionary:
	if Realms.ALL.has(all.chosen):
		return {"id": all.chosen, "realm": all.chosen, "name": Realms.ALL[all.chosen].name, "colour": Realms.ALL[all.chosen].colour}
	for f in all.factions:
		if f.id == all.chosen:
			return f
	return {}


func start() -> void:
	Factions.store(all)
	main.begin(_chosen(), all.level, all.rivals, all.water)


# --- building ------------------------------------------------------------

func edit(f: Dictionary) -> void:
	editing = f.duplicate(true)
	_edit_page()


func _edit_page() -> void:
	var col := _fresh()
	editing.units = editing.units.filter(func(id): return main.library.has(id))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)
	name_field = LineEdit.new()
	name_field.placeholder_text = "Faction name"
	name_field.text = editing.name
	name_field.max_length = Factions.NAME_LENGTH
	name_field.custom_minimum_size = Vector2(330, 58)
	name_field.add_theme_font_size_override("font_size", 22)
	for state in ["normal", "focus"]:
		var box: StyleBoxFlat = main.hud._box(Color("23262d"), Color("e0b96a") if state == "focus" else Color("565d6b"))
		box.set_content_margin_all(12)
		name_field.add_theme_stylebox_override(state, box)
	name_field.text_changed.connect(func(t): editing.name = t)
	name_field.text_submitted.connect(func(_t): name_field.release_focus())
	top.add_child(name_field)
	colour_buttons = []
	for i in Factions.COLOURS.size():
		var b := _button("", func(): _paint(i), 58)
		b.custom_minimum_size.y = 58
		top.add_child(b)
		colour_buttons.append(b)
	_gap(top)
	count_label = _label("", 22, GOLD)
	top.add_child(count_label)
	unit_tiles = {}
	var ids: Array = main.library.keys()
	ids.sort_custom(func(a, b): return main.library[a].name.naturalnocasecmp_to(main.library[b].name) < 0)
	if ids.is_empty():
		var hint := _label("You have no saved units yet. Tap Your units to make one.", 20, Color.WHITE)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list(col, hint)
	else:
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 10)
		for id in ids:
			_unit(flow, id)
		_list(col, flow)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	row.add_child(_button("Cancel", cancel, 150))
	delete_button = _button("Delete", delete, 190)
	delete_button.visible = all.factions.any(func(f): return f.id == editing.id)
	row.add_child(delete_button)
	row.add_child(_button("Your units", func(): main.open_workshop(), 180))
	_gap(row)
	var done := _button("Save faction", save, 260)
	done.add_theme_font_size_override("font_size", 24)
	row.add_child(done)
	start_button = done
	_paint(editing.colour)
	_count()


func _unit(parent: Control, id: String) -> void:
	var u: Dictionary = main.library[id]
	var b := _button("", toggle.bind(id), 142)
	b.custom_minimum_size.y = 188
	b.mouse_filter = MOUSE_FILTER_PASS
	parent.add_child(b)
	unit_tiles[id] = b
	var pic: TextureRect = main.hud._picture(u.portrait, 96)
	b.add_child(pic)
	pic.position = Vector2(23, 6)
	pic.size = Vector2(96, 96)
	var about := "%s  Lv %d" % [Data.CLASSES[u.kind].name, u.max_level]
	var lines := [[u.name, 15, Color.WHITE], [about, 13, Color("b9bdc6")], [Perks.title(u.special), 13, GOLD]]
	for i in lines.size():
		var l := _label(lines[i][0], lines[i][1], lines[i][2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		b.add_child(l)
		l.position = Vector2(4, 106 + i * 25)
		l.size = Vector2(134, 24)


func toggle(id: String) -> void:
	if id in editing.units:
		editing.units.erase(id)
	elif editing.units.size() < Factions.MOST:
		editing.units.append(id)
	_count()


func _count() -> void:
	count_label.text = "%d of %d units" % [editing.units.size(), Factions.MOST]
	start_button.disabled = editing.units.is_empty()
	for id in unit_tiles:
		var on: bool = id in editing.units
		var box: StyleBoxFlat = main.hud._box(Color("3d3524") if on else Color("23262d"), Color("ffca65") if on else Color("454b57"))
		if on:
			box.set_border_width_all(4)
		unit_tiles[id].add_theme_stylebox_override("normal", box)
		unit_tiles[id].add_theme_stylebox_override("hover", box)
		unit_tiles[id].modulate.a = 0.45 if not on and editing.units.size() >= Factions.MOST else 1.0


func _paint(colour: int) -> void:
	editing.colour = colour
	for i in colour_buttons.size():
		var box: StyleBoxFlat = main.hud._box(Factions.COLOURS[i], Color.WHITE if i == colour else Color("14161b"))
		box.set_border_width_all(5 if i == colour else 2)
		for state in ["normal", "hover", "pressed"]:
			colour_buttons[i].add_theme_stylebox_override(state, box)


func save() -> void:
	editing.name = editing.name.strip_edges()
	if editing.name == "":
		editing.name = "Faction %d" % (all.factions.size() + 1)
	var i: int = all.factions.find_custom(func(f): return f.id == editing.id)
	if i < 0:
		all.factions.append(editing)
	else:
		all.factions[i] = editing
	all.chosen = editing.id
	if not Factions.store(all):
		count_label.text = "Could not save"
		return
	cancel()


func cancel() -> void:
	editing = {}
	_choose_page()


func delete() -> void:
	if delete_button.text == "Delete":
		delete_button.text = "Tap again to delete"
		return
	all.factions = all.factions.filter(func(f): return f.id != editing.id)
	Factions.store(all)
	cancel()


## Android's back button. False when there is nothing left to go back to.
func back() -> bool:
	if editing.is_empty():
		return false
	cancel()
	return true
