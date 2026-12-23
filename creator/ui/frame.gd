extends Control

const ART = preload("res://creator/ui/heroes.png")
const GOLD = Color("f5d393")
const IVORY = Color("fff0d4")
const SHORT = {"race":"Race","appearance":"Looks","background":"Origin","class":"Class","scores":"Scores","skills":"Skills","features":"Traits","attacks":"Attack","spells":"Spells","gear":"Gear","identity":"Story","sheet":"Review"}
const TITLES = {"race":"Select Your Race","class":"Select Your Class","background":"Select Your Background","gear":"Select Equipment"}
var owner_ui
var rail := ScrollContainer.new()
var steps := VBoxContainer.new()
var portrait := TextureRect.new()
var avatar = preload("res://creator/ui/avatar.gd").new()
var level_bar := HBoxContainer.new()
var level_label := Label.new()
var body_button := Button.new()
var styles := VBoxContainer.new()
const BODY_NAMES = {"practical_m":"Practical male","practical_f":"Practical female","fantasy_m":"Fantasy male","fantasy_f":"Fantasy female"}
var stats := Button.new()
var title := Label.new()
var arrows := []
var section := Label.new()
var back := Button.new()
var forward := Button.new()
var menu := Button.new()
var save := Button.new()
var selected: Button
var serif := SystemFont.new()

func style(active := false):
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("452709") if active else Color("0c0d13fa")
	panel.border_color = Color("ffca65") if active else Color("795735")
	panel.set_border_width_all(2 if active else 1)
	panel.set_corner_radius_all(6)
	if active:
		panel.shadow_color = Color("e59a353d")
		panel.shadow_size = 4
	return panel

func decorate(b: Button, active := false, font_size := 15):
	b.add_theme_stylebox_override("normal",style(active))
	b.add_theme_stylebox_override("hover",style(active))
	b.add_theme_stylebox_override("pressed",style(true))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	b.add_theme_color_override("font_color",IVORY if active else GOLD)
	b.add_theme_font_size_override("font_size",font_size)
	if font_size >= 14:
		b.add_theme_font_override("font",serif)

func _init(controller):
	owner_ui = controller
	serif.font_names = ["Georgia","Noto Serif","Times New Roman","serif"]
	mouse_filter = MOUSE_FILTER_IGNORE
	for node in [portrait,rail,stats,level_bar,title,section,menu,save,back,forward]:
		add_child(node)
	for direction in [-1,1]:
		var arrow = Button.new()
		arrow.text = "‹" if direction < 0 else "›"
		decorate(arrow,false,23)
		arrow.pressed.connect(controller.change_page.bind(direction))
		arrow.hide()
		arrows.append(arrow)
		add_child(arrow)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_SCALE
	portrait.add_child(avatar)
	avatar.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	portrait.add_child(body_button)
	body_button.text = "Body style  ▴"
	decorate(body_button,false,14)
	body_button.pressed.connect(toggle_styles)
	portrait.add_child(styles)
	styles.z_index = 5
	styles.hide()
	for id in BODY_NAMES:
		var option := Button.new()
		option.text = BODY_NAMES[id]
		option.custom_minimum_size.y = 48
		option.pressed.connect(change_fit.bind(id))
		styles.add_child(option)
	level_bar.add_theme_constant_override("separation",0)
	for delta in [-1,1]:
		var step := Button.new()
		step.text = "−" if delta<0 else "+"
		step.size_flags_horizontal = SIZE_EXPAND_FILL
		decorate(step,false,22)
		step.pressed.connect(adjust_level.bind(delta))
		level_bar.add_child(step)
		if delta<0:
			level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			level_label.custom_minimum_size.x = 34
			level_label.add_theme_font_size_override("font_size",13)
			level_label.add_theme_color_override("font_color",GOLD)
			level_bar.add_child(level_label)
	rail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	steps.size_flags_horizontal = SIZE_EXPAND_FILL
	rail.add_child(steps)
	for line in [title,section]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_theme_font_override("font",serif)
		line.add_theme_color_override("font_color",IVORY)
	title.text = controller.host.builder() if controller.rules.unit else "Character Creator"
	title.add_theme_font_size_override("font_size",23)
	section.add_theme_font_size_override("font_size",21)
	for b in [menu,save,back,stats]:
		decorate(b,false,16)
	decorate(forward,true,16)
	menu.text = "Menu"
	save.text = "Save"
	menu.pressed.connect(controller.host.show_page.bind("Home"))
	save.pressed.connect(controller.save)
	stats.pressed.connect(controller.toggle)
	back.pressed.connect(move.bind(-1))
	forward.pressed.connect(move.bind(1))

