extends VBoxContainer

const Heroes = preload("res://creator/core/heroes.gd")
var ui
var c: Dictionary
var body := VBoxContainer.new()
var tabs := HBoxContainer.new()
var groups := {}
var summary: Label
var name_field := LineEdit.new()

func _init(controller):
	ui = controller
	c = ui.c
	add_theme_constant_override("separation",9)
	body.add_theme_constant_override("separation",9)
	groups = Heroes.sections(ui.rules)
	header()
	configure(["Hero","Details","Level"])
	choose(0)

func text_line(parent,value,size := 16,gold := false):
	var line := Label.new()
	line.text = value
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size",size)
	line.add_theme_color_override("font_color",ui.host.GOLD if gold else ui.host.INK)
	if size >= 20:
		line.add_theme_font_override("font",ui.banner.serif)
	parent.add_child(line)
	return line

func action(parent,title,fn):
	var b = Button.new()
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 48
	b.text = title
	ui.banner.decorate(b,false,16)
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

func configure(titles):
	add_child(tabs)
	for i in titles.size():
		action(tabs,titles[i],choose.bind(i))
	add_child(body)

func choose(index):
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	for i in tabs.get_child_count():
		ui.banner.decorate(tabs.get_child(i),i == index,16)
	ui.host.scroll.scroll_vertical = 0
	review(index)

func header():
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel",ui.banner.style(false))
	add_child(panel)
	var row = HBoxContainer.new()
	panel.add_child(row)
	var art = preload("res://creator/ui/avatar.gd").new()
	art.bust = true
	art.apply(c)
	art.custom_minimum_size = Vector2(104,116)
	row.add_child(art)
	var lines = VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(lines)
	var row_name = HBoxContainer.new()
	lines.add_child(row_name)
	name_field.max_length = 40
	name_field.placeholder_text = "Unit name"
	name_field.size_flags_horizontal = SIZE_EXPAND_FILL
	name_field.custom_minimum_size.y = 48
	name_field.text = c.name
	name_field.text_changed.connect(func(value): c.name = value)
	row_name.add_child(name_field)
	var roll = action(row_name,"Roll",func():
		c.name = Heroes.roll_name()
		name_field.text = c.name)
	roll.size_flags_horizontal = SIZE_SHRINK_END
	roll.custom_minimum_size.x = 56
	summary = text_line(lines,groups.Profile[0],15)

func advance(level):
	c.level = clampi(level,1,int(ui.rules.pack.max_level))
	refresh_level()

func spend(key):
	var points = ui.rules.allocations(c)
	if key=="":
		points.clear()
	elif points.size()<ui.rules.point_budget(c):
		points.append(key)
	c.increases = points
	refresh_level()

func refresh_level():
	groups = Heroes.sections(ui.rules)
	summary.text = groups.Profile[0]
	var stages = ui.rules.stages()
	ui.banner.update_view(ui.rules.calculate(c),stages,stages.size()-1)
	ui.host.layout()
	choose(2)

