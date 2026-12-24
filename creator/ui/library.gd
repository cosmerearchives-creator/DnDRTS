extends ScrollContainer
## Every unit you made. Tap one to change it.

const Heroes = preload("res://creator/core/heroes.gd")
const Style = preload("res://creator/ui/style.gd")
const Avatar = preload("res://creator/ui/avatar.gd")
const Perks = preload("res://scripts/perks.gd")
var host
var grid := GridContainer.new()

func _init(view):
	host = view
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_deadzone = 12
	size_flags_vertical = SIZE_EXPAND_FILL
	grid.columns = 3
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	add_child(grid)
	reload()

func reload():
	Style.clear(grid)
	var records = host.storage.records()
	records.sort_custom(func(a,b): return int(a.get("modified",0)) > int(b.get("modified",0)))
	for record in records:
		_card(record)
	if records.is_empty():
		Style.label(grid,"No units yet. Tap New or Random to make one.",20).size_flags_horizontal = SIZE_EXPAND_FILL

func _card(record):
	var rules = Heroes.restore(record,host.pack)
	var column := Style.row(grid,4,true)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	var b := Style.button(column,"",host.open_unit.bind(record),0,128)
	b.set_meta("id",record.get("id",""))
	var line := Style.lined(b,false)
	if rules:
		var face := Avatar.new()
		face.bust = true
		face.custom_minimum_size.x = 104
		line.add_child(face)
		face.apply(rules.c)
	b.disabled = rules==null
	b.add_theme_stylebox_override("disabled",Style.box())
	var words := Style.row(line,2,true)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := Style.label(words,str(record.get("name","Unnamed unit")),18,Style.INK,true)
	title.max_lines_visible = 2
	if not rules:
		Style.label(words,"This version cannot open it.",15,Style.MUTED)
		return
	Style.label(words,"%s %s\n%s" % [rules.items[rules.c.race].name,rules.items[rules.c["class"]].name,Perks.title(rules.c.specialty)],15,Style.GOLD)
	if record.get("status")!="complete":
		Style.label(words,"Not saved to the game yet",14,Style.MUTED)
	elif not record.choices.get("gear") is Dictionary:
		Style.label(words,"Older unit: open and save to update",14,Style.MUTED)
	var tools := Style.row(column,6)
	Style.button(tools,"Copy",copy.bind(record),0,46,15)
	var remove := Style.button(tools,"Delete",func(): pass,0,46,15)
	remove.pressed.connect(func():
		if remove.text=="Delete":
			remove.text = "Tap again to delete"
		else:
			remove_record.call_deferred(record))

func copy(record):
	var data = record.duplicate(true)
	data.id = Heroes.new_id()
	data.name = str(record.name).left(33) + " copy"
	data.choices.name = data.name
	data.status = "draft"
	data.modified = int(Time.get_unix_time_from_system())
	host.say("%s is ready to change." % data.name if host.storage.save_record(data)==OK else "Could not save the copy.")
	reload.call_deferred()

func remove_record(record):
	if host.storage.remove_record(record.id)!=OK:
		host.say("Could not delete this unit.")
		return
	host.removed.emit(record.id)
	host.say("Deleted.")
	reload()
