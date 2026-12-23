extends VBoxContainer

const Heroes = preload("res://creator/core/heroes.gd")
var host
var pack
var search = LineEdit.new()
var list = VBoxContainer.new()
var message = Label.new()
var cards := []

func _init(view):
	host = view
	pack = host.pack
	add_theme_constant_override("separation",9)
	var row = HBoxContainer.new()
	add_child(row)
	search.placeholder_text = "Search"
	search.add_theme_constant_override("minimum_character_width",6)
	search.custom_minimum_size.y = 48
	search.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(search)
	search.add_theme_font_size_override("font_size",15)
	search.text_changed.connect(func(_text): apply_filter())
	var actions = HBoxContainer.new()
	add_child(actions)
	button(actions,"New",host.open_draft.bind({}))
	button(actions,"Random",generate)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_color_override("font_color",host.GOLD)
	add_child(message)
	add_child(list)
	list.add_theme_constant_override("separation",12)
	reload()

func button(parent,title,callback):
	var b = Button.new()
	parent.add_child(b)
	b.text = title
	b.pressed.connect(callback)
	for state in ["normal","hover","pressed"]:
		var style = StyleBoxFlat.new()
		style.set_corner_radius_all(8)
		style.set_border_width_all(1)
		style.bg_color = Color("192639") if state == "normal" else Color("344863")
		style.border_color = Color("47596d")
		b.add_theme_stylebox_override(state,style)
	b.custom_minimum_size.y = 48
	b.clip_text = true
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",15)
	return b

func clear_nodes(parent):
	for item in parent.get_children():
		parent.remove_child(item)
		item.queue_free()

func reload():
	clear_nodes(list)
	cards.clear()
	var records = host.storage.records()
	records.sort_custom(func(a,b): return int(a.get("modified",0)) > int(b.get("modified",0)))
	for record in records:
		var rules = Heroes.restore(record,pack) if not pack.is_empty() else null
		var valid = rules != null
		var panel = PanelContainer.new()
		var style = StyleBoxFlat.new()
		style.set_corner_radius_all(9)
		style.set_border_width_all(1)
		style.set_content_margin_all(10)
		style.bg_color = Color("101a28")
		style.border_color = Color("795735")
		panel.add_theme_stylebox_override("panel",style)
		list.add_child(panel)
		var column = VBoxContainer.new()
		column.add_theme_constant_override("separation",8)
		panel.add_child(column)
		var title = Label.new()
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.text = str(record.get("name","Unnamed unit"))
		title.add_theme_color_override("font_color",host.INK)
		title.add_theme_font_size_override("font_size",20)
		var draft = record.get("status") != "complete"
		var terms = title.text
		if valid:
			var row = HBoxContainer.new()
			column.add_child(row)
			var c = rules.c
			var portrait = preload("res://creator/ui/avatar.gd").new()
			portrait.bust = true
			portrait.apply(c)
			portrait.custom_minimum_size = Vector2(76,76)
			row.add_child(portrait)
			var text = VBoxContainer.new()
			text.size_flags_horizontal = SIZE_EXPAND_FILL
			text.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_child(text)
			text.add_child(title)
			var caption = Label.new()
			caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			caption.add_theme_color_override("font_color",host.GOLD)
			caption.text = "%sLevel %d\n%s  ·  %s" % ["Draft  ·  " if draft else "",c.level,rules.items[c.race].name,rules.items[c["class"]].name]
			caption.text += "\n" + (rules.specialty(c.specialty).name if record.choices.has("specialty") else "Open and save to add a specialty")
			var attack = rules.unit.current(c)
			if attack:
				caption.text += "\nAttack · " + rules.unit.attacks[attack].name
			terms += " " + caption.text + " " + rules.items[c.background].name
			text.add_child(caption)
			var actions = HBoxContainer.new()
			column.add_child(actions)
			button(actions,"Open",host.open_draft.bind(record))
			button(actions,"Manage",manage.bind(column,record))
		else:
			column.add_child(title)
			title.text += "\nMissing content or unsupported format"
		cards.append({"panel":panel,"terms":terms.to_lower()})
	apply_filter()

func apply_filter():
	var shown = 0
	var query = search.text.strip_edges().to_lower()
	for card in cards:
		card.panel.visible = query.is_empty() or card.terms.contains(query)
		if card.panel.visible:
			shown += 1
	message.text = "%d unit%s" % [shown,"" if shown==1 else "s"]

func manage(column,record):
	if column.get_child_count() > 2:
		column.get_child(2).queue_free()
		return
	var menus = VBoxContainer.new()
	column.add_child(menus)
	var row = HBoxContainer.new()
	menus.add_child(row)
	button(row,"Duplicate",duplicate_record.bind(record))
	button(row,"Delete",confirm.bind("Delete " + record.name + " permanently?",remove_record.bind(record)))
	host.scroll.call_deferred("ensure_control_visible",menus)

func confirm(question,callback):
	var dialog = ConfirmationDialog.new()
	add_child(dialog)
	dialog.title = host.LIBRARY
	dialog.dialog_text = question.left(90)
	dialog.confirmed.connect(callback)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func generate():
	if pack.is_empty():
		message.text = "Ruleset unavailable."
		return
	var rules = Heroes.Rules.new(pack)
	rules.c.level = int(pack.max_level)
	Heroes.roll(rules,"all")
	host.open_draft(Heroes.make(rules,Heroes.new_id(),"draft"))

func duplicate_record(record):
	var data = record.duplicate(true)
	data.id = Heroes.new_id()
	data.name = str(record.name).left(110) + " · Copy"
	data.choices.name = data.name
	data.status = "draft"
	data.modified = int(Time.get_unix_time_from_system())
	store(data)

func remove_record(record):
	if host.storage.remove_record(record.id) != OK:
		message.text = "Could not delete this record."
		return
	if host.creator and host.creator.draft_id == record.id:
		host.creator.draft_id = Heroes.new_id()
		host.creator.saved_status = "draft"
		host.creator.last_saved = {}
	host.removed.emit(record.id)
	reload()
	message.text = "Removed from the library."

func store(data):
	if host.storage.save_record(data) != OK:
		message.text = "Could not save record."
		return
	search.clear()
	reload()
	message.text = "Saved " + data.name