func adjust_level(delta):
	var ui = owner_ui
	ui.c.level = clampi(ui.c.level+delta,1,int(ui.rules.pack.max_level))
	if ui.stage=="features" and ui.host.box.get_child_count():
		var panel = ui.host.box.get_child(-1)
		if panel.get("tab") != null:
			ui.feature_tab = panel.tab
	ui.notice = ""
	ui.refresh(true)

func toggle_styles():
	styles.visible = not styles.visible
	body_button.text = "Close  ×" if styles.visible else "Body style  ▴"
	for option in styles.get_children():
		decorate(option,option.text==BODY_NAMES[avatar.look.fit],14)

func change_fit(id):
	var c = owner_ui.c
	var data = c.look.duplicate() if c.get("look") is Dictionary else {}
	if data.get("suit","") in avatar.GARMENT_FIT and avatar.GARMENT_FIT[data.suit]!=id:
		data.suit = "base"
	data.fit = id
	c.look = data
	avatar.apply(c)
	if styles.visible:
		toggle_styles()
	if owner_ui.stage=="appearance":
		owner_ui.host.box.get_child(-1).show_tab(owner_ui.look_tab)

func move(direction):
	var ui = owner_ui
	if ui.expanded:
		ui.toggle()
		return
	var stages = ui.rules.stages()
	var index = stages.find_custom(func(s): return s.id == ui.stage) + direction
	if index < 0:
		ui.host.show_page("Home")
	elif index >= stages.size():
		ui.save(true)
	else:
		ui.go(stages[index].id)

func draw_number(b,number):
	var center = Vector2(16,24)
	b.draw_circle(center,11,Color("100e11"))
	b.draw_arc(center,11,0,TAU,32,GOLD if b == selected else Color("946f42"),1.3,true)
	b.draw_string(serif,Vector2(4,29),str(number),HORIZONTAL_ALIGNMENT_CENTER,24,14,GOLD)

func art(race,job,face := false):
	var texture := AtlasTexture.new()
	texture.atlas = ART
	var p := Vector2(512 if job == "wizard" else 0,768 if race == "hill" else 0)
	texture.region = Rect2(p + Vector2(136,72 if race == "hill" else 4),Vector2(240,240)) if face else Rect2(p,Vector2(512,768))
	texture.filter_clip = true
	return texture

const TRAITS = preload("res://creator/ui/traits.svg")
const TRAIT_ICONS = ["eye","shield","heart","stone","star","book"]

func draw_trait(tile,icon):
	var center = Vector2(round(tile.size.x/2),19)
	tile.draw_circle(center,18,Color("241b15"))
	tile.draw_arc(center,18,0,TAU,48,Color("ad844b"),1.3,true)
	var index = TRAIT_ICONS.find(icon)
	if index >= 0:
		tile.draw_texture_rect_region(TRAITS,Rect2(center-Vector2(13,13),Vector2(26,26)),Rect2(index*64,0,64,64))

const ORIGINS = preload("res://creator/ui/origins.png")

const CARDS = {
	"race":[preload("res://creator/ui/races.png"),3,3],
	"class":[preload("res://creator/ui/classes.png"),4,3],
	"background":[preload("res://creator/ui/backgrounds.png"),3,2]
}

# Path atlases share the grid and class order of classes.png. Icons are used until a sheet exists.
var path_sheets := {}

func path_sheet(index: int):
	if not path_sheets.has(index):
		var file = "res://creator/ui/paths_%d.png" % index
		path_sheets[index] = load(file) if ResourceLoader.exists(file) else null
	return path_sheets[index]

func draw_path(tile: Button, entry, area: Rect2) -> bool:
	if not entry.has("portrait"):
		return false
	var sheet = path_sheet(int(entry.get("sheet",0)))
	if sheet == null:
		return false
	var columns = 2 if entry.sheet==3 else 4
	var cell = sheet.get_size()/(Vector2(2,2) if columns==2 else Vector2(4,3))
	var slot = int(entry.portrait)
	var crop = area.size*minf((cell.x-6)/area.size.x,(cell.y-6)/area.size.y)
	tile.draw_texture_rect_region(sheet,area,Rect2(cell*Vector2(slot%columns,floori(float(slot)/columns))+Vector2((cell.x-crop.x)*0.5,3),crop))
	return true

