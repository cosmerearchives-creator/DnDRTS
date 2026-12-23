extends SceneTree

const Storage = preload("res://creator/core/storage.gd")
var failures := 0

func check(condition: bool, message: String):
	if not condition:
		push_error(message)
		failures += 1

func _initialize():
	run.call_deferred()

func tap_card(card):
	var point = card.get_global_rect().get_center()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	await process_frame

func check_trait_layout(main):
	var grid = main.box.get_child(0)
	var strip = main.box.get_child(1)
	var label = main.box.get_child(2)
	var initial = [grid.get_global_rect(),strip.get_global_rect(),label.get_global_rect()]
	for tile in strip.get_children():
		await tap_card(tile)
		await process_frame
		check(initial == [grid.get_global_rect(),strip.get_global_rect(),label.get_global_rect()], "Fixed frames for " + tile.text)
		check(not main.scroll.get_v_scroll_bar().visible,"No scroll for " + tile.text)
		check(label.get_visible_line_count() == label.get_line_count(),"All lines visible for " + tile.text)

func panel_for(main,stage):
	main.creator.go(stage)
	for i in 4:
		await process_frame
	return main.box.get_child(0)

func check_choices(main):
	root.size = Vector2i(400,800)
	main.size = Vector2(400,800)
	var ui = main.creator
	var c = ui.c
	var before = c.duplicate(true)
	c["class"] = "fighter"
	c.race = "human"
	c.background = "acolyte"
	c.skills = []
	c.gear = "blade"
	c.style = "defense"
	var p = await panel_for(main,"scores")
	await tap_card(p.tiles[2])
	await tap_card(p.controls[1])
	check(c.scores == [15,13,14,12,10,8],"Raise CON by swapping DEX")
	check(ui.banner.stats.get_child(0).get_child(3).get_child(1).text == "15","Bonus in sidebar")
	await tap_card(p.controls[0])
	check(c.scores == before.scores,"Reverse swap")
	await tap_card(p.controls[2])
	var sorted = c.scores.duplicate()
	sorted.sort()
	check(sorted == p.ARRAY,"Shuffle preserves standard array")
	await tap_card(p.controls[3])
	check(c.scores == before.scores,"Reset scores")
	p = await panel_for(main,"features")
	await tap_card(p.controls[3])
	await tap_card(p.tiles[1])
	check(c.style == "dueling" and ui.rules.calculate(c).stats.Damage == 5,"Fighting style applies")
	p = await panel_for(main,"gear")
	var rect = p.grid.get_global_rect()
	await tap_card(p.tiles[2])
	check(c.gear == "bow" and ui.rules.calculate(c).stats.AC == 13,"Bow and leather armor")
	await tap_card(p.tiles[0])
	check(p.grid.get_global_rect() == rect,"Equipment frame stays fixed")
	c.clear()
	c.merge(before)

const Heroes = preload("res://creator/core/heroes.gd")

func reread(record):
	return JSON.parse_string(JSON.stringify(record))

