extends RefCounted
## The look of the unit builder: dark panels, gold edges, painted cards.

const GOLD := Color("f5d393")
const INK := Color("fff0d4")
const MUTED := Color("b8ab94")
const CARDS := {
	"race":[preload("res://creator/ui/races.png"),3,3],
	"class":[preload("res://creator/ui/classes.png"),4,3],
	"background":[preload("res://creator/ui/backgrounds.png"),3,2]
}
const STATS := preload("res://creator/ui/stat_icons.svg")
const GEAR := preload("res://creator/ui/choices.svg")
static var serif: SystemFont

static func box(active := false) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("452709") if active else Color("12131a")
	panel.border_color = Color("ffca65") if active else Color("795735")
	panel.set_border_width_all(3 if active else 1)
	panel.set_corner_radius_all(7)
	return panel

static func paint(b: Button, active := false):
	for state in ["normal","hover"]:
		b.add_theme_stylebox_override(state,box(active))
	b.add_theme_stylebox_override("pressed",box(true))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	b.add_theme_color_override("font_color",INK if active else GOLD)

static func button(parent: Control, text: String, fn: Callable, wide := 0.0, tall := 54.0, size := 17) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(wide,tall)
	if not wide:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # so a list can be scrolled by its buttons
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size",size)
	paint(b)
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

static func label(parent: Control, text: String, size := 16, color := INK, fancy := false) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	if fancy:
		if serif==null:
			serif = SystemFont.new()
			serif.font_names = ["Georgia","Noto Serif","Times New Roman","serif"]
		l.add_theme_font_override("font",serif)
	parent.add_child(l)
	return l

static func row(parent: Control, gap := 8, tall := false) -> BoxContainer:
	var r: BoxContainer = VBoxContainer.new() if tall else HBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation",gap)
	parent.add_child(r)
	return r

static func cell(sheet: Texture2D, across: int, down: int, slot: int) -> AtlasTexture:
	var size := sheet.get_size()/Vector2(across,down)
	var t := AtlasTexture.new()
	t.atlas = sheet
	t.region = Rect2(size*Vector2(slot%across,floori(float(slot)/across))+Vector2(3,3),size-Vector2(6,6))
	t.filter_clip = true
	return t

## The painting of a race, class, background or specialty.
static func art(kind: String, entry: Dictionary) -> Texture2D:
	if kind=="specialty":
		var last: bool = int(entry.sheet)==3
		return cell(load("res://creator/ui/paths_%d.png" % int(entry.sheet)),2 if last else 4,2 if last else 3,int(entry.portrait))
	return cell(CARDS[kind][0],CARDS[kind][1],CARDS[kind][2],int(entry.portrait))

static func icon(sheet: Texture2D, index: int) -> AtlasTexture:
	var side := sheet.get_height()
	var t := AtlasTexture.new()
	t.atlas = sheet
	t.region = Rect2(index*side,0,side,side)
	return t

static func picture(parent: Control, texture: Texture2D, size: Vector2, fill := true) -> TextureRect:
	var p := TextureRect.new()
	p.texture = texture
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if fill else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.clip_contents = true
	p.custom_minimum_size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

## Fills a button with a row or column of its own.
static func lined(b: Button, tall: bool, margin := 5) -> BoxContainer:
	var inside := row(b,2 if tall else 10,tall)
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,margin)
	return inside

static func clear(parent: Control):
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
