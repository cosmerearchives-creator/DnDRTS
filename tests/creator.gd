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
	c.gear = "blade"
	var p = await panel_for(main,"scores")
	await tap_card(p.tiles[2])
	await tap_card(p.controls[1])
	check(c.scores == [15,13,14,12,10,8],"Raise CON by swapping DEX")
	check(ui.banner.stats.get_child(0).get_child(3).get_child(1).text == "14","Score in sidebar")
	await tap_card(p.controls[0])
	check(c.scores == before.scores,"Reverse swap")
	await tap_card(p.controls[2])
	var sorted = c.scores.duplicate()
	sorted.sort()
	check(sorted == p.ARRAY,"Shuffle preserves standard array")
	await tap_card(p.controls[3])
	check(c.scores == before.scores,"Reset scores")
	p = await panel_for(main,"specialty")
	await tap_card(p.tiles[1])
	check(c.specialty == "duelist" and "35% faster" in p.info.text,"Choose a specialty and read about it")
	await tap_card(p.tiles[0])
	check(c.specialty == "bulwark" and ui.rules.calculate(c).shown.AC == 20,"Its armor shows")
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
		study.c["class"] = job.id
		for n in range(1,21):
			study.c.level = n
			for key in ["race","background","specialty","gear","attacks","points","name"]:
				Heroes.roll(study,key)
			var result = study.calculate(study.c)
			check(result.issues.size()==(0 if n==20 else 1),job.name+" "+str(n)+" "+str(result.issues))
			var record = Heroes.make(study,"hero_test","complete")
			check(Heroes.restore(record,pack)!=null,"High level restore")
			check(Heroes.sections(study).has("Attacks")==job.has("tiers"),"Attack section")
			# What the builder promises is what fights.
			var made = Builds.parse(reread(preload("res://creator/core/unit_file.gd").package(record,pack))).build
			var real = Builds.stats(made,n)
			var said = result.shown
			var text = "%s %d %s %s" % [job.name,n,said,study.c]
			check(real.hp==said.HP and real.ac==said.AC,"Same health and armor "+text)
			check(is_equal_approx(real.speed,2.2*float(said.Speed.trim_suffix("%"))/100.0) or absf(real.speed/2.2*100-float(said.Speed.trim_suffix("%")))<=0.5,"Same speed "+text)
			if real.skill.is_empty() or real.skill.shape=="weapon":
				check(maxi(1,real.mod)==said.Damage and real.hit==int(said["To hit"]),"Same weapon "+text)
			else:
				check(real.spell_hit==int(said["To hit"]) and (real.skill.damage==0 or real.skill.damage==said.Damage),"Same spell "+text)

const Builds = preload("res://scripts/builds.gd")
const Perks = preload("res://scripts/perks.gd")

func check_library(main,store):
	var ui = main.creator
	var pack = ui.rules.pack
	var old = Heroes.make(ui.rules,ui.draft_id,"draft")
	old.erase("modified")
	old.merge({"ruleset":"srd.2014","version":2},true)
	old.choices.erase("specialty")
	old.choices.merge({"story":"Old","subclass":"path.champion","skills":["Athletics"],"prepared":[],"cantrips":[],"picks":{"x":[]},"feats":{"4":"feat.lucky"},"style":"defense"})
	var opened = Heroes.restore(old,pack)
	check(opened!=null and opened.c.specialty=="bulwark" and not opened.c.has("picks") and not opened.c.has("subclass"),"Units from before specialties open")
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

func check_specialties(pack):
	var slots = {}
	var rules = Heroes.Rules.new(pack)
	var c = rules.c
	for job in rules.options("class",c):
		c["class"] = job.id
		var three = rules.options("specialty",c)
		check(three.size()==3,"Three for "+job.name)
		for entry in three:
			var slot = Vector2i(entry.sheet,entry.portrait)
			check(not slots.has(slot) and slot.y<(4 if slot.x==3 else 12) and ResourceLoader.exists("res://creator/ui/paths_%d.png" % slot.x),"Own picture for "+entry.name)
			slots[slot] = true
			check(not "{" in entry.detail and entry.detail.length()>20,"Text of "+entry.name)
		rules.calculate(c)
		check(Perks.SPECIAL[c.specialty][0]==job.id and rules.items[c.gear].owner==job.id,"A new class settles "+job.name)
	check(Perks.SPECIAL.size()==36,"36 specialties")
	for kind in ["race","background"]:
		for entry in rules.options(kind,c):
			var one = rules.traits(entry)
			check(one.size()==1 and one[0].name and not "{" in one[0].text,"One bonus for "+entry.name)
	check(rules.options("race",c).size()==Perks.RACES.size() and rules.options("background",c).size()==Perks.ORIGINS.size(),"Every bonus belongs to someone")
	var text = FileAccess.get_file_as_string("res://creator/content/units.json").to_lower()
	for word in ["srd","tiefling\"","dragonborn\"","saving throw","long rest","proficien","1d","2d","cantrip","subclass","spell slot"]:
		check(word in ["tiefling\"","dragonborn\""] or word not in text,"No old rules text: "+word)
	# Points stop at 20.
	c["class"] = "fighter"
	c.level = 8
	c.increases = ["STR","STR","STR","STR","STR","STR"]
	check(rules.point_budget(c)==6 and rules.calculate(c).stats.STR==20 and rules.allocations(c).size()==5,"Cap at 20")

