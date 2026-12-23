extends Control
## The unit builder: your units on one page, making one on the other. The game opens it; see scripts/workshop.gd.

signal closed                 # back to the game
signal saved(record)          # a unit was saved for the game
signal removed(id)            # a unit was deleted

const Heroes = preload("res://creator/core/heroes.gd")
const Storage = preload("res://creator/core/storage.gd")
const Style = preload("res://creator/ui/style.gd")
var storage = Storage.new()
var pack := Storage.read("res://creator/content/units.json")
var frame := MarginContainer.new()
var top: BoxContainer
var body: BoxContainer
var title: Label
var library                   # the page with every unit, or null
var builder                   # the page that makes one, or null

func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color("090a10")
	back.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(back)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(frame)
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_margins)
	_margins()
	var column := Style.row(frame,10,true)
	top = Style.row(column,8)
	body = Style.row(column,0,true)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	show_library("" if storage.prepare()==OK else "Local storage is unavailable.")

func _margins():
	var side := Vector2(18,18)
	if OS.get_name()=="Android":
		var safe := DisplayServer.get_display_safe_area()
		var screen := DisplayServer.screen_get_size()
		if safe.has_area():
			side += Vector2(maxf(0,safe.position.x),maxf(0,screen.x-safe.end.x))*size.x/screen.x
	frame.add_theme_constant_override("margin_left",int(side.x))
	frame.add_theme_constant_override("margin_right",int(side.y))
	frame.add_theme_constant_override("margin_top",12)
	frame.add_theme_constant_override("margin_bottom",12)

func _fresh():
	library = null
	builder = null
	Style.clear(top)
	Style.clear(body)

func _heading(text: String):
	title = Style.label(top,text,24,Style.GOLD,true)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func say(text: String):
	title.text = text

func show_library(message := ""):
	_fresh()
	Style.button(top,"Back to the game",close,190)
	_heading(message if message else "Your units")
	Style.button(top,"Random",random,130)
	Style.paint(Style.button(top,"New",open_unit.bind({}),130),true)
	library = preload("res://creator/ui/library.gd").new(self)
	body.add_child(library)

## A saved unit, or a new one for an empty record.
func open_unit(record: Dictionary):
	var rules = Heroes.restore(record,pack) if record else Heroes.Rules.new(pack)
	if rules:
		_build(rules,record.get("id",Heroes.new_id()),record.get("status","new"))

func random():
	if builder and builder.status=="draft":
		keep()
	var rules = Heroes.Rules.new(pack)
	rules.roll()
	rules.c.name = Heroes.roll_name()
	_build(rules,Heroes.new_id(),"new")
	builder.last_saved = {}   # worth keeping even when nothing is changed

func _build(rules, id: String, status: String):
	_fresh()
	Style.button(top,"Your units",leave,140)
	_heading("Unit builder")
	# Only for new ones: there is no way back from it.
	if status!="complete":
		Style.button(top,"Random",random,130)
	Style.paint(Style.button(top,"Save unit",save,150),true)
	builder = preload("res://creator/ui/builder.gd").new(self,rules,id,status)
	body.add_child(builder)

func _store(status: String) -> bool:
	var record = Heroes.make(builder.rules,builder.id,status)
	if storage.save_record(record)!=OK:
		return false
	builder.last_saved = builder.c.duplicate(true)
	if status=="complete":
		saved.emit(record)
	return true

func save():
	if _store("complete"):
		show_library("%s is saved" % builder.rules.title())
	else:
		say("Could not save")

## On leaving: a saved unit takes the changes, a new one waits among your units.
func keep():
	if builder and builder.c!=builder.last_saved:
		_store("complete" if builder.status=="complete" else "draft")

func leave():
	keep()
	show_library()

func close():
	keep()
	closed.emit()

func _notification(what):
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if builder:
			leave()
		else:
			close()
