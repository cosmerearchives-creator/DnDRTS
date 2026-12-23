extends Control
## The unit builder from the Character Creator. The game opens it from the Recruit page; see scripts/workshop.gd.

signal closed                 # back to the game
signal saved(record)          # a unit was saved for the game
signal removed(id)            # a unit was deleted from the library

const Heroes = preload("res://creator/core/heroes.gd")
const Storage = preload("res://creator/core/storage.gd")
const BUILDER := "Unit Builder"
const LIBRARY := "Your Units"
const GOLD := Color("e6c487")
const INK := Color("f4efe6")
const MUTED := Color("b1c1d5")
var storage = Storage.new()
var pack := Storage.read("res://creator/content/units.json")
var creator
var page := LIBRARY
var box := VBoxContainer.new()
var scroll := ScrollContainer.new()
var writable := false

func _ready():
	writable = storage.prepare() == OK
	add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var center := CenterContainer.new()
	center.size_flags_horizontal = SIZE_EXPAND_FILL
	center.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(center)
	center.add_child(box)
	box.add_theme_constant_override("separation", 12)
	resized.connect(layout)
	layout()
	show_page(LIBRARY)

## Back to the game.
func close():
	if creator:
		creator.keep()
	closed.emit()

func layout():
	# Let go of the old width first, or the page cannot get narrower when the phone turns.
	box.custom_minimum_size.x = 0
	var inset := Vector2(22, 26)
	if OS.get_name() == "Android":
		var safe := DisplayServer.get_display_safe_area()
		var screen := DisplayServer.screen_get_size()
		if safe.has_area():
			inset += Vector2(safe.position.max(screen - safe.end)) * size / Vector2(screen)
	if creator and creator.banner.visible:
		inset -= Vector2(14,18)
		creator.banner.arrange(inset,size - inset*2,scroll)
	else:
		scroll.position = inset
		scroll.size = size - inset * 2
	box.custom_minimum_size.x = minf(430, scroll.size.x - 10)
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("090a10"))

func label(value: String, font_size := 17, color := MUTED):
	var line := Label.new()
	line.text = value
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", font_size)
	line.add_theme_color_override("font_color", color)
	box.add_child(line)

func action(title: String, destination, primary := false):
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 58
	button.add_theme_font_size_override("font_size", 19)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(9)
		style.set_border_width_all(1)
		style.border_color = GOLD if primary or state != "normal" else Color("47596d")
		style.bg_color = GOLD if primary else Color("192639")
		if state == "pressed":
			style.bg_color = style.bg_color.darkened(0.18)
		button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_" + ("color" if state == "normal" else state + "_color"), Color("101929") if primary else INK)
	button.pressed.connect(destination if destination is Callable else show_page.bind(destination))
	box.add_child(button)
	return button

func show_page(destination: String):
	box.add_theme_constant_override("separation",12)
	if destination == LIBRARY and creator:
		creator.keep()
	page = destination
	queue_redraw()
	for node in box.get_children():
		box.remove_child(node)
		node.queue_free()
	scroll.scroll_vertical = 0
	if page == BUILDER:
		if not creator:
			creator = preload("res://creator/ui/creator.gd").new(self,pack)
		creator.draw_page()
		return
	if creator:
		creator.banner.hide()
	layout()
	label(page, 31, GOLD)
	if not writable:
		label("Local storage is unavailable.", 16, GOLD)
	if page == LIBRARY:
		if writable:
			box.add_child(preload("res://creator/ui/library.gd").new(self))
		action("Back to the Game", close, true)

func _notification(what):
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if page == BUILDER and creator.expanded:
			creator.toggle()
		elif page == LIBRARY:
			close()
		else:
			show_page(LIBRARY)


func open_draft(record):
	if creator:
		creator.keep()
		creator.banner.queue_free()
		creator = null
	show_page(BUILDER)
	var rules = Heroes.restore(record,pack) if record else null
	if rules and creator:
		creator.draft_id = record.id
		creator.rules = rules
		creator.c = rules.c
		creator.saved_status = record.get("status","draft")
		creator.last_saved = creator.c.duplicate(true) if FileAccess.file_exists(storage.root.path_join("characters").path_join(record.id+".json")) else {}
		creator.go("sheet")