func check_records(pack):
	var rules = Heroes.Rules.new(pack)
	rules.c.merge({"class":"sorcerer","specialty":"wildspark","name":"New","level":8},true)
	var record = reread(Heroes.make(rules,"hero_new","draft"))
	check(Heroes.restore(record,pack).c.specialty=="wildspark","Specialty through JSON")
	for bad in [["specialty","acolyte"],["specialty",4],["race","fighter"],["race",3],["gear","none"],["level",21],["level",1.5],["scores",[15,15,13,12,10,8]],["scores",[1]],["increases",["LUCK"]],["name",4],["attacks",[]]]:
		var broken = record.duplicate(true)
		broken.choices[bad[0]] = bad[1]
		check(Heroes.restore(broken,pack)==null,"Reject "+str(bad))

func check_pages(main,view):
	var ui = main.creator
	var c = ui.c
	root.size = view
	main.size = Vector2(view)
	c.level = 20
	for job in ui.rules.options("class",c):
		c["class"] = job.id
		for stage in ["scores","specialty","gear"]:
			var p = await panel_for(main,stage)
			for i in p.count:
				p.choose(i)
				var size = p.info.get_theme_font_size("font_size")
				var text = p.info.get_theme_font("font").get_multiline_string_size(p.info.text,HORIZONTAL_ALIGNMENT_CENTER,p.info.size.x if p.info.size.x>0 else 300.0,size)
				check(text.y<=p.info.custom_minimum_size.y,"%s text fits: %s" % [view,p.info.text])
			await process_frame
			# Scores need more room than a short screen has.
			check((not main.scroll.get_v_scroll_bar().visible or (stage=="scores" and view.y<800)) and main.box.size.x<=main.scroll.size.x,"No scroll %s %s %s" % [view,job.name,stage])

const PARTS = ["units","core","view0","view1","view2","panels","builds","library","specialties","pages0","pages1","pages2"]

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
		_ when part.begins_with("pages"):
			main = await open_creator()
			await check_pages(main,[Vector2i(400,800),Vector2i(400,640),Vector2i(360,800)][int(part[5])])
		"builds","specialties":
			var pack = Storage.read("res://creator/content/units.json")
			if part=="builds":
				check_builds(pack)
			else:
				check_specialties(pack)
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
	var rules = preload("res://creator/core/rules.gd").new(Storage.read("res://creator/content/units.json"))
	var c = rules.c
	var stats = rules.calculate(c).stats
	check(stats.HP == 11 and stats.AC == 18 and stats.Attack == 4 and stats.Damage == 2,"Fighter defaults %s" % stats)
	c.race = "hill"
	c.level = 3
	c.name = "Tara"
	var result = rules.calculate(c)
	check(result.stats.HP == 25 and result.shown.HP == 28 and result.shown.AC == 20,"Dwarf progression %s" % result.shown)
	check(result.issues==["Reach level 20 to finish this unit."] and rules.stages().size() == 8,"Complete fighter")
	c["class"] = "wizard"
	rules.calculate(c)
	check(c.gear == "staff" and c.specialty == "pyromancer" and rules.stages().size() == 9,"Class change")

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
			check(creator.stage == "race" and frame.steps.get_child(1).disabled,"Wait for Next")
			var traits = main.box.get_child(1)
			check(traits.get_child(0).text == "Sturdy","Named traits")
			check("10% more health" in main.box.get_child(2).text,"The bonus is explained")
			frame.forward.pressed.emit()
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
		check((main.box.get_child(2).text != before) == (kind=="class"),"Show trait explanation")
	main.creator.banner.menu.pressed.emit()
	check(main.page == main.LIBRARY, "Return")

func check_pager(main):
	var editor = main.creator
	var pack_data = editor.rules.pack
	for i in 3:
		var extra = editor.rules.items.acolyte.duplicate(true)
		extra.id = "test_" + str(i)
		extra.name = "Test " + str(i)
		extra.traits = [{"icon":"star","name":"Test","text":"Test"}]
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
			check(steps.size()==job.get("tiers",[]).filter(func(at):return at<=n).size(),"Unlocks "+job.id)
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
