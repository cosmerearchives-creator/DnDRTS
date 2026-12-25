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

var main
var all := {}
var editing := {}            # the faction on the workbench, empty on the first page
var page := MarginContainer.new()
var levels := {}            # how well the warchief and the rivals play -> its button
var rivals: Array = []      # how many rivals there are -> its button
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
	var back := ColorRect.new()
	back.color = Color("14161b")
	back.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(back)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var inset: Vector2 = main.hud._insets()
	page.add_theme_constant_override("margin_left", int(24 + inset.x))
	page.add_theme_constant_override("margin_right", int(24 + inset.y))
	page.add_theme_constant_override("margin_top", 16)
	page.add_theme_constant_override("margin_bottom", 16)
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
	col.add_theme_constant_override("separation", 12)
	page.add_child(col)
	return col


func _label(text: String, size_: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	main.hud._text(l, size_, color)
	return l


func _button(text: String, action: Callable, wide: float) -> Button:
	return main.hud._button(text, action, Vector2(wide, 64))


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
	var title := _label("Choose your faction", 32, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var how := HBoxContainer.new()
	how.add_theme_constant_override("separation", 10)
	col.add_child(how)
	_word(how, "Rivals")
	rivals = []
	for n in 3:
		rivals.append(_button(["None", "One", "Two"][n], set_rivals.bind(n), 84))
		how.add_child(rivals[n])
	_word(how, "  Skill")
	levels = {}
	for id in Rival.LEVELS:
		levels[id] = _button(Rival.LEVELS[id].name, set_level.bind(id), 104)
		how.add_child(levels[id])
	level_about = _label("", 16, Color("b9bec8"))
	level_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	level_about.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level_about.size_flags_horizontal = SIZE_EXPAND_FILL
	level_about.size_flags_vertical = SIZE_FILL
	how.add_child(level_about)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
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
	start_button = _button("Start", start, 260)
	start_button.add_theme_font_size_override("font_size", 24)
	row.add_child(start_button)
	if not all.factions.any(func(f): return f.id == all.chosen):
		if not Realms.ALL.has(all.chosen) and all.chosen != FREE:
			all.chosen = Realms.ALL.keys()[0]
	choose(all.chosen)
	set_level(all.level)
	set_rivals(all.rivals)
	_show_chosen()


## Brings the chosen one into view, once everything has its place.
func _show_chosen() -> void:
	for i in 2:
		await get_tree().process_frame
	if is_instance_valid(list) and is_instance_valid(cards.get(all.chosen)) and list.is_ancestor_of(cards[all.chosen]):
		list.ensure_control_visible(cards[all.chosen])


func _word(row: HBoxContainer, text: String) -> void:
	var l := _label(text, 20, Color("e8d3a2"))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = SIZE_FILL
	row.add_child(l)


## How many others play for themselves besides the warchief. It is kept for the next match.
func set_rivals(n: int) -> void:
	all.rivals = n
	for i in rivals.size():
		_mark(rivals[i], i == n)
	_tell()


## What the choices above mean.
func _tell() -> void:
	level_about.text = (["Destroy the warchief. ", "Outlast your rival. The warchief sits in the middle with his hoard. ", "Outlast both rivals. The warchief sits in the middle with his hoard. "][all.rivals]) + Rival.LEVELS[all.level].about


func _mark(b: Button, on: bool) -> void:
	var box: StyleBoxFlat = main.hud._box(Color("3d3524") if on else Color("23262d"), Color("e0b96a") if on else Color("454b57"))
	b.add_theme_stylebox_override("normal", box)
	b.add_theme_stylebox_override("hover", box)


## How well the warchief and the rivals play. It is kept for the next match.
func set_level(id: String) -> void:
	all.level = id
	for k in levels:
		_mark(levels[k], k == id)
	_tell()


func _card(parent: Control, f: Dictionary) -> void:
	var id: String = f.get("id", FREE)
	var b := _button("", choose.bind(id), 0)
	b.custom_minimum_size.y = 112
	b.mouse_filter = MOUSE_FILTER_PASS
	parent.add_child(b)
	cards[id] = b
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	b.add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	var stripe := ColorRect.new()
	stripe.color = Factions.COLOURS[f.get("colour", 0)]
	stripe.custom_minimum_size.x = 14
	stripe.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(stripe)
	var words := VBoxContainer.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.custom_minimum_size.x = 330
	row.add_child(words)
	if f.is_empty():
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		words.add_child(_label("Free play", 22, Color.WHITE))
		words.add_child(_label("All 12 classes and every unit you saved", 15, Color("b9bdc6")))
		return
	var name_label := _label(f.name, 22, Color.WHITE)
	name_label.clip_text = true
	words.add_child(name_label)
	var team: Array = Factions.roster(f, main.library).values()
	var needs := _label(_schools(team), 14, Color("b9bdc6"))
	needs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(needs)
	var faces := HBoxContainer.new()
	faces.mouse_filter = MOUSE_FILTER_IGNORE
	faces.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(faces)
	for u in team:
		faces.add_child(main.hud._picture(u.portrait, 76))
	var change := _button("Edit", func(): edit(f), 100)
	change.mouse_filter = MOUSE_FILTER_PASS
	row.add_child(change)


func _realm_card(parent: Control, id: String) -> void:
	var realm: Dictionary = Realms.ALL[id]
	var b := _button("", choose.bind(id), 0)
	b.custom_minimum_size.y = 101   # four of them fit on a phone
	b.mouse_filter = MOUSE_FILTER_PASS
	parent.add_child(b)
	cards[id] = b
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	b.add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	var stripe := ColorRect.new()
	stripe.color = Factions.COLOURS[realm.colour]
	stripe.custom_minimum_size.x = 14
	stripe.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(stripe)
	var words := VBoxContainer.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.custom_minimum_size.x = 380
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(words)
	for line in [[realm.name, 23, GOLD], [realm.about, 15, Color.WHITE], [realm.twist, 13, Color("b9bdc6")]]:
		var l := _label(line[0], line[1], line[2])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(l)
	words.add_theme_constant_override("separation", 0)
	for pic in [Realms.building(realm.last)] + realm.get("shows", realm.menu.monstrous).map(func(k): return Realms.face(k)):
		var p: TextureRect = main.hud._picture(pic, 80)
		p.custom_minimum_size.x = 84
		row.add_child(p)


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
		cards[k].add_theme_stylebox_override("normal", main.hud._box(Color("3d3524") if k == id else Color("23262d"), Color("e0b96a") if k == id else Color("454b57")))
		cards[k].add_theme_stylebox_override("hover", cards[k].get_theme_stylebox("normal"))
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
	main.begin(_chosen(), all.level, all.rivals)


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