func check_looks(main):
	var ui = main.creator
	var previous = ui.c.duplicate(true)
	ui.c["class"]="paladin"
	ui.c.race="human"
	var stats = ui.rules.calculate(ui.c).stats
	ui.go("appearance")
	for i in 4:
		await process_frame
	var start_level = ui.c.level
	var delta = -1 if start_level==20 else 1
	await tap_card(ui.banner.level_bar.get_child(1+delta))
	check(ui.c.level==start_level+delta and ui.stage=="appearance","Adjust level in place")
	await tap_card(ui.banner.level_bar.get_child(1-delta))
	check(ui.c.level==start_level,"Restore level")
	await tap_card(ui.banner.body_button)
	check(ui.banner.styles.visible,"Open portrait styles")
	await tap_card(ui.banner.styles.get_child(1))
	check(not ui.banner.styles.visible and ui.banner.avatar.look.fit=="practical_f","Choose portrait style")
	var wardrobe = main.box.get_child(0)
	await tap_card(wardrobe.choices[0][0])
	check(ui.banner.avatar.look.head == "crop","Head switch")
	wardrobe.show_tab(1)
	wardrobe.select("suit","mystic")
	wardrobe.show_tab(2)
	wardrobe.select("hair","frost")
	wardrobe.select("cloth","pine")
	wardrobe.select("skin","bronze")
	wardrobe.show_tab(3)
	var avatar = ui.banner.avatar
	var race_before = ui.c.race
	ui.c.race = "human"
	wardrobe.show_tab(3)
	wardrobe.choices[0][0].pressed.emit()
	check(not avatar.tunic.visible and avatar.body.texture==avatar.BODIES,"Base only")
	wardrobe.choices[1][0].pressed.emit()
	var placement = avatar.tunic.transform
	for id in ["human","high","half_elf","tiefling"]:
		ui.c.race = id
		avatar.apply(ui.c)
		check(avatar.tunic.visible and avatar.tunic.transform==placement and avatar.body.texture==avatar.BODIES,"Shared garment "+id)
		check(avatar.features[0].visible==(id!="human"),"Race features "+id)
		check(avatar.look.skin=="bronze" and avatar.look.cloth=="pine","Independent colors")
	ui.c.race = "hill"
	avatar.apply(ui.c)
	check(avatar.tunic.visible and avatar.tunic.scale.y<0.81,"Stocky fit")
	ui.c.race = race_before
	avatar.apply(ui.c)
	var expected = ui.c.look.duplicate(true)
	check(ui.rules.calculate(ui.c).stats == stats,"Looks are cosmetic")
	var record = Heroes.make(ui.rules,ui.draft_id,"draft")
	var imported = reread(record)
	check(imported.choices.look == expected and expected.suit=="ranger","Preserve look through JSON")
	imported.choices.race = "high"
	avatar.apply(imported.choices)
	check(avatar.tunic.visible and avatar.look==expected,"Restore armor after fallback")
	ui.c.race = "human"
	var regions = []
	for id in avatar.FITS:
		ui.banner.body_button.pressed.emit()
		ui.banner.styles.get_child(ui.banner.BODY_NAMES.keys().find(id)).pressed.emit()
		check(avatar.look.fit==id and avatar.look.suit=="base","Select "+id)
		check(avatar.body.region_rect not in regions,"Distinct body "+id)
		regions.append(avatar.body.region_rect)
		check(wardrobe.choices.any(func(entry):return entry[2]=="phoenix") == (id=="fantasy_f"),"Plate fit "+id)
	wardrobe.select("suit","phoenix")
	var saved_plate = Heroes.make(ui.rules,ui.draft_id,"draft")
	var restored = reread(saved_plate)
	check(restored.choices.look.fit=="fantasy_f" and restored.choices.look.suit=="phoenix","Plate fit saved")
	ui.c.race = "high"
	for job in ui.rules.options("class",ui.c):
		ui.c["class"] = job.id
		avatar.apply(ui.c)
		check(avatar.phoenix.visible == (job.id=="paladin"),"Phoenix restriction "+job.id)
	ui.c["class"] = "paladin"
	avatar.apply(ui.c)
	check(avatar.phoenix.visible and not avatar.tunic.visible,"Plate restored after class change")
	for id in avatar.STANDARD_FEATURES:
		ui.c.race = id
		for fit in avatar.FITS:
			ui.c.look.fit = fit
			for tier in avatar.Sets.ART:
				ui.c.look.suit = tier
				avatar.apply(ui.c)
				check(avatar.body.texture==avatar.Sets.ART[tier][0] and avatar.look.fit==fit,"Outfit "+id+fit+tier)
	for job in ui.rules.options("class",ui.c):
		ui.c["class"]=job.id
		avatar.apply(ui.c)
		check(avatar.weapon.visible and avatar.allowed(avatar.look.suit,job.id),"Class fit and weapon "+job.name)
	wardrobe.toggle_weapon()
	check(not avatar.weapon.visible,"Hide class weapon")
	imported.choices.look.head = "unknown"
	check(ui.banner.avatar.resolve(imported.choices).head != "unknown","Unknown art fallback")
	ui.c.clear()
	ui.c.merge(previous)
	ui.look_tab = 0
	ui.go("race")

func check_builds(pack):
	for i in 40:
		var roll = Heroes.Rules.new(pack)
		roll.c.level = 20
		Heroes.roll(roll,"all")
		check(roll.calculate(roll.c).issues.is_empty(),"Random unit is finished "+str(roll.calculate(roll.c).issues))
		var again = Heroes.restore(reread(Heroes.make(roll,Heroes.new_id(),"complete")),pack)
		check(again!=null and again.calculate(again.c).issues.is_empty(),"Restore random unit")
	var study = Heroes.Rules.new(pack)
	check(study.options("race",study.c).size()==9 and study.options("class",study.c).size()==12,"Roster")
	for job in study.options("class",study.c):
		for race in study.options("race",study.c):
			for origin in study.options("background",study.c):
				study.c["class"] = job.id
				study.c.race = race.id
				study.c.background = origin.id
				study.calculate(study.c)
				check(study.c.skills.size()==study.skill_count(study.c) and study.c.skills.all(func(k):return k in study.skills_for(study.c) and study.c.skills.count(k)==1),"Skills fill in for "+job.name+race.name+origin.name)
		for n in range(1,21):
			study.c.level = n
			for key in ["subclass","gear","attacks","choices","points","name"]:
				Heroes.roll(study,key)
			var result = study.calculate(study.c)
			check(result.issues.size()==(0 if n==20 else 1),job.name+" "+str(n)+" "+str(result.issues))
			check(result.stats.Proficiency==2+floori((n-1)/4.0),"Proficiency scaling")
			check(Heroes.restore(Heroes.make(study,"hero_test","complete"),pack)!=null,"High level restore")
			check(Heroes.sections(study).has("Attacks")==job.has("slots"),"Attack section")
	study.c.background = "acolyte"
	study.c["class"] = "fighter"
	study.c.race = "human"
	study.c.skills = ["Perception","Athletics"]
	study.calculate(study.c)
	check(study.c.skills==["Perception","Athletics"],"Fitting skills are kept")

