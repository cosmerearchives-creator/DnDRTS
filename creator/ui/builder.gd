extends HBoxContainer
## Making one unit: the figure and its numbers on the left, the choices of one step on the right.

const Heroes = preload("res://creator/core/heroes.gd")
const Rules = preload("res://creator/core/rules.gd")
const Style = preload("res://creator/ui/style.gd")
const Avatar = preload("res://creator/ui/avatar.gd")
const Skills = preload("res://scripts/skills.gd")
const Perks = preload("res://scripts/perks.gd")
const Gear = preload("res://scripts/gear.gd")
const STEPS := {"class":"Class","origin":"Origin & focus","gear":"Gear","spells":"Spells","looks":"Looks & name"}
const STAT_ICONS := {"Health":6,"Physical":7,"Damage":8,"Magical":5,"Speed":9,"Tenacity":2}
const BODIES := {"practical_m":"Practical male","practical_f":"Practical female","fantasy_m":"Fantasy male","fantasy_f":"Fantasy female"}

var host
var rules
var c: Dictionary
var id: String
var status := "draft"        # "complete" once it is in the game
var last_saved := {}
var step := "class"
var tabs := {}
var marks: Array = []        # [button, callable that says whether it is chosen]
var refreshers: Array = []   # run after every change
var avatar := Avatar.new()
var caption: Label
var numbers := {}
var scroll := ScrollContainer.new()
var pinned: BoxContainer     # above the page, stays when it scrolls
var page: BoxContainer
var lower: BoxContainer      # the specialties, which change with the class
var slot := "main"            # which kind of gear is shown
var info: Label
var price: Label
var next: Button
var name_field: LineEdit

func _init(view, unit_rules, unit_id: String, unit_status: String):
	host = view
	rules = unit_rules
	c = rules.c
	id = unit_id
	status = unit_status
	last_saved = c.duplicate(true)
	add_theme_constant_override("separation",16)
	size_flags_vertical = SIZE_EXPAND_FILL
	_figure()
	var right := Style.row(self,8,true)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	var bar := Style.row(right,6)
	for key in STEPS:
		tabs[key] = Style.button(bar,STEPS[key],go.bind(key),0,50,16)
	pinned = Style.row(right,8)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.scroll_deadzone = 12
	right.add_child(scroll)
	page = Style.row(scroll,8,true)
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	var foot := Style.row(right,12)
	info = Style.label(foot,"",16,Style.GOLD)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.custom_minimum_size.y = 72
	next = Style.button(foot,"Next",forward,200,60,20)
	Style.paint(next,true)
	next.size_flags_vertical = SIZE_SHRINK_CENTER
	go(step)

func _figure():
	var left := Style.row(self,6,true)
	left.custom_minimum_size.x = 290
	var hall := Style.picture(left,Avatar.HALL,Vector2(290,120))
	hall.size_flags_vertical = SIZE_EXPAND_FILL
	hall.add_child(avatar)
	avatar.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	caption = Style.label(left,"",16,Style.GOLD)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",18)
	left.add_child(grid)
	for key in STAT_ICONS:
		var row := Style.row(grid,6)
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		Style.picture(row,Style.icon(Style.STATS,STAT_ICONS[key]),Vector2(18,18),false)
		var title := Style.label(row,key,15,Style.MUTED)
		title.autowrap_mode = TextServer.AUTOWRAP_OFF
		numbers[key] = Style.label(row,"",16)
		numbers[key].autowrap_mode = TextServer.AUTOWRAP_OFF
		numbers[key].size_flags_horizontal = SIZE_EXPAND_FILL
		numbers[key].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price = Style.label(left,"",14,Style.MUTED)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func steps() -> Array:
	return STEPS.keys().filter(func(key): return key!="spells" or not rules.tiers().is_empty())