func draw_card(card: Button, entry):
	var c = owner_ui.c
	var w := card.size.x
	var h := card.size.y
	var area := Rect2(4,4,w-8,h-36)
	var atlas = CARDS[entry.kind]
	var slot = int(entry.get("portrait",0))
	var tile = atlas[0].get_size()/Vector2(atlas[1],atlas[2])
	var start = tile*Vector2(slot%atlas[1],floori(float(slot)/atlas[1]))
	var crop = area.size*minf((tile.x-6)/area.size.x,(tile.y-6)/area.size.y)
	card.draw_texture_rect_region(atlas[0],area,Rect2(start+(tile-crop)*Vector2(0.5,0.34),crop))
	var color := GOLD if c[entry.kind]==entry.id else Color("856742")
	card.draw_line(Vector2(4,h-32),Vector2(w-4,h-32),color)
	card.draw_string(serif,Vector2(0,h-10),entry.name,HORIZONTAL_ALIGNMENT_CENTER,w,15 if entry.name.length()>13 else 19,IVORY)
	if c[entry.kind] == entry.id:
		var p := Vector2(w-19,19)
		card.draw_circle(p,12,Color("20170c"))
		card.draw_arc(p,12,0,TAU,32,GOLD,1.5,true)
		card.draw_polyline([p+Vector2(-6,0),p+Vector2(-2,4),p+Vector2(6,-5)],GOLD,2,true)

func update_view(result, stages, index):
	var ui = owner_ui
	var c = ui.c
	if styles.visible:
		toggle_styles()
	level_label.text = "Lv\n%d" % c.level
	level_bar.get_child(0).disabled = c.level<=1
	level_bar.get_child(2).disabled = c.level>=ui.rules.pack.max_level
	portrait.texture = avatar.HALL
	avatar.apply(c)
	for child in steps.get_children():
		steps.remove_child(child)
		child.queue_free()
	for i in stages.size():
		var id = stages[i].id
		var b := Button.new()
		b.custom_minimum_size.y = 48
		b.text = SHORT[id]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.draw.connect(draw_number.bind(b,i+1))
		decorate(b,index == i,13)
		for state in ["normal","pressed","hover"]:
			b.get_theme_stylebox(state).content_margin_left = 32
		if ui.stage in ui.CARD_STAGES and i > index:
			b.disabled = true
			b.add_theme_stylebox_override("disabled",b.get_theme_stylebox("normal"))
			b.add_theme_color_override("font_disabled_color",Color("b5a38a"))
		else:
			b.pressed.connect(ui.go.bind(id))
		steps.add_child(b)
		if index == i:
			selected = b
	for arrow in arrows:
		arrow.visible = not ui.expanded and ui.stage in ui.CARD_STAGES and ui.rules.options(ui.stage,c).size()>2
	section.text = "Character Stats" if ui.expanded else TITLES.get(ui.stage,stages[index].name)
	back.text = "‹  Back" if index or ui.expanded else "‹  Menu"
	forward.text = "Close stats" if ui.expanded else ("Next   ·   " + SHORT[stages[index+1].id] + "   ›" if index+1 < stages.size() else ("Finish & save" if result.issues.is_empty() else "Save draft"))
	populate_stats(result)
	visible = true

func populate_stats(result):
	for child in stats.get_children():
		stats.remove_child(child)
		child.queue_free()
	var values := VBoxContainer.new()
	stats.add_child(values)
	values.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,4)
	values.mouse_filter = MOUSE_FILTER_IGNORE
	values.add_theme_constant_override("separation",0)
	var race: bool = owner_ui.stage == "race"
	var s = result.stats
	var keys = ["Abilities","STR","DEX","CON","INT","WIS","CHA","HP","AC","Initiative","Speed","Proficiency","Details"]
	var names = {"Abilities":"Race bonus" if race else "Abilities","Initiative":"Init","Proficiency":"Prof","Details":"Details  ›"}
	var icon := 0
	for key in keys:
		var row := HBoxContainer.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.size_flags_vertical = SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation",0)
		values.add_child(row)
		var header: bool = not s.has(key)
		row.draw.connect(draw_stat.bind(row,-1 if header else icon))
		var parts = [names.get(key,key)]
		var bonus := 0
		if not header:
			icon += 1
			parts.append(str(s[key]))
			if result.mods.has(key):
				bonus = int(s[key] - owner_ui.c.scores[owner_ui.rules.pack.attributes.find(key)])
				if race:
					bonus = int(owner_ui.rules.items[owner_ui.c.race].bonus[owner_ui.rules.pack.attributes.find(key)])
					parts.append("(%+d)" % bonus if bonus else "")
			elif key == "Speed":
				parts[1] += " ft"
		for column in parts.size():
			var line := Label.new()
			line.text = parts[column]
			line.add_theme_font_size_override("font_size",13 if header else 12)
			if header:
				line.add_theme_font_override("font",serif)
			var color := GOLD if header else IVORY
			if bonus != 0 and column == (2 if race else 1):
				color = Color("b5e580") if bonus > 0 else Color("ed9984")
			line.add_theme_color_override("font_color",color)
			line.size_flags_horizontal = SIZE_EXPAND_FILL
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if column == 0 and not header:
				var pad := StyleBoxEmpty.new()
				pad.content_margin_left = 17
				line.add_theme_stylebox_override("normal",pad)
				line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			elif column > 0:
				line.size_flags_horizontal = SIZE_FILL
				line.custom_minimum_size.x = (27 if column==2 else 18) if parts.size()==3 else 36
				line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(line)