func check_library(main,store):
	var ui = main.creator
	var pack = ui.rules.pack
	var old = Heroes.make(ui.rules,ui.draft_id,"draft")
	old.erase("modified")
	old.choices.merge({"story":"Old","alignment":"","personality":""})
	check(Heroes.restore(old,pack)!=null,"Units from the separate app open")
	old.version = 999
	check(Heroes.restore(old,pack)==null,"Reject unknown content revision")
	check(store.remove_record("../unsafe") == ERR_INVALID_PARAMETER,"No path escapes")
	ui.c["class"] = "fighter"
	ui.c.gear = "blade"
	ui.go("sheet")
	var profile = main.box.get_child(0)
	profile.name_field.text_changed.emit("Alara")
	check(ui.c.name=="Alara","Name on the review page")
	for i in 3:
		profile.choose(i)
		check(profile.body.get_child_count() > 3,"Review tab " + str(i))
	profile.body.get_child(0).get_child(1).item_selected.emit(3)
	profile.body.get_child(0).get_child(2).pressed.emit()
	check(ui.c.level==5 and profile.summary.text.begins_with("Level 5 "),"Level header")
	profile.body.get_child(3).get_child(0).pressed.emit()
	profile.body.get_child(3).get_child(0).pressed.emit()
	check(ui.rules.allocations(ui.c)==["STR","STR"],"Unlock and improve")
	var told := []
	main.saved.connect(func(record): told.append(record.name))
	ui.banner.forward.pressed.emit()
	check(told==["Alara"] and store.records().size()==1 and store.records()[0].status=="complete","Save unit")
	check(main.page==main.BUILDER and "Still to do" in ui.notice,"Say what is left")
	ui.c.name = "Alara Vale"
	main.show_page(main.LIBRARY)
	check(told==["Alara","Alara Vale"] and store.records().size()==1,"Leaving updates a saved unit")
	var library = main.find_children("*","VBoxContainer",true,false).filter(func(n):return n.has_method("generate"))[0]
	for i in 3:
		await process_frame
	check(main.box.size.x <= main.scroll.size.x,"Library fits")
	library.duplicate_record(store.records()[0])
	check(store.records().size() == 2,"Duplicate")
	library.search.text = "copy"
	library.apply_filter()
	check(library.cards.filter(func(row):return row.panel.visible).size() == 1,"Search by name")
	library.remove_record(store.records()[0])
	check(store.records().size() == 1,"Delete only selected record")
	library.generate()
	check(main.creator.c.level==20 and main.creator.rules.calculate(main.creator.c).issues.is_empty(),"Random unit")

func check_paths(pack):
	var slots = {}
	var expected = {"barbarian":2,"bard":2,"cleric":7,"druid":2,"fighter":3,"monk":3,"paladin":3,"ranger":2,"rogue":3,"sorcerer":2,"warlock":3,"wizard":8}
	var rules = Heroes.Rules.new(pack)
	var c = rules.c
	for job in rules.options("class",c):
		c["class"] = job.id
		var paths = rules.options("subclass",c)
		check(paths.size()==expected[job.id] and paths[0].source=="SRD","Roster for "+job.name)
		for entry in paths:
			var slot = Vector2i(entry.sheet,entry.portrait)
			check(not slots.has(slot) and slot.y>=0 and slot.y<(4 if slot.x==3 else 12) and ResourceLoader.exists("res://creator/ui/paths_%d.png" % slot.x),"Art for "+entry.name)
			slots[slot] = true
			c.subclass = entry.id
			for n in range(1,21):
				c.level = n
				check(rules.active_path(c).is_empty()==(n<entry.level),"Path start "+entry.name)
				for feature in entry.features:
					check((feature.name in rules.tags(c,n))==(n==int(feature.level)),"%s at %d" % [feature.name,n])
				for other in paths:
					if other.id!=entry.id:
						for feature in other.features:
							if not entry.features.any(func(f):return f.name==feature.name):
								check(feature.name not in rules.tags(c,n),"No %s for %s" % [feature.name,entry.name])
	check(slots.size()==40,"40 distinct PHB portraits")
	# Class changes keep the stored path without applying it.
	c["class"] = "fighter"
	c.subclass = "path.stormhand"
	c.level = 5
	c["class"] = "wizard"
	check(rules.path(c).id=="path.evocation" and c.subclass=="path.stormhand","Other class falls back")
	c["class"] = "fighter"
	check(rules.active_path(c).id=="path.stormhand","Path returns with its class")
	# Draconic Resilience follows the path.
	c["class"] = "sorcerer"
	c.gear = "sorcerer_kit0"
	c.level = 3
	c.subclass = "path.draconic"
	var dragon = rules.calculate(c).stats
	c.subclass = "path.starborn"
	var star = rules.calculate(c).stats
	check(dragon.HP-star.HP==3 and dragon.AC-star.AC==3,"Draconic effects only")