func go(to: String):
	step = to if to in steps() else "looks"
	Style.clear(page)
	Style.clear(pinned)
	pinned.visible = step=="gear"
	marks.clear()
	refreshers.clear()
	scroll.scroll_vertical = 0
	info.text = ""
	call("_"+step)
	next.text = "Save unit" if step=="looks" else "Next"
	update()

func forward():
	var order := steps()
	var at := order.find(step)
	if at==order.size()-1:
		host.save()
	else:
		go(order[at+1])

## Shows the state of every choice again, without replacing the buttons under a finger.
func update():
	avatar.apply(c)
	var shown = rules.shown()
	for key in shown:
		numbers[key].text = shown[key]
	var more := roundi(Gear.lessons(c.gear)*100)
	price.text = "At level 20. Costs %d gold%s" % [rules.cost(),", lessons +%d%%" % more if more else ""]
	caption.text = "%s %s\n%s" % [rules.items[c.race].name,rules.items[c["class"]].name,Perks.title(c.specialty)]
	for key in tabs:
		tabs[key].visible = key in steps()
		Style.paint(tabs[key],key==step)
	for m in marks:
		Style.paint(m[0],m[1].call())
	for f in refreshers:
		f.call()
	match step:
		"class":
			info.text = rules.items[c["class"]].about
		"gear":
			info.text = "%s: %s" % [Gear.SLOTS[slot],_told(c.gear[slot])]

func mark(b: Button, chosen: Callable) -> Button:
	marks.append([b,chosen])
	return b

func pick(key: String, value: String):
	if c[key]==value:
		return
	c[key] = value
	if key=="class":
		c.gear = Gear.starter(value)
		rules.settle()
		if step=="class":
			_specialties()
	update()

## A painted card with its name below, for one of c's choices.
func card(parent: Control, key: String, entry: Dictionary, tall: float):
	var b := mark(Style.button(parent,"",pick.bind(key,entry.id),0,tall),func(): return c[key]==entry.id)
	var column := Style.lined(b,true)
	Style.picture(column,Style.art(key,entry),Vector2.ZERO).size_flags_vertical = SIZE_EXPAND_FILL
	var title := Style.label(column,entry.name,16 if entry.name.length()<10 else (12 if key=="race" and entry.name.length()>10 else 14))
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.clip_text = true
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func heading(text: String) -> Label:
	return Style.label(page,text,18,Style.GOLD,true)

# --- the steps -----------------------------------------------------------

func _class():
	var grid := GridContainer.new()
	grid.columns = 6
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	page.add_child(grid)
	for entry in rules.options("class"):
		card(grid,"class",entry,142)
	lower = Style.row(page,8)
	_specialties()

func _specialties():
	marks = marks.filter(func(m): return not lower.is_ancestor_of(m[0]))
	Style.clear(lower)
	for entry in rules.options("specialty"):
		var b := mark(Style.button(lower,"",pick.bind("specialty",entry.id),0,176),func(): return c.specialty==entry.id)
		var line := Style.lined(b,false)
		Style.picture(line,Style.art("specialty",entry),Vector2(104,0))
		var words := Style.row(line,2,true)
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		Style.label(words,entry.name,18,Style.INK,true)
		Style.label(words,entry.detail,14,Style.GOLD)

func _origin():
	for kind in ["race","background"]:
		var told := heading("")
		var line := Style.row(page,6)
		for entry in rules.options(kind):
			card(line,kind,entry,142 if kind=="race" else 156)
		# The heading tells what the chosen one brings.
		refreshers.append(func(): told.text = "%s: %s" % [rules.items[c[kind]].name,Perks.bonus(c[kind]).text])

	var told := heading("")
	var line := Style.row(page,6)
	for entry in rules.options("focus"):
		mark(Style.button(line,entry.name,pick.bind("focus",entry.id),0,50),func(): return c.focus==entry.id)
	refreshers.append(func(): told.text = "%s: %s" % [Perks.FOCUS[c.focus][0],rules.options("focus").filter(func(e): return e.id==c.focus)[0].detail])

