extends SceneTree
## Checks of the unit builder: godot --headless --path . -s tests/creator.gd -- <parts, or nothing for all>

const Storage = preload("res://creator/core/storage.gd")
const Heroes = preload("res://creator/core/heroes.gd")
const Rules = preload("res://creator/core/rules.gd")
const Avatar = preload("res://creator/ui/avatar.gd")
const Files = preload("res://creator/core/unit_file.gd")
const Builds = preload("res://scripts/builds.gd")
const Perks = preload("res://scripts/perks.gd")
const Gear = preload("res://scripts/gear.gd")
const VIEWS := {"wide": Vector2i(1600, 720), "short": Vector2i(1280, 720), "tablet": Vector2i(1280, 960)}
var pack := Storage.read("res://creator/content/units.json")
var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		push_error(what)
		failures += 1


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var wanted := Array(OS.get_cmdline_user_args())
	for part in ["rules", "records", "looks", "library"] + VIEWS.keys() if wanted.is_empty() else wanted:
		if VIEWS.has(part):
			await pages(VIEWS[part])
		else:
			await call(part)
	print("Creator checks completed. Failures = ", failures)
	quit(failures)


func again(data):
	return JSON.parse_string(JSON.stringify(data))


func frames(n := 3) -> void:
	for i in n:
		await process_frame


func rules() -> void:
	check(Perks.SPECIAL.size() == 36 and pack.unit_attacks.size() == 98, "roster")
	var r = Rules.new(pack)
	check(r.options("class").size() == 12 and r.options("race").size() == Perks.RACES.size() and r.options("background").size() == Perks.ORIGINS.size(), "every bonus belongs to someone")
	var portraits := {}
	for job in r.options("class"):
		r.c["class"] = job.id
		r.settle()
		check(r.options("specialty").size() == 3 and r.c.gear == Gear.tidy(r.c.gear, job.id), "choices of " + job.id)
		for kind in ["specialty", "focus"]:
			for e in r.options(kind):
				check(e.detail.length() > 8 and not "{" in e.detail, "text of " + e.name)
		for e in r.options("specialty"):
			var slot := Vector2i(e.sheet, e.portrait)
			check(not portraits.has(slot), "own picture for " + e.name)
			portraits[slot] = true
		for tier in r.tiers():
			check(tier.pool.any(func(a): return a.id == r.chosen(tier)), "a spell is suggested for %s %d" % [job.id, tier.level])
		var shown := {}
		for focus in Perks.FOCUS:
			r.c.focus = focus
			shown[focus] = r.shown()
		check(int(shown.tough.Health) > int(shown.balanced.Health) and int(shown.tough.Physical) > int(shown.balanced.Physical), "Tough is tougher " + job.id)
		check(int(shown.swift.Speed) > int(shown.balanced.Speed) and int(shown.deadly.Damage) >= int(shown.balanced.Damage) and not shown.values().any(func(x): return x.Damage in ["0", "None"]), "Swift and Deadly show " + job.id)
	# What the builder promises is what fights.
	for i in 150:
		r = Rules.new(pack)
		r.roll()
		var asset = again(Files.package(Heroes.make(r, "hero_test", "complete"), pack))
		var made: Dictionary = Builds.parse(asset).build
		var real: Dictionary = Builds.stats(made, 20)
		var said: Dictionary = r.shown()
		check(str(real.hp) == said.Health and "%d%%" % roundi(real.guard[0] * 100) == said.Physical and "%d%%" % roundi(real.guard[1] * 100) == said.Magical and "%d%%" % roundi(real.speed / 2.2 * 100) == said.Speed, "same numbers %s %s" % [said, r.c])
		check(made.max_level == 20 and made.plan.size() == r.tiers().size() and made.unknown.is_empty() and made.special == r.c.specialty and made.gear == r.c.gear, "whole unit arrives")
	var text := FileAccess.get_file_as_string("res://creator/content/units.json").to_lower()
	for word in ["srd", "saving throw", "proficien", "strength", "dexterity", "constitution", "intelligence", "wisdom", "charisma", "1d", "cantrip", "subclass"]:
		check(not word in text, "no old rules text: " + word)