func check_feats(pack):
	var rules = Heroes.Rules.new(pack)
	var c = rules.c
	check(rules.add_feat(c,"feat.iron_vigor").is_empty(),"No feat at level 1")
	c.level = 8
	check(rules.point_budget(c)==6,"Fighter improvements")
	var base = rules.calculate(c).stats
	c.increases = ["STR","STR"]
	check(rules.add_feat(c,"feat.iron_vigor")=="6","Use a slot without points")
	check(rules.allocations(c)==["STR","STR"] and rules.point_budget(c)==4,"Feat replaces two points")
	check(rules.add_feat(c,"feat.iron_vigor").is_empty(),"No duplicate feat")
	check(rules.calculate(c).stats.HP==base.HP+16,"Two HP per level")
	c.level = 5
	check(rules.feats(c).is_empty() and rules.allocations(c)==["STR","STR"],"Suspend a later feat")
	c.level = 8
	check(rules.feats(c).size()==1,"Restore the feat")
	rules.remove_feat(c,"feat.iron_vigor")
	check(rules.point_budget(c)==6 and c.feats.is_empty(),"Remove feat")
	for sample in [["feat.fleet_stride","Speed",10],["feat.first_to_move","Initiative",5],["feat.watchful","Passive",5],["feat.stout_heart","CON",1]]:
		c.increases = []
		c.feats = {}
		var before = rules.calculate(c).stats
		rules.add_feat(c,sample[0])
		check(rules.calculate(c).stats[sample[1]]==before[sample[1]]+sample[2],"Effect of "+sample[0])
	c.feats = {"4":"feat.pack_mule"}
	var strong = rules.calculate(c).stats
	check(strong.STR==17 and strong.Capacity==17*30,"Carry twice as much")
	# Requirements
	var stats = rules.calculate(c).stats
	check(rules.feat_block(c,"feat.grappler",stats).is_empty(),"Grappler allowed")
	check(rules.feat_block(c,"feat.spell_anchor",stats)=="Needs spells","Casting requirement")
	c.feats = {"4":"feat.grappler"}
	c.scores = [8,14,13,12,10,15]
	check(rules.calculate(c).issues.any(func(x):return "Grappler" in x and "STR 13" in x),"Flag lost requirement")
	c.scores = [15,14,13,12,10,8]
	# Six is an improvement level only for fighters.
	c.feats = {"6":"feat.watchful"}
	c["class"] = "wizard"
	check(rules.feats(c).is_empty() and rules.improvement_slots(c)==["4","8"],"Class specific slots")
	# Points never pass 20 with a feat bonus.
	c["class"] = "fighter"
	c.feats = {"4":"feat.pack_mule"}
	c.increases = ["STR","STR","STR","STR"]
	check(rules.calculate(c).stats.STR==20,"Cap at 20")

func group_of(rules,id):
	return rules.groups(rules.c).filter(func(g):return g.id==id)[0]

func check_picks(pack):
	var rules = Heroes.Rules.new(pack)
	var c = rules.c
	# Style effects follow every class that learns one.
	c["class"] = "paladin"
	c.gear = "paladin_kit0"
	c.level = 1
	check(rules.groups(c).is_empty(),"No paladin style yet")
	c.level = 2
	var before = rules.calculate(c)
	check(before.issues.any(func(x):return "Fighting Style" in x),"Ask for a style")
	c.picks = {"paladin_style":["defense"]}
	check(rules.calculate(c).stats.AC==before.stats.AC+1,"Paladin defense")
	c.picks = {"paladin_style":["dueling"]}
	check(rules.calculate(c).stats.Damage==before.stats.Damage+2,"Paladin dueling")
	c["class"] = "ranger"
	c.gear = "ranger_kit0"
	before = rules.calculate(c).stats.Attack
	c.picks = {"ranger_style":["archery"]}
	check(rules.calculate(c).stats.Attack==before+2,"Ranger archery")
	c["class"] = "fighter"
	c.gear = "blade"
	c.subclass = "path.champion"
	c.level = 10
	c.style = "defense"
	check(rules.choice_block(c,group_of(rules,"extra_style"),"defense")=="Already known","No repeated style")
	c.picks = {"extra_style":["dueling"]}
	var both = rules.calculate(c)
	check("Defense" in both.sources.AC and both.stats.Damage==both.mods.STR+2,"Both styles apply")
	c.subclass = "path.ironwall"
	check(rules.calculate(c).stats.Damage==both.mods.STR,"Path choice leaves with the path")
	# Expertise and Lore skills
	c["class"] = "rogue"
	c.level = 1
	c.skills = ["Stealth","Deception","Acrobatics","Athletics"]
	before = rules.calculate(c).stats.Stealth
	c.picks = {"expertise":["Stealth","Arcana"]}
	check(rules.calculate(c).stats.Stealth==before+2,"Expertise doubles proficiency")
	check(rules.picks(c,group_of(rules,"expertise"))==["Stealth"] and rules.open_picks(c,group_of(rules,"expertise"))==1,"Expertise needs training")
	c["class"] = "bard"
	c.subclass = "path.lore"
	c.level = 3
	c.picks = {"lore_skills":["Arcana"],"expertise":["Arcana"]}
	check(rules.calculate(c).stats.Arcana==rules.calculate(c).mods.INT+4,"Expertise in a Lore skill")
	# Warlock requirements and levels
	c["class"] = "warlock"
	c.level = 2
	var g = group_of(rules,"invocation")
	check(rules.choice_block(c,g,"invocation.agonizing_blast").is_empty(),"No cantrip needed")
	check(rules.choice_block(c,g,"invocation.thirsting_blade")=="Needs level 5","Level requirement")
	c.level = 5
	check(rules.choice_block(c,g,"invocation.thirsting_blade")=="Needs Blade","Pact requirement")
	c.picks = {"pact":["pact.blade"],"invocation":["invocation.thirsting_blade","invocation.beguiling_influence","invocation.agonizing_blast"]}
	check(rules.picks(c,g).size()==3 and "Persuasion" in rules.trained_skills(c),"Invocation skills")
	c.level = 2
	check("invocation.thirsting_blade" not in rules.picks(c,g) and c.picks.invocation.size()==3,"Suspend picks")
	c.level = 5
	check(rules.picks(c,g).size()==3,"Restore picks")
	for pair in [[2,2],[4,2],[5,3],[6,3],[7,4],[9,5],[12,6],[15,7],[18,8]]:
		c.level = pair[0]
		check(rules.quota(c,g)==pair[1] and "%d invocations" % pair[1] in rules.tags(c,pair[0]),"Invocations at %d" % pair[0])

