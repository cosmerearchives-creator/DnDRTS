extends VBoxContainer

const ART = preload("res://creator/ui/choices.svg")
const ARRAY = preload("res://creator/core/rules.gd").SCORES
const NAMES = ["Strength","Dexterity","Constitution","Intelligence","Wisdom","Charisma"]
var rules
var frame
var c: Dictionary
var stage: String
var score_index := 0
var tiles := []
var controls := []
var info := Label.new()
var grid := GridContainer.new()
var bar := HBoxContainer.new()
var entries := []
var count := 0
var compact := false

func _init(controller):
	rules = controller.rules
	frame = controller.banner
	c = controller.c
	stage = controller.stage
	compact = controller.host.scroll.size.y < 292
	add_theme_constant_override("separation",3 if compact else 6)
	bar.add_theme_constant_override("separation",5)
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",3 if compact else 6)
	add_child(bar)
	add_child(grid)
	add_child(info)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.custom_minimum_size.y = 56 if compact else 80
	info.add_theme_font_size_override("font_size",13 if compact else 14)
	info.add_theme_constant_override("line_spacing",0)
	info.add_theme_color_override("font_color",frame.GOLD)
	if stage=="scores":
		control("−",step_score.bind(-1),48)
		control("+",step_score.bind(1),48)
		control("Randomize",reset_scores.bind(true))
		control("Reset",reset_scores.bind(false))
	else:
		bar.hide()
	entries = rules.pack.attributes if stage=="scores" else rules.options(stage,c)
	count = entries.size()
	grid.columns = 2 if count in [2,4] else 3
	var heights = {"scores":[56,72],"specialty":[108,190],"gear":[98,116]}
	for i in count:
		var b := Button.new()
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = heights[stage][0 if compact else 1]
		b.pressed.connect(choose.bind(i))
		b.draw.connect(paint.bind(b,i))
		grid.add_child(b)
		tiles.append(b)
	refresh()

func control(title,callback,width := 0):
	var b := Button.new()
	b.text = title
	frame.decorate(b,false,20 if width else 15)
	b.custom_minimum_size = Vector2(width,48)
	if not width:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.pressed.connect(callback)
	bar.add_child(b)
	controls.append(b)

func step_score(direction):
	var current = c.scores[score_index]
	var next = ARRAY.find(current) + direction
	if next < 0 or next >= ARRAY.size():
		return
	var other = c.scores.find(ARRAY[next])
	c.scores[other] = current
	c.scores[score_index] = ARRAY[next]
	refresh("Swapped with " + entries[other] + ". ")

func reset_scores(randomize_scores):
	c.scores = ARRAY.duplicate()
	c.scores.reverse()
	if randomize_scores:
		c.scores.shuffle()
	refresh()

func choose(i):
	if stage=="scores":
		score_index = i
	else:
		c[stage] = entries[i].id
	refresh()

func refresh(message := ""):
	var result = rules.calculate(c)
	frame.populate_stats(result)
	match stage:
		"scores":
			var key = entries[score_index]
			controls[0].disabled = c.scores[score_index] == ARRAY.front()
			controls[1].disabled = c.scores[score_index] == ARRAY.back()
			message += "%s is %d.\n− / + swaps it with the next score." % [NAMES[score_index],result.stats[key]]
		"specialty":
			var chosen = rules.specialty(c.specialty)
			message = chosen.name + "\n" + chosen.detail
		"gear":
			message = "Damage %d   ·   To hit %s   ·   Armor %d\n%s" % [result.shown.Damage,result.shown["To hit"],result.shown.AC,rules.items[c.gear].detail]
	info.text = message
	var font = info.get_theme_font("font")
	var width = maxf(300,frame.size.x - 18)
	for fs in ([13,12] if compact else [14,13,12]):
		info.add_theme_font_size_override("font_size",fs)
		if font.get_multiline_string_size(message,HORIZONTAL_ALIGNMENT_CENTER,width,fs).y <= info.custom_minimum_size.y:
			break
	for i in count:
		var selected: bool = i == score_index if stage=="scores" else c[stage] == entries[i].id
		frame.decorate(tiles[i],selected)
		tiles[i].set_meta("selected",selected)
		tiles[i].queue_redraw()

func paint(b,i):
	var item = entries[i]
	var w = b.size.x
	var mid = round(w/2)
	var title: String = item if stage=="scores" else item.name
	var subtitle := ""
	var painted := false
	match stage:
		"scores":
			title = "%s   %d" % [item,c.scores[i]]
			subtitle = "Base score"
			var radius = 9 if compact else 12
			b.draw_texture_rect_region(frame.ICONS,Rect2(mid-radius,3 if compact else 7,radius*2,radius*2),Rect2(i*48,0,48,48))
		"specialty":
			painted = frame.draw_path(b,item,Rect2(4,4,w-8,b.size.y-34))
		"gear":
			title = title.replace("Longsword & shield","Sword & shield")
			var radius = 23 if compact else 26
			var unit = ART.get_height()
			b.draw_texture_rect_region(ART,Rect2(mid-radius,12 if compact else 17,radius*2,radius*2),Rect2(int(item.icon)*unit,0,unit,unit))
	var font = b.get_theme_default_font()
	var fs := 15
	while fs > 11 and font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x > w-6:
		fs -= 1
	b.draw_string(font,Vector2(2,b.size.y-(23 if subtitle else (21 if stage=="gear" else 11))),title,HORIZONTAL_ALIGNMENT_CENTER,w-4,fs,frame.IVORY)
	if subtitle:
		b.draw_string(font,Vector2(2,b.size.y-6),subtitle,HORIZONTAL_ALIGNMENT_CENTER,w-4,12,frame.GOLD)
	if b.get_meta("selected",false):
		var p = Vector2(w-14,14)
		if painted:
			b.draw_circle(p,10,Color("20170c"))
		b.draw_polyline([p+Vector2(-5,0),p+Vector2(-2,3),p+Vector2(5,-4)],frame.GOLD,2,true)