const ICONS = preload("res://creator/ui/stat_icons.svg")

func draw_stat(row,icon):
	var w = row.size.x
	var h = row.size.y
	if icon < 0:
		row.draw_rect(Rect2(0,0,w,h),Color("281e18"))
		row.draw_line(Vector2(0,h),Vector2(w,h),Color("a47d48"))
	else:
		row.draw_texture_rect_region(ICONS,Rect2(0,round((h-14)/2),14,14),Rect2(icon*48,0,48,48))
		row.draw_line(Vector2(1,h),Vector2(w-1,h),Color("393331"))


func arrange(inset: Vector2, area: Vector2, scroll: ScrollContainer):
	position = inset
	size = area
	var w := area.x
	var h := area.y
	var top := 56.0
	var compact: bool = owner_ui.expanded or owner_ui.stage == "sheet"
	var height := 0.0 if compact else clampf(h * 0.45,282,minf(408,maxf(282,w*0.81)))
	var side := clampf(w * 0.225,82,118)
	var y := top + height
	for node in [rail,stats,portrait,level_bar]:
		node.visible = not compact
	menu.position = Vector2.ZERO
	save.position = Vector2(w-54,0)
	menu.size = Vector2(54,48)
	save.size = menu.size
	title.position = Vector2(54,0)
	title.size = Vector2(w-108,48)
	rail.position = Vector2(0,top)
	rail.size = Vector2(side,height)
	level_bar.position = Vector2(w-side-18,top)
	level_bar.size = Vector2(side+18,44)
	stats.position = level_bar.position+Vector2(0,46)
	stats.size = Vector2(side+18,maxf(0,height-46))
	portrait.position = Vector2(side+2,top)
	portrait.size = Vector2(w-2*side-22,maxf(0,height-44))
	body_button.position = Vector2(0,height-44)
	body_button.size = Vector2(portrait.size.x,44)
	styles.position = Vector2(0,height-252)
	styles.size = Vector2(portrait.size.x,204)
	section.position = Vector2(0,y)
	section.size = Vector2(w,46)
	for arrow in arrows:
		arrow.position = Vector2(0 if arrow==arrows[0] else w-54,y-1)
		arrow.size = Vector2(54,48)
	scroll.position = inset + Vector2(0,y+46)
	scroll.size = Vector2(w,h-y-110)
	if owner_ui.stage in owner_ui.CARD_STAGES and not compact:
		owner_ui.resize_cards()
	back.position = Vector2(0,h-54)
	back.size = Vector2(w*0.37,52)
	forward.position = Vector2(w*0.37+12,h-54)
	forward.size = Vector2(w*0.63-12,52)
	if is_instance_valid(selected):
		rail.set_deferred("scroll_vertical",maxi(0,(selected.get_index()-floori(height/104))*52))
	queue_redraw()

func _draw():
	for y in [52.0,section.position.y+3,section.position.y+43,size.y-60]:
		var x = size.x/2
		draw_line(Vector2(0,y),Vector2(size.x,y),Color("9d7748"))
		for sign_dir in [-1,1]:
			draw_line(Vector2(x+sign_dir*10,y-2),Vector2(x+sign_dir*55,y-2),Color("966537"),1)
			draw_line(Vector2(x+sign_dir*55,y-2),Vector2(x+sign_dir*62,y),GOLD,1)
		draw_colored_polygon([Vector2(x-6,y),Vector2(x,y-3),Vector2(x+6,y),Vector2(x,y+3)],GOLD)