func check_records(pack):
	var rules = Heroes.Rules.new(pack)
	var c = rules.c
	c.merge({"class":"sorcerer","gear":"sorcerer_kit0","name":"Old","level":8},true)
	c.picks = {"ancestor":["ancestor.gold"],"metamagic":["metamagic.subtle_spell","metamagic.twinned_spell"]}
	c.feats = {"4":"feat.silver_tongue"}
	c.subclass = "path.draconic"
	var record = reread(Heroes.make(rules,"hero_new","draft"))
	var again = Heroes.restore(record,pack)
	check(again.c.picks==c.picks and again.c.feats==c.feats,"Preserve choices through JSON")
	for tag in ["class.sorcerer","path.draconic","ancestor.gold","metamagic.twinned_spell","feat.silver_tongue"]:
		check(tag in record.tags,"Record tag "+tag)
	c.level = 1
	check("feat.silver_tongue" not in rules.tag_ids(c) and "ancestor.gold" in rules.tag_ids(c),"Tags follow level")
	for bad in [["subclass","acolyte"],["subclass",4],["feats",{"4":"human"}],["feats",[]],["picks",{"unknown":[]}],["picks",{"metamagic":["defense"]}],["picks",{"expertise":["Juggling"]}],["picks",{"pact":["pact.tome","pact.tome"]}],["picks",{"pact":"pact.tome"}]]:
		var broken = record.duplicate(true)
		broken.choices[bad[0]] = bad[1]
		check(Heroes.restore(broken,pack)==null,"Reject "+str(bad))

func check_feature_pages(main,view,share):
	var ui = main.creator
	var c = ui.c
	root.size = view
	main.size = Vector2(view)
	c["class"] = "fighter"
	c.level = 1
	c.picks = {}
	c.feats = {}
	c.erase("subclass")
	var p = await panel_for(main,"features")
	await tap_card(p.controls[2])
	check(p.count==3 and "Starts at level 3" in p.info.text,"Browse paths early")
	await tap_card(p.tiles[1])
	check(c.subclass=="path.battle_master","Choose path")
	await tap_card(p.controls[4])
	await tap_card(p.tiles[1])
	check(c.feats.is_empty() and "level 4" in p.info.text,"No feat yet")
	c.level = 4
	c.increases = ["STR","STR"]
	await tap_card(p.controls[4])
	await tap_card(p.tiles[1])
	check(c.feats=={"4":"feat.iron_vigor"} and "Replaces 2" in p.info.text,"Pick feat")
	await tap_card(p.tiles[1])
	check(c.feats.is_empty() and ui.rules.allocations(c)==["STR","STR"],"Points return")
	# Check fit on every page for every class and path at a high level.
	var bar_top = p.bar.global_position.y
	for job in ui.rules.options("class",c).slice(share*3,share*3+3):
		c["class"] = job.id
		c.level = 20
		for entry in ui.rules.options("subclass",c):
			c.subclass = entry.id
			c.picks = {}
			p = await panel_for(main,"features")
			for tab in ["traits","path","picks","feats"]:
				p.set_tab(tab)
				if job.id in ["fighter","ranger"]:
					await process_frame
					await process_frame
					check(view.y<800 or is_equal_approx(p.bar.global_position.y,bar_top),"Tabs stay in place on "+tab)
				for n in p.pages:
					for i in p.count:
						p.choose(i)
						var size = p.info.get_theme_font_size("font_size")
						var text = p.info.get_theme_font("font").get_multiline_string_size(p.info.text,HORIZONTAL_ALIGNMENT_CENTER,p.info.size.x if p.info.size.x>0 else 300.0,size)
						check(text.y<=p.info.custom_minimum_size.y,"%s text fits: %s" % [view,p.info.text])
					p.turn(1)
			await process_frame
			# Short screens scroll every choice page, including skills and spells.
			check((view.y<800 or not main.scroll.get_v_scroll_bar().visible) and main.box.size.x<=main.scroll.size.x,"No scroll %s %s" % [view,entry.name])