func records() -> void:
	var r = Rules.new(pack)
	r.c.merge({"class": "sorcerer", "specialty": "wildspark", "focus": "deadly", "name": "New"}, true)
	r.settle()
	var record = again(Heroes.make(r, "hero_new", "draft"))
	var back = Heroes.restore(record, pack)
	check(back != null and back.c == r.c, "a unit survives saving")
	for bad in [["specialty", "acolyte"], ["specialty", 4], ["race", "fighter"], ["race", 3], ["gear", "none"], ["gear", 3], ["gear", {"main": 4}], ["focus", "lucky"], ["name", 4], ["attacks", []], ["attacks", {"sorcerer": {"1": "spell_wish"}}], ["look", 3], ["show_weapon", "no"]]:
		var broken: Dictionary = record.duplicate(true)
		broken.choices[bad[0]] = bad[1]
		check(Heroes.restore(broken, pack) == null, "reject " + str(bad))
	# From before focuses, and from before specialties.
	var old: Dictionary = record.duplicate(true)
	old.version = 3
	old.choices.erase("focus")
	old.choices.gear = "sorcerer_kit1"
	old.choices.merge({"level": 6, "scores": [15, 14, 13, 12, 10, 8], "increases": ["CHA"], "attacks": {"sorcerer": {"1": "spell_magic_missile"}}}, true)
	back = Heroes.restore(old, pack)
	check(back != null and back.c.focus == "balanced" and not back.c.has("scores") and back.progression().size() == 9 and back.progression()[0].attack == "spell_magic_missile", "version 3 opens, keeps its spells and gets the missing ones")
	check(back.c.gear.main == "dagger" and back.c.gear.off == "spell_book", "and its gear by the new names")
	old.merge({"ruleset": "srd.2014", "version": 2}, true)
	old.choices.erase("specialty")
	old.choices.subclass = "path.champion"
	back = Heroes.restore(old, pack)
	check(back != null and Perks.SPECIAL[back.c.specialty][0] == "sorcerer" and not back.c.has("subclass"), "version 2 opens")
	old.version = 99
	check(Heroes.restore(old, pack) == null, "reject an unknown version")
	# A ZIP from before focuses fights as it always did: nothing from its gear.
	check(not Perks.of("firebrand", "human", "acolyte", "", "knife").has("quick") and Perks.of("firebrand", "human", "acolyte", "swift", "knife").quick > 0.2, "gear bonuses come with a focus")


func looks() -> void:
	var r = Rules.new(pack)
	var avatar := Avatar.new()
	root.add_child(avatar)
	avatar.size = Vector2(300, 500)
	for race in Avatar.STANDARD_FEATURES:
		r.c.race = race
		for job in r.options("class"):
			r.c["class"] = job.id
			for fit in Avatar.FITS:
				for suit in Avatar.LAYERS:
					r.c.look = {"fit": fit, "suit": suit}
					avatar.apply(r.c)
					check(Avatar.allowed(avatar.look.suit, job.id) and avatar.body.texture != null, "outfit %s %s %s" % [race, job.id, suit])
	r.c.look = {"head": "unknown"}
	check(Avatar.resolve(r.c).head != "unknown", "unknown art falls back")
	avatar.queue_free()


func open_app():
	var app = load("res://creator/ui/main.tscn").instantiate()
	app.storage = Storage.new("user://test_%d" % OS.get_process_id())   # never the real units
	root.add_child(app)
	return app


func close_app(app) -> void:
	var folder: String = app.storage.root
	app.queue_free()
	for f in DirAccess.get_files_at(folder + "/characters"):
		DirAccess.remove_absolute(folder + "/characters/" + f)
	DirAccess.remove_absolute(folder + "/characters")
	DirAccess.remove_absolute(folder)
	await frames()


