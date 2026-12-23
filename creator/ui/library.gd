extends VBoxContainer

const Heroes = preload("res://creator/core/heroes.gd")
var host
var pack
var search = LineEdit.new()
var filter = OptionButton.new()
var list = VBoxContainer.new()
var message = Label.new()
var cards := []
var transfer = VBoxContainer.new()

func _init(view):
	host = view
	pack = host.catalog.packs.get("srd.2014",{})
	add_theme_constant_override("separation",9)
	var row = HBoxContainer.new()
	add_child(row)
	search.placeholder_text = "Search"
	search.add_theme_constant_override("minimum_character_width",6)
	search.custom_minimum_size.y = 48
	search.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(search)
	search.add_theme_font_size_override("font_size",15)
	for value in ["All","Drafts","Complete"]:
		filter.add_item(value)
	filter.fit_to_longest_item = false
	filter.custom_minimum_size.x = 115
	filter.add_theme_font_size_override("font_size",14)
	filter.select(0)
	row.add_child(filter)
	search.text_changed.connect(func(_text): apply_filter())
	filter.item_selected.connect(func(_i): apply_filter())
	var actions = HBoxContainer.new()
	add_child(actions)
	button(actions,"New",request_open.bind({}))
	button(actions,"Random",generate)
	button(actions,"Import",paste)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_color_override("font_color",host.GOLD)
	add_child(message)
	add_child(transfer)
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
		var valid = rules != null and (record.get("mode")=="rts")==host.unit_mode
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
		title.text = str(record.get("name","Unnamed draft"))
		title.add_theme_color_override("font_color",host.INK)
		title.add_theme_font_size_override("font_size",20)
		var status = "complete" if record.get("status") == "complete" else "draft"
		var terms = title.text
		if valid:
			var row = HBoxContainer.new()
			column.add_child(row)
			var c = record.choices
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
			caption.text = "%s  ·  Level %d\n%s  ·  %s" % [status.capitalize(),c.level,rules.items[c.race].name,rules.items[c["class"]].name]
			if rules.unit:
				var attack = rules.unit.current(c)
				if attack:
					caption.text += "\nAttack · " + rules.unit.attacks[attack].name
			terms += " " + caption.text + " " + rules.items[c.background].name
			text.add_child(caption)
			var actions = HBoxContainer.new()
			column.add_child(actions)
			button(actions,"Open draft" if status=="draft" else "Open",request_open.bind(record))
			button(actions,"Manage",manage.bind(column,record))
			if host.unit_mode:
				button(actions,"Recruit",func():
					host.recruit.emit(record)
					message.text = record.name + " is on the Recruit page.")
		else:
			column.add_child(title)
			title.text += "\nMissing content or unsupported format"
			if record.has("choices"):
				button(column,"Copy original JSON",copy.bind(JSON.stringify(record,"\t")))
		cards.append({"panel":panel,"terms":terms.to_lower(),"status":status})
	apply_filter()

func apply_filter():
	var shown = 0
	var query = search.text.strip_edges().to_lower()
	for card in cards:
		card.panel.visible = (filter.selected==0 or card.status == ["","draft","complete"][filter.selected]) and (query.is_empty() or card.terms.contains(query))
		if card.panel.visible:
			shown += 1
	var noun = "unit" if host.unit_mode else "character"
	message.text = "%d %s%s" % [shown,noun,"" if shown==1 else "s"]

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
	button(menus,"Export JSON",export.bind(record,false))
	if host.unit_mode:
		button(menus,"Export RTS bundle (ZIP)",export_rts.bind(record))
	button(menus,"Printable sheet",export.bind(record,true))
	host.scroll.call_deferred("ensure_control_visible",menus)

func confirm(question,callback):
	var dialog = ConfirmationDialog.new()
	add_child(dialog)
	dialog.title = host.library()
	dialog.dialog_text = question.left(90)
	dialog.confirmed.connect(callback)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func request_open(record):
	var active = host.creator
	if active and active.c != active.last_saved:
		confirm("Discard unsaved edits and continue?",host.open_draft.bind(record))
	else:
		host.open_draft(record)

func generate():
	if pack.is_empty():
		message.text = "Ruleset unavailable."
		return
	var rules = Heroes.Rules.new(pack,host.unit_mode)
	Heroes.roll(rules,"all")
	request_open(Heroes.make(rules,Heroes.new_id(),"draft"))