func check_pick_limits(main):
	var ui = main.creator
	var c = ui.c
	root.size = Vector2i(400,800)
	main.size = Vector2(400,800)
	# Single picks swap and multiple picks stop at the limit.
	c["class"] = "sorcerer"
	c.subclass = "path.draconic"
	c.level = 3
	c.picks = {}
	var p = await panel_for(main,"features")
	await tap_card(p.controls[3])
	await tap_card(p.tiles[0])
	await tap_card(p.tiles[1])
	check(c.picks.ancestor==["ancestor.blue"],"Swap a single choice")
	while p.group.id!="metamagic":
		await tap_card(p.controls[5])
	for i in 3:
		await tap_card(p.tiles[i])
	check(c.picks.metamagic.size()==2 and "Deselect one" in p.info.text,"Stop at the limit")
	ui.go("sheet")
	var profile = main.box.get_child(0)
	profile.choose(2)
	var buttons = profile.body.get_children().filter(func(n):return n is Button and n.text.begins_with("Class choices"))
	check(buttons.size()==1 and "3 / 3" in buttons[0].text,"Choices in Level")
	buttons[0].pressed.emit()
	check(ui.stage=="features" and main.box.get_child(0).tab=="picks","Open choices from Level")

const PARTS = ["units","core","view0","view1","view2","panels","builds","library","features","limits",
	"pages00","pages01","pages02","pages03","pages10","pages11","pages12","pages13","pages20","pages21","pages22","pages23"]

# Run everything, or pass part names after -- to run a selection in its own process.
func run():
	var wanted = Array(OS.get_cmdline_user_args())
	for part in PARTS if wanted.is_empty() else wanted:
		check(part in PARTS,"Unknown part "+part)
		await run_part(part)
	print("Creator checks completed. Failures = ", failures)
	quit(failures)

func open_main():
	var main = load("res://creator/ui/main.tscn").instantiate()
	main.set_anchors_preset(Control.PRESET_TOP_LEFT)
	main.grow_horizontal = Control.GROW_DIRECTION_END
	main.grow_vertical = Control.GROW_DIRECTION_END
	main.storage = new_store()   # never the real library
	root.add_child(main)
	root.content_scale_size = Vector2i.ZERO
	return main

func open_creator():
	var main = open_main()
	root.size = Vector2i(400,640)
	main.size = Vector2(400,640)
	main.show_page(main.BUILDER)
	await process_frame
	await process_frame
	return main

func run_part(part):
	var main
	match part:
		"units":
			main = await open_creator()
			await check_units(main)
		"core":
			check_core()
		"view0","view1","view2":
			main = open_main()
			await check_view(main,[Vector2(360,800),Vector2(412,915),Vector2(400,640)][int(part.right(1))])
		"panels":
			main = await open_creator()
			await check_choices(main)
			await check_looks(main)
			await check_pager(main)
		"library":
			main = await open_creator()
			await check_storage(main)
		"limits":
			main = await open_creator()
			await check_pick_limits(main)
		_ when part.begins_with("pages"):
			main = await open_creator()
			await check_feature_pages(main,[Vector2i(400,800),Vector2i(400,640),Vector2i(360,800)][int(part[5])],int(part[6]))
		"builds","features":
			var pack = Storage.read("res://creator/content/srd.json")
			if part=="builds":
				check_builds(pack)
			else:
				check_paths(pack)
				check_feats(pack)
				check_picks(pack)
				check_records(pack)
	if main:
		main.queue_free()
		sweep()
		await process_frame

func new_store():
	return Storage.new("user://test_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])

## Removes the throwaway libraries this process made.
func sweep(folder := "user://"):
	for name in DirAccess.get_directories_at(folder):
		if folder != "user://" or name.begins_with("test_%d_" % OS.get_process_id()):
			sweep(folder.path_join(name))
			DirAccess.remove_absolute(folder.path_join(name))
	if folder != "user://":
		for name in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(name))