func library() -> void:
	var app = open_app()
	var store = app.storage
	var told := []
	app.saved.connect(func(record): told.append(record.name))
	app.open_unit({})
	app.leave()
	check(store.records().is_empty(), "looking around leaves nothing behind")
	app.open_unit({})
	app.builder.pick("class", "rogue")
	app.save()
	check(told == ["Nightblade"] and store.records().size() == 1 and store.records()[0].status == "complete" and app.library != null, "a unit without a name takes its specialty's")
	app.open_unit(store.records()[0])
	app.builder.c.name = "Alara"
	app.leave()
	check(told == ["Nightblade", "Alara"] and store.records().size() == 1, "leaving updates a saved unit")
	app.library.copy(store.records()[0])
	await frames()
	check(store.records().size() == 2 and store.records().any(func(x): return x.name == "Alara copy" and x.status == "draft"), "copy")
	app.random()
	app.random()
	app.leave()
	check(store.records().size() == 3 and told.size() == 2, "a random unit is kept, but only the last")
	var gone := []
	app.removed.connect(func(id): gone.append(id))
	var first: Dictionary = store.records()[0]
	app.library.remove_record(first)
	check(gone == [first.id] and store.records().size() == 2, "delete only that one")
	check(store.remove_record("../unsafe") == ERR_INVALID_PARAMETER, "no path escapes")
	await close_app(app)


## Every step of every class has to fit without scrolling, and nothing may stick out.
func pages(view: Vector2i) -> void:
	root.size = view
	root.content_scale_size = Vector2i.ZERO
	var app = open_app()
	app.open_unit({})
	await frames()
	var ui = app.builder
	for race in ["human", "dragonborn", "half_orc", "tiefling"]:
		ui.c.race = race
		for job in ui.rules.options("class") if race == "human" else ui.rules.options("class").slice(0, 2):
			ui.go("class")
			ui.pick("class", job.id)
			check(ui.steps().has("spells") == job.has("tiers"), "spell step for " + job.id)
			for step in ui.steps():
				ui.go(step)
				if step == "gear":
					for slot in Gear.SLOTS:
						ui.slot = slot
						ui.go("gear")
						for item in Gear.options(slot, job.id, ui.c.gear.main):
							ui.wield(item)
							check(ui.c.gear[slot] == item and ui.info.get_theme_font("font").get_multiline_string_size(ui.info.text, HORIZONTAL_ALIGNMENT_LEFT, view.x - 580.0, 16).y <= 72, "takes " + item)
						await frames()
						for b in ui.page.get_child(0).get_children():
							var inside: Control = b.get_child(0)
							check(inside.get_combined_minimum_size().y + 10 <= b.size.y, "text fits its card: %s (%d of %d)" % [b.get_meta("item"), inside.get_combined_minimum_size().y, b.size.y])
					ui.slot = "main"
				if step == "spells":
					for tier in ui.rules.tiers():
						for a in tier.pool:
							ui.cast(tier, a.id)
							var font: Font = ui.info.get_theme_font("font")
							check(font.get_multiline_string_size(ui.info.text, HORIZONTAL_ALIGNMENT_LEFT, view.x - 580.0, 16).y <= 96, "description fits: " + ui.info.text)
				await frames()
				var at := "%s %s %s %s" % [view, race, job.id, step]
				check(step == "gear" or ui.page.size.y <= ui.scroll.size.y + 0.5, "no scrolling on %s (%d of %d)" % [at, ui.page.size.y, ui.scroll.size.y])
				check(app.frame.size.x <= view.x and app.frame.size.y <= view.y, "fits %s %s" % [at, app.frame.size])
				check(ui.marks.filter(func(m): return m[1].call()).size() >= 1, "something is chosen on " + at)
	for i in 7:
		app.random()
		app.keep()
	app.show_library()
	await frames()
	check(app.frame.size.x <= view.x and app.frame.size.y <= view.y, "library fits")
	await close_app(app)