func _told(item: String) -> String:
	if item=="":
		if slot=="off" and Gear.two_handed(c.gear.main):
			return "%s needs both hands." % Gear.title(c.gear.main)
		return "nothing."
	var grade: int = Gear.ITEMS[item][4]
	return "%s. %s. %s%s" % [Gear.title(item),Gear.about(item,_armed()),Gear.GRADES[grade],": %d gold, lessons +%d%%." % [Gear.PRICE[grade],roundi(Gear.LESSONS[grade]*100)] if grade else ", costs nothing extra."]

func _gear():
	for key in Gear.SLOTS:
		var b := mark(Style.button(pinned,"",func():
			slot = key
			go("gear"),0,66),func(): return slot==key)
		var line := Style.lined(b,false)
		var shape := Style.row(line,0)
		var words := Style.row(line,0,true)
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		Style.label(words,Gear.SLOTS[key],14,Style.GOLD)
		var title := Style.label(words,"",16)
		title.autowrap_mode = TextServer.AUTOWRAP_OFF
		title.clip_text = true
		refreshers.append(func():
			title.text = Gear.title(c.gear[key],key) if key!="off" or not Gear.two_handed(c.gear.main) else "Both hands full"
			Style.clear(shape)
			Style.gear(shape,c.gear[key],Vector2(44,0)))
	var grid := GridContainer.new()
	grid.columns = 4 if get_viewport_rect().size.x>1400 else 3
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	page.add_child(grid)
	for item in Gear.options(slot,c["class"],c.gear.main):
		var b := mark(Style.button(grid,"",wield.bind(item),0,110),func(): return c.gear[slot]==item)
		b.set_meta("item",item)
		var line := Style.lined(b,false)
		Style.gear(line,item,Vector2(48,0))
		var words := Style.row(line,0,true)
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		Style.label(words,Gear.title(item,slot),16,Style.INK)
		if item:
			var grade: int = Gear.ITEMS[item][4]
			Style.label(words,Gear.about(item,_armed()),13,Style.GOLD)
			if grade:
				Style.label(words,"%s, %d gold" % [Gear.GRADES[grade],Gear.PRICE[grade]],12,[Style.MUTED,Color("8fc4ff"),Color("ffb84d")][grade])

## Whether this class strikes with its weapon at all.
func _armed() -> bool:
	return rules.items[c["class"]].get("tiers",[2])[0]>1

func wield(item: String):
	c.gear[slot] = item
	rules.settle()   # a two-handed weapon empties the other hand
	update()

func _spells():
	page.add_theme_constant_override("separation",5)
	for tier in rules.tiers():
		var line := Style.row(page,5)
		var title := Style.label(line,"Lv %d" % tier.level,16,Style.GOLD)
		title.custom_minimum_size = Vector2(54,48)
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		for spell in tier.pool:
			var b := Style.button(line,spell.name,cast.bind(tier,spell.id),0,48,14)
			b.clip_text = true
			mark(b,func(): return rules.chosen(tier)==spell.id)
	info.text = "A stronger spell takes over at each of these levels. Tap one to choose it and read about it."

func cast(tier, spell: String):
	rules.choose(tier,spell)
	info.text = "%s: %s" % [Skills.title(spell),Skills.about(spell,c["class"],tier.level).replace("\n"," ")]
	update()