func check_core():
	var store = new_store()
	check(store.prepare() == OK, "Create folders")
	var record := {"schema":1,"id":"hero","name":"Éowyn","ruleset":"srd.2014","choices":{"level":2}}
	check(store.save_record(record) == OK, "Write draft")
	record.name = "Aster"
	check(store.save_record(record) == OK, "Replace draft")
	var loaded = Storage.new(store.root).records()
	check(loaded.size() == 1 and loaded[0].name == "Aster" and loaded[0].choices.level == 2, "Reopen draft")
	record.id = "../escape"
	check(store.save_record(record) == ERR_INVALID_DATA, "Reject unsafe paths")
	DirAccess.remove_absolute(store.root)
	var rules = preload("res://creator/core/five.gd").new(Storage.read("res://creator/content/srd.json"))
	var c = rules.c
	var stats = rules.calculate(c).stats
	check(stats.HP == 12 and stats.AC == 19 and stats.Attack == 5 and stats.Damage == 3,"Fighter defaults")
	c.race = "hill"
	c.level = 3
	c.skills = ["Athletics","Perception"]
	c.name = "Tara"
	stats = rules.calculate(c).stats
	check(stats.HP == 31 and stats.Passive == 12 and stats["CHA save"] == -1,"Dwarf progression")
	check(rules.calculate(c).issues==["Reach level 20 to finish this unit."] and rules.stages().size() == 8,"Complete fighter")
	c["class"] = "wizard"
	check(not rules.calculate(c).stats.has("Attack") and rules.stages().size() == 9,"Invalid gear")

func check_view(main,viewport):
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(viewport)
	main.size = viewport
	await process_frame
	await process_frame
	check(main.size == viewport and main.box.size.x <= main.scroll.size.x, "Fit " + str(viewport))
	check(main.page == main.LIBRARY, "Start at the library")
	for button in main.box.get_children().filter(func(n): return n is Button):
		check(button.size.y >= 48, "Tap target")
	main.show_page(main.CREDITS)
	check(main.box.get_children().any(func(n): return n is Label and "CC BY 4.0" in n.text),"Credits")
	main.show_page(main.BUILDER)
	var creator = main.creator
	check(creator.stage == "race" and creator.c.level == 1, "Race first")
	for job in ["fighter","wizard"]:
		creator.pick("class",job)
		creator.go("gear")
		for expected in ["appearance","sheet"]:
			creator.banner.forward.pressed.emit()
			check(creator.stage == expected,job + " next " + expected)
		for expected in ["appearance","gear"]:
			creator.banner.back.pressed.emit()
			check(creator.stage == expected,job + " back " + expected)
	for step in creator.rules.stages():
		creator.go(step.id)
		await process_frame
		await process_frame
		check(main.box.size.x <= main.scroll.size.x, "Fit " + step.id)
		var frame = creator.banner
		check(frame.forward.global_position.y >= main.scroll.global_position.y + main.scroll.size.y, "Fixed footer")
		check(frame.forward.global_position.y + frame.forward.size.y <= viewport.y, "Footer on screen")
		if step.id != "sheet":
			var list = frame.stats.get_child(0)
			check(list.get_child_count() == 13, "Six abilities and five derived stats")
			for stat_row in list.get_children():
				check(frame.stats.get_global_rect().encloses(stat_row.get_global_rect()), "No overflow in " + stat_row.get_child(0).text)
			check(frame.stats.global_position.y + frame.stats.size.y <= main.scroll.global_position.y,"Stats clear of choices")
		if step.id == "race":
			var original_cards = main.box.get_child(0)
			for target in [1,0,1,1,0]:
				var cards = main.box.get_child(0)
				await tap_card(cards.get_child(target))
				check(creator.stage == "race" and creator.c.race == ["human","hill"][target],"Hit test race card " + str(target))
				check(is_instance_valid(original_cards) and original_cards == main.box.get_child(0),"Keep the race picker mounted")
				for card in main.box.get_child(0).get_children().slice(0,2):
					check(card.is_visible_in_tree() and not card.disabled and main.scroll.get_global_rect().encloses(card.get_global_rect()),"Both cards remain available")
			await tap_card(frame.arrows[1])
			await tap_card(original_cards.get_child(2))
			check(creator.c.race == "high" and creator.stage=="race","Browse next pair")
			await tap_card(frame.arrows[0])
			var old_region = frame.avatar.head.region_rect
			main.box.get_child(0).get_child(1).pressed.emit()
			check(creator.c.race == "hill" and frame.avatar.head.region_rect != old_region,"Portrait switches")
			var rows = frame.stats.get_child(0)
			check(rows.get_child(3).get_child(2).text == "(+2)" and rows.get_child(1).get_child(2).text == "", "Only dwarf bonuses shown")
			check(creator.stage == "race" and frame.steps.get_child(1).disabled,"Wait for Next")
			var traits = main.box.get_child(1)
			check(traits.get_child(0).text == "Darkvision","Named traits")
			traits.get_child(0).pressed.emit()
			check("60 feet" in main.box.get_child(2).text,"Trait explanation")
			frame.forward.pressed.emit()
			var totals = frame.stats.get_child(0)
			for n in range(1,7):
				check(totals.get_child(n).get_child_count() == 2,"Only totals after Race")
				var tint = totals.get_child(n).get_child(1).get_theme_color("font_color")
				check(tint == (Color("b5e580") if n in [3,5] else frame.IVORY),"Dwarf boosts only")
			var lowered = creator.rules.calculate(creator.c)
			lowered.stats.STR -= 1
			frame.populate_stats(lowered)
			check(frame.stats.get_child(0).get_child(1).get_child(1).get_theme_color("font_color") == Color("ed9984"),"Reduced score")
			frame.back.pressed.emit()
			main.box.get_child(0).get_child(0).pressed.emit()
			check(creator.stage == "race" and creator.c.race == "human","Switch back without advancing")
			frame.forward.pressed.emit()
			check(creator.stage == "background","Next advances")
			frame.back.pressed.emit()
			rows = frame.stats.get_child(0)
			for n in range(1,7):
				check(rows.get_child(n).get_child(2).text == "(+1)", "Human bonuses refresh")
	creator.go("race")
	await process_frame
	await process_frame
	for kind in ["race","background","class"]:
		if kind != "race":
			await tap_card(creator.banner.forward)
		await process_frame
		check(creator.stage == kind,"Navigate into " + kind)
		var cards = main.box.get_child(0)
		for target in [1,0,1]:
			var card = cards.get_child(target)
			check(main.scroll.get_global_rect().encloses(card.get_global_rect()),"Visible " + kind)
			await tap_card(card)
			check(creator.stage == kind and creator.c[kind] == creator.rules.options(kind,creator.c)[target].id,"Select " + kind)
			check(cards == main.box.get_child(0),"Stable card grid")
			await check_trait_layout(main)
		var before = main.box.get_child(2).text
		await tap_card(main.box.get_child(1).get_child(0))
		check(main.box.get_child(2).text != before,"Show trait explanation")
	main.creator.banner.menu.pressed.emit()
	check(main.page == main.LIBRARY, "Return")

