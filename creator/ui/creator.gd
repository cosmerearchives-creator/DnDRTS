extends RefCounted

const Heroes = preload("res://creator/core/heroes.gd")
const Rules = preload("res://creator/core/five.gd")
var host
var rules
var c: Dictionary
var stage := "race"
var banner
var draft_id = Heroes.new_id()
var last_saved := {}
var saved_status := "draft"
var expanded := false
var look_tab := 0
var feature_tab := "traits"
var notice := ""
const CARD_STAGES = ["race","background","class"]
var option_buttons := {}
var page_index := 0
var trait_strip: HBoxContainer
var description_label: Label

func _init(view, pack):
	host = view
	rules = Rules.new(pack,host.unit_mode)
	c = rules.c
	last_saved = c.duplicate(true)
	banner = preload("res://creator/ui/frame.gd").new(self)
	host.add_child(banner)

func toggle():
	expanded = not expanded
	refresh()

func refresh(keep := false):
	var y = host.scroll.scroll_vertical if keep else 0
	host.show_page(host.builder())
	host.scroll.set_deferred("scroll_vertical", y)

func go(id):
	stage = id
	expanded = false
	notice = ""
	refresh()

func go_features(tab):
	feature_tab = tab
	go("features")

func button(title, callback, selected := false):
	var b = host.action(title,callback,selected)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return b

func note(value):
	host.label(value,16)

func heading(value):
	host.label(value,20,host.GOLD)

func pick(key,value):
	c[key] = value
	refresh(true)

var description_height := 54

func resize_cards():
	var compact = host.scroll.size.y < 220
	description_height = 38 if compact else 54
	host.box.add_theme_constant_override("separation",2 if compact else 10)
	if is_instance_valid(description_label) and description_label.is_inside_tree():
		description_label.custom_minimum_size.y = description_height
		fit_description()
	var reserved: int = description_height + 60 + 2 * host.box.get_theme_constant("separation") + 2
	for card in option_buttons.values():
		if is_instance_valid(card) and card.is_inside_tree():
			card.custom_minimum_size.y = clampf(host.scroll.size.y - reserved,70,170)

func option_cards():
	option_buttons.clear()
	var row := GridContainer.new()
	row.columns = 2
	row.add_theme_constant_override("h_separation",12)
	host.box.add_child(row)
	for entry in rules.options(stage,c):
		var card := Button.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.tooltip_text = entry.name
		banner.decorate(card,entry.id == c[stage])
		card.draw.connect(banner.draw_card.bind(card,entry))
		card.pressed.connect(select_option.bind(entry.id))
		option_buttons[entry.id] = card
		row.add_child(card)
	if option_buttons.size() > 2:
		page_index = floori(option_buttons.keys().find(c[stage])/2.0)
		change_page(0)
	resize_cards()
	trait_strip = HBoxContainer.new()
	host.box.add_child(trait_strip)
	host.label("",14,host.GOLD)
	description_label = host.box.get_child(-1)
	# Reserve the same space for a one-line summary and a wrapped explanation.
	description_label.custom_minimum_size.y = description_height
	description_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	description_label.add_theme_constant_override("line_spacing",0)
	description_label.resized.connect(fit_description)
	update_traits()

func fit_description():
	var width = description_label.size.x
	if width <= 0:
		return
	var font = description_label.get_theme_font("font")
	var chosen := 12
	for point_size in [14,13]:
		var bounds = font.get_multiline_string_size(description_label.text,HORIZONTAL_ALIGNMENT_CENTER,width,point_size)
		if bounds.y <= description_height:
			chosen = point_size
			break
	if description_label.get_theme_font_size("font_size") != chosen:
		description_label.add_theme_font_size_override("font_size",chosen)

func show_description(value):
	description_label.text = value
	fit_description()

func change_page(direction):
	var pages := ceili(option_buttons.size()/2.0)
	page_index = posmod(page_index + direction,pages)
	banner.section.text = "%s   ·   %d / %d" % [banner.SHORT[stage],page_index+1,pages]
	var cards = option_buttons.values()
	for i in cards.size():
		cards[i].visible = floori(i/2.0) == page_index

func update_traits():
	for tile in trait_strip.get_children():
		trait_strip.remove_child(tile)
		tile.queue_free()
	var selected = rules.items[c[stage]]
	var summary = ""
	if stage == "class":
		summary = "Hit die  d%d    ·    Saves  %s" % [selected.die," & ".join(selected.saves)]
	else:
		summary = "Languages   ·   " + ", ".join(selected.languages)
	var description = description_label
	show_description(summary)
	for trait_data in selected.get("traits",[]):
		var tile := Button.new()
		tile.flat = true
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size.y = 60
		tile.text = trait_data.name
		tile.add_theme_font_size_override("font_size",13)
		tile.add_theme_color_override("font_color",host.INK)
		tile.add_theme_constant_override("h_separation",0)
		var padding := StyleBoxEmpty.new()
		padding.content_margin_top = 39
		for state in ["normal","hover","pressed","focus"]:
			tile.add_theme_stylebox_override(state,padding)
		tile.draw.connect(banner.draw_trait.bind(tile,trait_data.icon))
		tile.pressed.connect(func(): show_description(summary if description.text == trait_data.text else trait_data.text))
		trait_strip.add_child(tile)

