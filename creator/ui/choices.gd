extends VBoxContainer

const ART = preload("res://creator/ui/choices.svg")
const ARRAY = [8,10,12,13,14,15]
const GREEN = Color("b5e580")
const RED = Color("ed9984")
const NAMES = ["Strength","Dexterity","Constitution","Intelligence","Wisdom","Charisma"]
var rules
var frame
var c: Dictionary
var stage: String
var score_index := 0
var tab := "cantrips"
var page := 0
var limit := 0
var tiles := []
var controls := []
var info := Label.new()
var grid := GridContainer.new()
var bar := HBoxContainer.new()
var entries := []
var granted := []
var invalid := []
var count := 0
var compact := false
var offset := 0
var pages := 1
var group := {}
const GLYPHS = {"Athletics":0,"Acrobatics":12,"Arcana":3,"History":14,"Insight":17,"Religion":10,"Perception":17,"Stealth":11,"Survival":1,"Investigation":17,"Animal Handling":19,"Medicine":15,"Intimidation":16}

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
	match stage:
		"scores":
			control("−",step_score.bind(-1),48)
			control("+",step_score.bind(1),48)
			control("Randomize",reset_scores.bind(true))
			control("Reset",reset_scores.bind(false))
		"spells":
			control("‹",turn.bind(-1),48)
			control("Cantrips",set_tab.bind("cantrips"))
			if not rules.cantrip_count(c) and c.cantrips.is_empty():
				tab = "prepared"
				controls[1].hide()
			control("Prepared",set_tab.bind("prepared"))
			control("›",turn.bind(1),48)
		"skills":
			control("‹",turn.bind(-1),48)
			control("",turn.bind(1))
			control("›",turn.bind(1),48)
		"features":
			control("‹",turn.bind(-1),48)
			for entry in [["Traits","traits"],["Path","path"],["Choices","picks"],["Feats","feats"]]:
				control(entry[0],set_tab.bind(entry[1]))
			tab = controller.feature_tab
			controller.feature_tab = "traits"
			control("›",turn.bind(1),48)
		"gear":
			bar.hide()
	for i in 6:
		var b := Button.new()
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = (98 if compact else 116) if stage == "gear" else (56 if compact else 72)
		b.pressed.connect(choose.bind(i))
		b.draw.connect(paint.bind(b,i))
		grid.add_child(b)
		tiles.append(b)
	set_tab(tab)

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

func turn(direction):
	page = posmod(page+direction,pages)
	rebuild()

func set_tab(value):
	tab = value
	page = 0
	if value=="path":
		var paths = rules.options("subclass",c)
		var index = paths.find(rules.path(c))
		page = maxi(0,floori(index/3.0))
		if paths.size()==7 and index==5:
			page = 2
	rebuild()

# Every group starts on a new page so that the arrows walk through all choices.
func group_pages() -> Array:
	var result = []
	for item in rules.groups(c):
		var ids = rules.choice_ids(c,item).duplicate()
		for id in rules.stored(c,item):
			if id not in ids:
				ids.push_front(id)
		for start in range(0,ids.size(),6):
			result.append([item,ids.slice(start,start+6)])
	return result