func check_pager(main):
	var editor = main.creator
	var pack_data = editor.rules.pack
	for i in 3:
		var extra = editor.rules.items.acolyte.duplicate(true)
		extra.id = "test_" + str(i)
		extra.name = "Test " + str(i)
		editor.rules.items[extra.id] = extra
		pack_data.entries.append(extra)
	editor.c.background = "seeker"
	editor.go("background")
	await process_frame
	await process_frame
	var pager = editor.banner.arrows
	var last = editor.option_buttons.size()-1
	await tap_card(pager[0])
	check(editor.page_index == floori(last/2.0) and editor.c.background == "seeker","Browse without selecting")
	await tap_card(main.box.get_child(0).get_child(last))
	check(editor.c.background == "test_2","Choose from partial last page")
	await tap_card(pager[1])
	check(editor.page_index == 0,"Wrap to first page")
	await tap_card(main.box.get_child(0).get_child(0))
	check(editor.c.background == "acolyte","Return to original catalog")
	for i in 3:
		pack_data.entries.pop_back()
		editor.rules.items.erase("test_" + str(i))

func check_storage(main):
	main.creator.c.name = "Test hero"
	main.show_page(main.LIBRARY)
	check(main.storage.records().size()==1 and main.storage.records()[0].status=="draft","Leaving keeps a draft")
	var open = main.box.find_children("*","Button",true,false).filter(func(n):return n.text=="Open")
	check(open.size() == 1, "Draft listed")
	if open.size():
		open[0].pressed.emit()
		check(main.creator.stage == "sheet" and main.creator.c.name == "Test hero","Reopen saved choices")
	await check_library(main,main.storage)

func check_units(main):
	var ui = main.creator
	var rules = ui.rules
	var plan = rules.unit
	var c = rules.c
	c.name = "Storm Guard"
	for job in rules.options("class",c):
		c["class"] = job.id
		c.level = 20
		for step in plan.unlocked(c):
			check(step.pool.size()>=2,"Choices for "+job.id)
			plan.assign(c,step,step.pool[0].id)
		for n in range(1,21):
			c.level = n
			var steps = plan.unlocked(c)
			check(steps.size()==job.get("slots",[])[n-1].size() if job.has("slots") else steps.is_empty(),"Unlocks "+job.id)
			check(plan.current(c)==(steps.back().pool[0].id if steps.size() else ""),"Primary "+job.id)
			check(plan.issues(c).is_empty()==(n==20),"Level gate")
	c["class"] = "wizard"
	c.attacks = {}
	c.level = 1
	ui.go("attacks")
	var panel = main.box.get_child(0)
	panel.grid.get_child(0).pressed.emit()
	var first = plan.current(c)
	ui.banner.level_bar.get_child(2).pressed.emit()
	ui.banner.level_bar.get_child(2).pressed.emit()
	check(plan.current(c)==first and plan.issues(c).size()==2,"Previous attack until replacement")
	panel = main.box.get_child(0)
	panel.grid.get_child(1).pressed.emit()
	var second = plan.current(c)
	check(first!=second and plan.schedule(c).size()==2,"Replace primary")
	ui.save()
	var record = main.storage.records()[0]
	check(record.status=="complete" and record.primary_attack==second,"Saved with the chosen attack")
	main.open_draft(record)
	await process_frame
	ui = main.creator
	c = ui.c
	rules = ui.rules
	check(ui.stage=="sheet" and rules.unit.current(c)==second,"Restored unit")
	c.level = 2
	check(rules.unit.current(c)==first,"Earlier attack restored")
	record.choices.attacks.wizard["1"] = "unknown"
	check(Heroes.restore(record,rules.pack)==null,"Invalid primary rejected")