func select_option(id):
	if c[stage] != id:
		notice = ""
		c[stage] = id
		# Keep both touch targets alive while the scroll container handles release.
		for key in option_buttons:
			var card = option_buttons[key]
			banner.decorate(card,key == id)
			card.queue_redraw()
		var stages = rules.stages()
		if stage == "class":
			banner.update_view(rules.calculate(c),stages,stages.find_custom(func(step): return step.id == stage))
		else:
			banner.avatar.apply(c)
			banner.populate_stats(rules.calculate(c))
		update_traits()

func field(key,title):
	note(title)
	var edit = LineEdit.new()
	edit.max_length = 12000
	edit.placeholder_text = title
	edit.text = c.get(key,"")
	edit.custom_minimum_size.y = 52
	edit.add_theme_font_size_override("font_size",18)
	edit.text_changed.connect(func(value): c[key] = value)
	host.box.add_child(edit)

func save(finish := false):
	var ready = rules.calculate(c).issues.is_empty()
	var complete = ready and (finish or saved_status == "complete")
	var record = Heroes.make(rules,draft_id,"complete" if complete else "draft")
	if host.storage.save_record(record) == OK:
		saved_status = record.status
		last_saved = c.duplicate(true)
		if rules.unit:
			host.saved.emit(record)
		notice = ("Unit saved. You can recruit it in the game." if rules.unit else "Character saved.") if complete else "Draft saved to this device."
	else:
		notice = "Save failed."
	refresh()

func draw_page():
	var result = rules.calculate(c)
	var stages = rules.stages()
	var index = stages.find_custom(func(entry): return entry.id == stage)
	if index < 0:
		go("features")
		return
	banner.update_view(result,stages,index)
	host.layout()
	if expanded:
		details(result)
		button("Close stats",toggle)
		return
	if notice:
		heading(notice)
	match stage:
		"race","background","class":
			option_cards()
			return
		"attacks":
			host.box.add_child(preload("res://creator/ui/attacks.gd").new(self))
		"scores","skills","features","spells","gear":
			host.box.add_child(preload("res://creator/ui/choices.gd").new(self))
			return
		"appearance":
			host.box.add_child(preload("res://creator/ui/wardrobe.gd").new(self))
			return
		"identity","sheet":
			host.box.add_child(preload("res://creator/ui/profile.gd").new(self))

func details(result):
	var s = result.stats
	var job = rules.items[c["class"]]
	var race = rules.items[c.race]
	var bg = rules.items[c.background]
	heading("Defense & attacks")
	note("HP %d · %s\nAC %d · %s" % [s.HP,result.sources.HP,s.AC,result.sources.AC])
	note("Proficiency +%d · Passive perception %d · Carry %d lb" % [s.Proficiency,s.Passive,s.Capacity])
	if s.has("Attack"):
		note("%s · %+d attack\n%s\n%s" % [rules.items[c.gear].name,s.Attack,result.sources.Attack,result.damage])
		note(rules.items[c.gear].detail)
	else:
		note("Select compatible equipment.")
	if rules.unit and rules.casting(c):
		heading("Primary attack progression")
		for line in rules.unit.lines(c):
			note(line)
	elif rules.casting(c):
		heading("Spellcasting")
		note(job.casting + " + proficiency · Attack %+d · DC %d\nSlots by tier · %s" % [s["Spell attack"],s["Save DC"],str(job.slots[c.level-1])])
		for key in ["cantrips","prepared"]:
			if key == "cantrips" and not rules.cantrip_count(c):
				continue
			note(("Cantrips" if key=="cantrips" else rules.spell_label(c)) + " · " + ", ".join(c[key].map(func(id): return rules.items[id].name)))
	heading("Attributes & saves")
	for key in rules.pack.attributes:
		note("%s %d (%+d)  ·  save %+d%s\n%s" % [key,s[key],result.mods[key],s[key+" save"]," trained" if key in job.saves else "",result.sources[key]])
	heading("Training & traits")
	note(race.name + " · " + race.detail)
	note(bg.name + " · " + bg.detail)
	note(", ".join(rules.languages(c)))
	note(job.training + " " + race.get("training",""))
	for feature in result.features:
		note(feature)
	for line in rules.choice_lines(c):
		note(line)
	heading("Skills")
	for key in rules.pack.skills:
		note("%s %+d  ·  %s" % [key,s[key],result.sources[key]])