func rebuild():
	entries = []
	invalid = []
	group = {}
	var job = rules.items[c["class"]]
	match stage:
		"scores":
			entries = rules.pack.attributes
		"skills":
			limit = rules.skill_count(c)
			granted = rules.granted(c)
			var eligible = rules.skills_for(c)
			invalid = c.skills.filter(func(skill): return skill not in eligible)
			entries = invalid + granted.filter(func(skill): return skill not in invalid) + eligible
		"features":
			controls[3].visible = rules.groups(c).size()>0
			if tab == "picks" and not controls[3].visible:
				tab = "traits"
			match tab:
				"traits":
					entries = job.traits.duplicate()
					var known = rules.active_path(c)
					for level in range(1,c.level+1):
						for feature in rules.tags(c,level):
							if level>1 or known.get("features",[]).any(func(f):return f.name==feature):
								entries.append({"name":feature,"text":rules.tag_text(c,level,feature),"icon":known.icon if known.get("features",[]).any(func(f):return f.name==feature) else 6})
				"path":
					entries = rules.options("subclass",c)
				"feats":
					entries = rules.options("feat",c)
				"picks":
					var sheets = group_pages()
					page = mini(page,sheets.size()-1)
					group = sheets[page][0]
					for id in sheets[page][1]:
						entries.append(rules.items[id] if rules.items.has(id) else {"id":id,"name":id,"skill":id,"detail":rules.pack.skill_descriptions[id]})
					pages = sheets.size()
		"gear":
			entries = rules.options("gear",c)
		"spells":
			if tab == "cantrips":
				entries = rules.options("spell",c).filter(func(e): return e.tier == 0)
				limit = rules.cantrip_count(c)
				for id in c.cantrips:
					if rules.items[id] not in entries:
						invalid.append(id)
						entries.push_front(rules.items[id])
			else:
				entries = rules.book(c.level)
				limit = rules.calculate(c).stats.Prepared
				for id in c.prepared:
					if rules.items[id] not in entries:
						invalid.append(id)
						entries.push_front(rules.items[id])
	var per_page = 3 if stage=="features" and tab=="path" else 6
	if group.is_empty():
		pages = maxi(1,ceili(entries.size()/float(per_page)))
	offset = 0 if group.size() else page*per_page
	# Split seven domains into 3/2/2 to avoid a lone stretched portrait.
	if per_page==3 and entries.size()==7 and page>0:
		offset = 3 if page==1 else 5
		per_page = 2
	count = mini(per_page,entries.size()-offset)
	grid.columns = 2 if count in [2,4] else 3
	if stage == "features":
		# Hold the height of two rows so that switching tabs never moves the frame.
		grid.custom_minimum_size.y = 115 if compact else 150
		for b in tiles:
			b.custom_minimum_size.y = (115 if compact else 150) if tab == "path" else (56 if compact else 72)
	refresh()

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

func choose_feature(item) -> String:
	if tab == "traits":
		return item.text
	var message = item.name + " · " + item.detail
	match tab:
		"path":
			c.subclass = item.id
			rebuild()
			return path_message(item)
		"picks":
			if group.id=="style":
				c.style = item.id
				return message
			if not c.has("picks"):
				c.picks = {}
			var chosen = c.picks.get(group.id,[])
			if item.id in chosen:
				chosen.erase(item.id)
			else:
				var block = rules.choice_block(c,group,item.id)
				if block:
					return block + ". " + message
				if rules.picks(c,group).size()>=rules.quota(c,group):
					if rules.quota(c,group)>1:
						return "Deselect one first. " + message
					chosen.clear()
				chosen.append(item.id)
			c.picks[group.id] = chosen
			rebuild()
		"feats":
			if item.id in rules.feats(c).values():
				rules.remove_feat(c,item.id)
				return "Removed. " + message
			var block = rules.feat_block(c,item.id,rules.calculate(c).stats)
			if block:
				return block + ". " + message
			var spent = rules.allocations(c).size()
			var slot = rules.add_feat(c,item.id)
			if slot.is_empty():
				return ("Remove a feat first. " if rules.improvement_slots(c).size() else "First feat at level 4. ") + message
			var lost = spent-rules.allocations(c).size()
			return "Level %s feat. " % slot + ("Replaces %d ability points. " % lost if lost>0 else "") + message
	return message

func path_message(item) -> String:
	return "%s   ·   %s\n%s" % [item.name,"Starts at level %d." % item.level if c.level<item.level else "Level %d" % item.level,item.detail]

# Returns a short reason when an entry cannot be used right now.
func blocked(item,stats) -> String:
	if stage != "features":
		return ""
	if tab == "picks":
		return rules.choice_block(c,group,item.id)
	if tab == "feats":
		return rules.feat_block(c,item.id,stats)
	return ""