func _looks():
	var line := Style.row(page,8)
	name_field = LineEdit.new()
	name_field.max_length = 40
	name_field.placeholder_text = "Name (or leave it as %s)" % Perks.title(c.specialty)
	name_field.text = c.name
	name_field.custom_minimum_size.y = 52
	name_field.size_flags_horizontal = SIZE_EXPAND_FILL
	name_field.add_theme_font_size_override("font_size",19)
	for state in ["normal","focus"]:
		var frame := Style.box(state=="focus")
		frame.set_content_margin_all(10)
		name_field.add_theme_stylebox_override(state,frame)
	name_field.text_changed.connect(func(text): c.name = text)
	name_field.text_submitted.connect(func(_text): name_field.release_focus())
	line.add_child(name_field)
	Style.button(line,"Random name",func():
		c.name = Heroes.roll_name()
		name_field.text = c.name,150,52,16)
	var look = Avatar.resolve(c)
	line = Style.row(page,6)
	for fit in BODIES:
		mark(Style.button(line,BODIES[fit],wear.bind("fit",fit),0,48,15),func(): return Avatar.resolve(c).fit==fit)
	line = Style.row(page,14)
	var beast: bool = c.race in ["dragonborn","half_orc"]   # these have one head for each body
	if not beast:
		var heads := Style.row(line,6)
		heads.size_flags_horizontal = SIZE_EXPAND_FILL
		for value in Avatar.HEADS:
			_model(heads,"head",value,150)
	var colours := Style.row(line,6,true)
	colours.size_flags_horizontal = SIZE_EXPAND_FILL
	for key in ["skin","hair","cloth"]:
		if key!="hair" or c.race!="dragonborn":
			_swatches(colours,key)
	line = Style.row(page,6)
	for value in Avatar.Sets.ART.keys()+["base","ranger","phoenix"]:
		if not Avatar.allowed(value,c["class"]):
			continue
		if value in Avatar.LAYERS and value not in Avatar.Sets.ART and (not Avatar.STANDARD_FEATURES.has(c.race) or Avatar.GARMENT_FIT.get(value,look.fit)!=look.fit):
			continue
		_model(line,"suit",value,170)
	mark(Style.button(line,"Show weapon",func():
		c.show_weapon = not c.get("show_weapon",true)
		update(),110,170,15),func(): return c.get("show_weapon",true))

## A button with the figure as it would look with this head or outfit.
func _model(parent: Control, key: String, value: String, tall: float):
	var b := mark(Style.button(parent,"",wear.bind(key,value),0,tall),func(): return Avatar.resolve(c)[key]==value)
	var model := Avatar.new()
	model.bust = key=="head"
	b.add_child(model)
	model.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,5)
	if key=="suit":
		model.offset_bottom = -24
		var title := Style.label(b,Avatar.LAYERS[value],14)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		title.offset_top = -25
	refreshers.append(func():
		var look = Avatar.resolve(c)
		look[key] = value
		model.apply(c.merged({"look":look,"show_weapon":false},true)))

func _swatches(parent: Control, key: String):
	var line := Style.row(parent,3)
	var title := Style.label(line,{"skin":"Skin","hair":"Hair","cloth":"Cloth"}[key],15,Style.GOLD)
	title.custom_minimum_size.x = 48
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for value in Avatar.SKINS if key=="skin" else Avatar.COLORS:
		var b := Style.button(line,"",wear.bind(key,value),0,46)
		mark(b,func(): return Avatar.resolve(c)[key]==value)
		var colour := Color({"warm":"dc9668","bronze":"a0633f","deep":"683821","fair":"f6c7a7"}[value]) if key=="skin" else Color(Avatar.COLORS[value])
		b.draw.connect(func(): b.draw_circle(b.size*0.5,minf(14,b.size.x*0.5-4),colour,true,-1,true))

func wear(key: String, value: String):
	var look: Dictionary = c.look.duplicate() if c.get("look") is Dictionary else {}
	var before = Avatar.resolve(c)
	if key=="fit" and Avatar.GARMENT_FIT.get(before.suit,value)!=value:
		look.suit = "base"
	if key=="suit":
		look.fit = Avatar.GARMENT_FIT.get(value,before.fit)
	look[key] = value
	c.look = look
	if key=="fit":
		go.call_deferred("looks")   # some outfits belong to one body
	else:
		update()
