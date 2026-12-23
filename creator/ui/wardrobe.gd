extends VBoxContainer

const Avatar = preload("res://creator/ui/avatar.gd")
var ui
var tabs = HBoxContainer.new()
var content = VBoxContainer.new()
var choices = []



func _init(controller):
	ui = controller
	add_theme_constant_override("separation",10)
	add_child(tabs)
	add_child(content)
	content.add_theme_constant_override("separation",8)
	for title in ["Head","Outfit","Colors","Layers"]:
		var b = button(tabs,title,show_tab.bind(tabs.get_child_count()))
		b.size_flags_stretch_ratio = 1.0
	show_tab(ui.look_tab)

func button(parent,title,fn):
	var b = Button.new()
	b.text = title
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 48
	ui.banner.decorate(b,false,15)
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

func caption(parent,title):
	var line = Label.new()
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.text = title
	line.add_theme_color_override("font_color",ui.host.GOLD)
	line.add_theme_font_size_override("font_size",14)
	parent.add_child(line)
	return line

func show_tab(index):
	ui.look_tab = index
	for i in tabs.get_child_count():
		ui.banner.decorate(tabs.get_child(i),i==index,15)
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	choices.clear()

	match index:
		0,1:
			if index==0 and ui.c.race in ["dragonborn","half_orc"]:
				caption(content,"Head follows the selected body")
				swatches("skin",Avatar.SKINS.keys())
				if ui.c.race=="half_orc":
					swatches("hair",Avatar.COLORS.keys())
				update_selection()
				return
			var key = "head" if index==0 else "suit"
			var row = HBoxContainer.new()
			content.add_child(row)
			for value in (Avatar.Sets.ART.keys() if index==1 else Avatar.HEADS.keys()):
				if index==1 and not Avatar.allowed(value,ui.c["class"]):
					continue
				var stack = VBoxContainer.new()
				stack.size_flags_horizontal = SIZE_EXPAND_FILL
				row.add_child(stack)
				var b = button(stack,"",select.bind(key,value))
				b.custom_minimum_size.y = 91 if index==0 else 144
				var avatar = Avatar.new()
				avatar.bust = index==0
				b.add_child(avatar)
				avatar.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,4)
				var c = ui.c.duplicate(true)
				c.look = Avatar.resolve(c)
				c.look[key] = value
				c.show_weapon = false
				avatar.apply(c)
				choices.append([b,key,value])
				caption(stack,value.capitalize())
			if index == 0:
				swatches("skin",Avatar.SKINS.keys())
			else:
				var toggle = button(content,"",toggle_weapon)
				toggle.text = ("Hide" if ui.c.get("show_weapon",true) else "Show")+" "+ui.rules.items[ui.c["class"]].name+" weapon"
		2:
			swatches("hair",Avatar.COLORS.keys())
			swatches("cloth",Avatar.COLORS.keys())
			var notes = LineEdit.new()
			notes.custom_minimum_size.y = 48
			notes.placeholder_text = "Appearance notes"
			notes.text = ui.c.appearance
			notes.max_length = 12000
			notes.text_changed.connect(func(value):ui.c.appearance=value)
			content.add_child(notes)
		3:
			if Avatar.STANDARD_FEATURES.has(ui.c.race):
				var row = HBoxContainer.new()
				content.add_child(row)
				var fit = Avatar.resolve(ui.c).fit
				for value in ["base","ranger","phoenix"]:
					if Avatar.GARMENT_FIT.get(value,fit) != fit:
						continue
					if not Avatar.allowed(value,ui.c["class"]):
						continue
					var b = button(row,Avatar.LAYERS[value],select.bind("suit",value))
					choices.append([b,"suit",value])
				if row.get_child_count()==1:
					caption(content,"Choose armor under Outfit")
				else:
					swatches("cloth",Avatar.COLORS.keys())
			else:
				caption(content,"Shared fit available for humans, high elves,")
				caption(content,"half-elves and tieflings.")
	update_selection()

func toggle_weapon():
	ui.c.show_weapon = not ui.c.get("show_weapon",true)
	ui.banner.avatar.apply(ui.c)
	show_tab(1)

func swatches(key,values):
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",2)
	content.add_child(row)
	var label = caption(row,key.capitalize())
	label.custom_minimum_size.x = 48
	for value in values:
		var b = button(row,"",select.bind(key,value))
		b.tooltip_text = value.capitalize()
		b.draw.connect(draw_color.bind(b,key,value))
		choices.append([b,key,value])

func draw_color(b,key,value):
	var p = b.size*0.5
	var radius = minf(14,p.x-2)
	var color = Color(Avatar.FIELDS[key][value])
	if key=="skin":
		color = Color({"warm":"dc9668","bronze":"a0633f","deep":"683821","fair":"f6c7a7"}[value])
	b.draw_circle(p,radius,color,true,-1,true)
	b.draw_arc(p,radius,0,TAU,32,Color("e4bd87"),1,true)

func select(key,value):
	var data = ui.c.get("look",{}).duplicate() if ui.c.get("look") is Dictionary else {}
	if key=="suit" and value in Avatar.LAYERS:
		data.fit = Avatar.GARMENT_FIT.get(value,Avatar.resolve(ui.c).fit)
	data[key] = value
	ui.c.look = data
	ui.banner.avatar.apply(ui.c)
	update_selection()

func update_selection():
	var data = Avatar.resolve(ui.c)
	for record in choices:
		ui.banner.decorate(record[0],data[record[1]] == record[2] and (record[1]!="fit" or data.suit in Avatar.LAYERS))
		record[0].queue_redraw()
