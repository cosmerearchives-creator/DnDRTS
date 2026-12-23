extends VBoxContainer

const Skills = preload("res://scripts/skills.gd")
var ui
var plan
var steps
var index
var heading := Label.new()
var active := Label.new()
var hint := Label.new()
var grid := GridContainer.new()

func _init(controller):
	ui = controller
	plan = ui.rules.unit
	steps = plan.unlocked(ui.c)
	index = steps.size()-1
	add_theme_constant_override("separation",8)
	line(self,active,16)
	var bar = HBoxContainer.new()
	add_child(bar)
	button(bar,"‹",turn.bind(-1)).disabled = steps.size()==1
	line(bar,heading,14)
	heading.size_flags_stretch_ratio = 3
	button(bar,"›",turn.bind(1)).disabled = steps.size()==1
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	add_child(grid)
	line(self,hint,14)
	turn(0)

func line(parent,label,font_size):
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",ui.host.GOLD)
	parent.add_child(label)

func button(parent,title,callback):
	var b = Button.new()
	b.text = title
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 48
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.banner.decorate(b,false,15)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func turn(direction):
	index = posmod(index+direction,steps.size())
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var step = steps[index]
	heading.text = "Level %d   ·   Tier %d" % [step.level,step.tier]
	for attack in step.pool:
		button(grid,attack.name,pick.bind(attack.id))
	update_view()

func pick(id):
	plan.assign(ui.c,steps[index],id)
	update_view()

func update_view():
	var current = plan.current(ui.c)
	active.text = "Active   ·   " + (plan.attacks[current].name if current else "Choose an attack")
	var step = steps[index]
	var chosen = plan.selected(ui.c,step)
	for i in step.pool.size():
		ui.banner.decorate(grid.get_child(i),step.pool[i].id==chosen,14)
	var all_steps = plan.tiers[ui.c["class"]]
	var end = all_steps[index+1].level-1 if index+1<all_steps.size() else 20
	var count = plan.schedule(ui.c).size()
	hint.text = Skills.about(chosen,ui.c["class"],ui.c.level) if chosen else "Tap a spell to choose it and read about it."
	hint.text += "\n\nLevels %d–%d   ·   %d of %d chosen" % [step.level,end,count,steps.size()]
	if count<steps.size() and chosen:
		hint.text += "   ·   Use ‹ › for missing tiers"
	elif index+1<all_steps.size() and end>=ui.c.level:
		hint.text += "   ·   Next at level %d" % (end+1)