func duplicate_record(record):
	var data = record.duplicate(true)
	data.id = Heroes.new_id()
	data.name = str(record.name).left(110) + " · Copy"
	data.choices.name = data.name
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
	if host.unit_mode:
		host.removed.emit(record.id)
	reload()
	message.text = "Removed from the library."

func store(data):
	if host.storage.save_record(data) != OK:
		message.text = "Could not save record."
		return
	filter.select(0)
	search.clear()
	clear_nodes(transfer)
	reload()
	message.text = "Saved " + data.name

func paste():
	clear_nodes(transfer)
	var input = TextEdit.new()
	input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	input.placeholder_text = "Paste unit JSON here" if host.unit_mode else "Paste character JSON here"
	input.custom_minimum_size.y = 145
	transfer.add_child(input)
	var row = HBoxContainer.new()
	transfer.add_child(row)
	button(row,"Import copy",func(): import_text(input.text))
	button(row,"From file",file_dialog.bind(false,"json","",func(path):
		var file = FileAccess.open(path,FileAccess.READ)
		if not file or file.get_length() > 300000:
			message.text = "Unreadable or oversized file."
			return
		import_text(file.get_as_text())))
	button(row,"Cancel",clear_nodes.bind(transfer))

func import_text(raw):
	var data = Heroes.decode(raw,pack) if not pack.is_empty() else {}
	if data.is_empty() or (data.get("mode")=="rts")!=host.unit_mode:
		message.text = "Invalid record for " + host.library() + "."
	else:
		store(data)

func copy(value):
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(value)
		message.text = "Copied to clipboard."
	else:
		message.text = "Clipboard unavailable."

func export_rts(record):
	var Exporter = preload("res://creator/core/rts_export.gd")
	var metadata = Exporter.package(record,pack)
	if metadata.is_empty():
		message.text = "This unit cannot be exported."
		return
	clear_nodes(transfer)
	message.text = "RTS bundle includes unit.json, character.png and portrait.png (2D art, not 3D)."
	var row = HBoxContainer.new()
	transfer.add_child(row)
	button(row,"Save RTS ZIP",file_dialog.bind(true,"zip",record.id+".zip",func(path):
		if not path.to_lower().ends_with(".zip"):
			message.text = "Choose a .zip filename."
			return
		message.text = "Rendering unit artwork..."
		var character_png = await Exporter.render(record.choices,Exporter.MODEL_SIZE,false)
		var portrait_png = await Exporter.render(record.choices,Exporter.PORTRAIT_SIZE,true)
		var err = Exporter.write_zip(path,metadata,character_png,portrait_png)
		message.text = "Saved RTS bundle to " + path if err==OK else "RTS export failed (error %d)." % err))
	button(row,"Close",clear_nodes.bind(transfer))
	host.scroll.scroll_vertical = 0

func export(record,printable):
	clear_nodes(transfer)
	var rules = Heroes.restore(record,pack)
	var ext = "html" if printable else "json"
	var raw = Heroes.printable(rules,true) if printable else JSON.stringify(record,"\t")
	var row = HBoxContainer.new()
	transfer.add_child(row)
	button(row,"Save " + ext.to_upper(),file_dialog.bind(true,ext,record.id+"."+ext,func(path):
		if not path.to_lower().ends_with("." + ext):
			message.text = "Choose a filename ending in ." + ext
			return
		var file = FileAccess.open(path,FileAccess.WRITE)
		if file and file.store_string(raw):
			file.close()
			message.text = "Saved to " + path
		else:
			message.text = "Cannot write there. Choose another folder or copy instead."))
	button(row,"Copy text" if printable else "Copy JSON",copy.bind(Heroes.printable(rules,false) if printable else raw))
	button(row,"Close",clear_nodes.bind(transfer))
	message.text = "Open the HTML in a browser to print." if printable else "Export " + record.name
	host.scroll.scroll_vertical = 0

func file_dialog(saving,ext,filename,callback):
	var dialog = FileDialog.new()
	add_child(dialog)
	dialog.use_native_dialog = true
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE
	dialog.filters = PackedStringArray(["*." + ext + " ; " + ext.to_upper()])
	dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	dialog.current_file = filename
	dialog.file_selected.connect(callback)
	dialog.file_selected.connect(func(_path):dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.92)