func progression():
	var rules = ui.rules
	var job = rules.items[c["class"]]
	var r = rules.calculate(c)
	var row = HBoxContainer.new()
	body.add_child(row)
	action(row,"−",advance.bind(c.level-1)).disabled = c.level==1
	var picker = OptionButton.new()
	picker.custom_minimum_size = Vector2(136,48)
	for n in range(1,int(rules.pack.max_level)+1):
		picker.add_item("Level %d" % n)
	picker.select(c.level-1)
	picker.item_selected.connect(func(i):advance(i+1))
	row.add_child(picker)
	action(row,"+",advance.bind(c.level+1)).disabled = c.level==rules.pack.max_level
	text_line(body,"%s   ·   HP %d   ·   Proficiency +%d" % [job.name,r.stats.HP,r.stats.Proficiency],16,true)
	var points = rules.allocations(c)
	var left = rules.point_budget(c)-points.size()
	if rules.point_budget(c)>0:
		text_line(body,"Ability points left   ·   %d" % left,15,true)
		var grid = GridContainer.new()
		grid.columns = 3
		body.add_child(grid)
		for key in rules.pack.attributes:
			var total = r.stats[key]
			var cap = 24 if job.id=="barbarian" and c.level==20 and key in ["STR","CON"] else 20
			action(grid,"%s  %d" % [key,total],spend.bind(key)).disabled = left==0 or total>=cap
		action(body,"Reset increases",spend.bind("")).disabled = points.is_empty()
	var chosen = rules.path(c)
	if chosen.size():
		action(body,chosen.name if c.level>=chosen.level else "%s   ·   Level %d" % [job.path_title,chosen.level],ui.go_features.bind("path"))
	var made := 0
	var needed := 0
	for group in rules.groups(c):
		made += rules.picks(c,group).size()
		needed += rules.picks(c,group).size()+rules.open_picks(c,group)
	if needed:
		action(body,"Class choices   ·   %d / %d" % [made,needed],ui.go_features.bind("picks"))
	var feat_slots = rules.improvement_slots(c).size()
	if feat_slots:
		action(body,"Feats   ·   %d / %d improvements" % [rules.feats(c).size(),feat_slots],ui.go_features.bind("feats"))
	if rules.casting(c):
		action(body,"Edit primary attacks",ui.go.bind("attacks"))
	for n in range(c.level,0,-1):
		var active = rules.tags(c,n)
		if active.size():
			text_line(body,"Level %d" % n,17,true)
			text_line(body,"   •   ".join(active),15)
	for n in range(c.level+1,int(rules.pack.max_level)+1):
		var tags = rules.tags(c,n)
		if tags.is_empty():
			continue
		text_line(body,"Next unlock   ·   Level %d" % n,17,true)
		text_line(body,"   •   ".join(tags),15)
		break

func review(index):
	if index==2:
		progression()
		return
	var items = [["Profile"],["Tags","Path & feats","Traits","Training","Equipment","Attacks"]][index]
	var r = ui.rules.calculate(c)
	if index == 0:
		if r.issues.size():
			text_line(body,"Before finishing",18,true)
			for issue in r.issues:
				text_line(body,issue,15)
		var row = GridContainer.new()
		row.columns = 3
		row.add_theme_constant_override("h_separation",6)
		row.add_theme_constant_override("v_separation",6)
		body.add_child(row)
		for key in ui.rules.pack.attributes:
			var plate = PanelContainer.new()
			plate.add_theme_stylebox_override("panel",ui.banner.style(false))
			plate.size_flags_horizontal = SIZE_EXPAND_FILL
			plate.custom_minimum_size.y = 61
			row.add_child(plate)
			var lines = VBoxContainer.new()
			lines.alignment = BoxContainer.ALIGNMENT_CENTER
			plate.add_child(lines)
			var stat = text_line(lines,"%s  %d  (%+d)" % [key,r.stats[key],r.mods[key]],15,true)
			stat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var save_line = text_line(lines,"Save %+d" % r.stats[key+" save"],13)
			save_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if r.stats[key+" save"]!=r.mods[key]:
				save_line.add_theme_color_override("font_color",Color("b5e580"))
		text_line(body,"Green saves include proficiency.",13)
	for key in items:
		if not groups.has(key):
			continue
		if key != "Profile":
			text_line(body,key,20,true)
		for line in groups[key].slice(1 if key=="Profile" else 0):
			text_line(body,line,15)
	var selector = OptionButton.new()
	selector.custom_minimum_size.y = 48
	selector.add_item("Edit a section…")
	selector.fit_to_longest_item = false
	var stages = ui.rules.stages().slice(0,-1)
	for item in stages:
		selector.add_item(item.name)
	selector.item_selected.connect(func(i):
		if i > 0:
			ui.go(stages[i-1].id))
	body.add_child(selector)
	var actions = HBoxContainer.new()
	body.add_child(actions)
	action(actions,"Randomize…",roll_menu)
	action(actions,"Units",ui.host.show_page.bind(ui.host.LIBRARY))

func roll_menu():
	var keys = ["race","background","class","subclass","choices","scores","points","gear","name"]
	if ui.rules.casting(c):
		keys.append("attacks")
	elif c["class"]=="fighter":
		keys.append("style")
	choose(0)
	text_line(body,"Replace one category. Review other choices after rolling.",15,true)
	var row = HBoxContainer.new()
	body.add_child(row)
	var picker = OptionButton.new()
	for key in keys:
		picker.add_item(key.capitalize())
	picker.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(picker)
	action(row,"Roll",func():
		Heroes.roll(ui.rules,keys[picker.selected])
		ui.go("sheet"))
	ui.host.scroll.set_deferred("scroll_vertical",99999)