func choose(i):
	var item = entries[offset+i]
	var message := ""
	match stage:
		"scores":
			score_index = i
		"skills":
			message = rules.pack.skills[item] + " · " + rules.pack.skill_descriptions[item]
			if item in invalid:
				c.skills.erase(item)
				page = 0
				rebuild()
				return
			if item in granted:
				message = rules.items[c.background if item in rules.items[c.background].skills else c.race].name + " · " + message
			else:
				message = toggle("skills",item,message)
		"features":
			message = choose_feature(item)
		"spells":
			message = toggle(tab,item.id,item.name + " · " + item.detail + " · " + item.summary)
			if item.id in invalid:
				page = 0
				rebuild()
				return
		"gear":
			c.gear = item.id
	refresh(message)

func toggle(key,id,message):
	if id in c[key]:
		c[key].erase(id)
	elif c[key].size() < limit:
		c[key].append(id)
	else:
		return "Deselect one first. " + message
	return message

func refresh(message := ""):
	var result = rules.calculate(c)
	frame.populate_stats(result)
	var s = result.stats
	match stage:
		"scores":
			var key = entries[score_index]
			controls[0].disabled = c.scores[score_index] == ARRAY.front()
			controls[1].disabled = c.scores[score_index] == ARRAY.back()
			message += "%s · %s = %d\n− / + swaps adjacent standard scores." % [NAMES[score_index],result.sources[key],s[key]]
		"skills":
			controls[1].text = "%d left   ·   Page %d/%d" % [limit-c.skills.size(),page+1,pages]
			if not message:
				message = "Choose %d class skills. Green skills come from race or origin." % limit
		"features":
			controls[0].visible = pages>1
			controls[-1].visible = pages>1
			for n in 4:
				frame.decorate(controls[n+1],["traits","path","picks","feats"][n] == tab,13)
			var where = "   ·   %d/%d" % [page+1,pages] if pages>1 else ""
			match tab:
				"traits":
					frame.section.text = "Feats & abilities" + where
					if not message:
						message = "Tap a trait to read its description."
				"path":
					frame.section.text = rules.items[c["class"]].path_title + where
					if not message:
						message = path_message(rules.path(c))
				"picks":
					var made = rules.picks(c,group).size()
					frame.section.text = "%s   ·   %d of %d" % [group.name,made,rules.quota(c,group)]
					if not message:
						message = "Page %d of %d. " % [page+1,pages] if pages>1 else ""
						message += "Choose %d more." % rules.open_picks(c,group) if rules.open_picks(c,group)>0 else "Tap a choice to read about it."
				"feats":
					var slots = rules.improvement_slots(c).size()
					frame.section.text = "Feats   ·   %d of %d" % [rules.feats(c).size(),slots]
					if not message:
						message = "Page %d of %d. " % [page+1,pages] + ("Each feat replaces one ability score improvement." if slots else "Your first feat or ability improvement arrives at level 4.")
		"spells":
			controls[1].text = "Cantrips %d/%d" % [c.cantrips.size(),rules.cantrip_count(c)]
			controls[2].text = "%s %d/%d" % [rules.spell_label(c),c.prepared.size(),s.Prepared]
			frame.decorate(controls[1],tab=="cantrips",14)
			frame.decorate(controls[2],tab=="prepared",14)
			controls[0].visible = pages > 1
			controls[3].visible = pages > 1
			if not message:
				message = "Choose %d %s." % [limit,"cantrips" if tab == "cantrips" else "spells"]
			if pages > 1:
				message = "Page %d/%d · " % [page+1,pages] + message
		"gear":
			if s.has("Attack"):
				message = "Attack %+d   ·   %s   ·   AC %d\n%s" % [s.Attack,result.damage,s.AC,rules.items[c.gear].detail]
			else:
				message = "Select equipment for your " + rules.items[c["class"]].name + "."
	if invalid.size():
		message = "Tap red choices to remove them. Check the other page if needed."
	info.text = message
	var font = info.get_theme_font("font")
	var width = maxf(300,frame.size.x - 18)
	for fs in ([13,12] if compact else [14,13,12]):
		info.add_theme_font_size_override("font_size",fs)
		if font.get_multiline_string_size(message,HORIZONTAL_ALIGNMENT_CENTER,width,fs).y <= info.custom_minimum_size.y:
			break
	for i in tiles.size():
		var b = tiles[i]
		b.visible = i < count
		if b.visible:
			var item = entries[offset+i]
			var selected := false
			b.set_meta("blocked",blocked(item,s))
			match stage:
				"scores": selected = i == score_index
				"skills": selected = item in c.skills
				"gear": selected = c.gear == item.id
				"features":
					match tab:
						"path": selected = rules.path(c).id == item.id
						"picks": selected = item.id in rules.stored(c,group)
						"feats": selected = item.id in rules.feats(c).values()
				"spells": selected = item.id in c[tab]
			frame.decorate(b,selected)
			b.set_meta("selected",selected)
			b.queue_redraw()

func paint(b,i):
	if i >= count:
		return
	var item = entries[offset+i]
	var w = b.size.x
	var mid = round(w/2)
	var title := ""
	var subtitle := ""
	var color = frame.IVORY
	var texture = ART
	var icon := 0
	match stage:
		"scores":
			texture = frame.ICONS
			icon = i
			title = "%s   %d" % [item,c.scores[i]]
			subtitle = "Base score"
		"skills":
			texture = frame.ICONS
			icon = rules.pack.attributes.find(rules.pack.skills[item])
			if item in GLYPHS:
				texture = ART
				icon = GLYPHS[item]
			title = item
			subtitle = rules.pack.skills[item]
			if item in granted:
				subtitle = "Granted"
				color = GREEN
			if item in invalid:
				color = RED
				subtitle = "Remove"
		"spells","gear":
			icon = int(item.icon)
			title = item.name.replace("Longsword & shield","Sword & shield")
			if stage == "spells":
				subtitle = item.detail
				if item.id in invalid:
					color = RED
					subtitle = "Remove"
		"features":
			title = item.name
			if tab == "path":
				title = item.get("short",item.name)
				subtitle = "Level %d" % item.level
			var block = b.get_meta("blocked","")
			if block:
				subtitle = block
				color = RED if b.get_meta("selected",false) else Color("a3937c")
			if item.has("skill"):
				texture = ART if item.id in GLYPHS else frame.ICONS
				icon = GLYPHS.get(item.id,rules.pack.attributes.find(rules.pack.skills[item.id]))
			elif item.icon is String:
				texture = frame.TRAITS
				icon = maxi(0,frame.TRAIT_ICONS.find(item.icon))
			else:
				icon = int(item.icon)
	var unit = texture.get_height()
	var large: bool = stage == "gear" or (stage == "features" and tab == "path")
	var radius = 26 if large else (12 if subtitle else 16)
	if compact:
		radius -= 3
	var painted: bool = stage == "features" and tab == "path" and frame.draw_path(b,item,Rect2(4,4,w-8,b.size.y-48))
	if not painted:
		b.draw_texture_rect_region(texture,Rect2(mid-radius,(b.size.y-48)/2-radius+4 if tab == "path" else (12.0 if compact else 17.0) if large else (3 if compact else 7),radius*2,radius*2),Rect2(icon*unit,0,unit,unit))
	var font = b.get_theme_default_font()
	var fs := 15
	while fs > 11 and font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x > w-6:
		fs -= 1
	while title.length()>3 and font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>w-6:
		title=title.left(title.length()-2)+"…"
	b.draw_string(font,Vector2(2,b.size.y-(26 if subtitle else 21) if large else (b.size.y-23 if subtitle else b.size.y-10)),title,HORIZONTAL_ALIGNMENT_CENTER,w-4,fs,color)
	if subtitle:
		b.draw_string(font,Vector2(2,b.size.y-6),subtitle,HORIZONTAL_ALIGNMENT_CENTER,w-4,12,frame.GOLD if color==frame.IVORY else color)
	if b.get_meta("selected",false):
		var p = Vector2(w-14,14)
		if painted:
			b.draw_circle(p,10,Color("20170c"))
		b.draw_polyline([p+Vector2(-5,0),p+Vector2(-2,3),p+Vector2(5,-4)],frame.GOLD,2,true)
