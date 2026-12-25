extends SceneTree
## godot --headless --path . -s tests/run.gd -- [test names...]   (no names = all)

const Data = preload("res://scripts/data.gd")
const Sim = preload("res://scripts/sim.gd")
const Builds = preload("res://scripts/builds.gd")
const Skills = preload("res://scripts/skills.gd")
const Realms = preload("res://scripts/realms.gd")
const Rival = preload("res://scripts/rival.gd")
const DT := 1.0 / 30.0

var failures := 0


func _initialize() -> void:
	var names := OS.get_cmdline_user_args()
	for m in get_method_list():
		var n: String = m.name
		if n.begins_with("test_") and (names.is_empty() or n.trim_prefix("test_") in names):
			var before := failures
			call(n)
			print("%s %s" % ["PASS" if failures == before else "FAIL", n])
	quit(1 if failures > 0 else 0)


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("   failed: ", what)


func run(s, seconds: float, until: Callable = Callable()) -> void:
	for i in int(seconds / DT):
		s.tick(DT)
		if until.is_valid() and until.call():
			return


## Player hall and a far-off enemy hut, nothing else.
func arena():
	var s = Sim.new(3)
	s.add_building("hall", 0, Vector2i(5, 5))
	s.add_building("stronghold", 1, Vector2i(58, 58))
	s.next_raid = INF
	return s


func test_dnd_numbers() -> void:
	for id in Skills.ROWS.keys() + Skills.MARTIAL.keys():
		check(Skills.TEXT.has(id), "described: " + id)
	check(Skills.average([8, 6]) == 28 and Skills.average([1, 8]) == 5 and Skills.average([0, 0]) == 0, "dice count as their average")
	var field = Sim.new(5)
	var caster = field.add_unit("fighter", 5, 0, Vector2(30, 30))
	var dummy = field.add_unit("giant", 0, 1, Vector2(31, 30))
	var seen := {}
	for i in 200:
		dummy.hp = 5000
		field._strike(caster, dummy, {"dice": [4, 6], "mod": 2}, "shot")
		seen[5000 - dummy.hp] = true
	check(seen.keys() == [16], "every attack hits, for the same damage %s" % [seen.keys()])
	check(Data.stats("warlock", 4).attacks == 1 and Data.stats("warlock", 5).attacks == 2, "eldritch blast beams")
	check(Data.stats("wizard", 5).dice == [2, 8], "cantrips grow at level 5")
	check(Data.stats("fighter", 5).attacks == 2, "extra attack")


func test_training() -> void:
	var s = arena()
	s.gold = 100000
	var b = s.add_building("shrine", 0, Vector2i(12, 5))
	s.add_building("house", 0, Vector2i(5, 12))
	var group: Array = []
	for i in 7:
		group.append(s.add_unit("commoner", 0, 0, Vector2(10 + i, 12)))
	check(s.order_train(group, b, "warlock") == 7, "all commoners accepted")
	run(s, 10.0, func(): return b.trainees.size() == 5)
	check(b.trainees.size() == 5, "five slots fill, got %d" % b.trainees.size())
	run(s, 60.0)
	check(group.all(func(u): return u.kind == "warlock" and u.level == 3 and u.inside == null), "tier 1 stops at level 3, including those who queued")
	check(s.upgrade(b), "upgrade starts")
	run(s, 16.0)
	check(b.tier == 2 and b.target_level == 6, "tier 2 raises target")
	s.upgrade(b)
	run(s, 16.0)
	var gold_before: int = s.gold
	s.order_train([group[0]], b)
	run(s, 90.0, func(): return group[0].level == 10)
	check(group[0].level == 10 and group[0].stats.attacks == 2, "level 10 warlock with two beams")
	check(gold_before - s.gold == 30 * (4 + 5 + 6 + 7 + 8 + 9 + 10), "training cost")
	var fighter = s.add_unit("fighter", 1, 0, Vector2(12, 12))
	check(s.order_train([fighter], b) == 0, "fighters cannot join the shrine")


func test_schools() -> void:
	var taught: Array = []
	for kind in Data.BUILDINGS:
		taught += Data.BUILDINGS[kind].get("teaches", [])
	check(taught.size() == 12 and Data.CLASSES.keys().all(func(k): return taught.count(k) == 1), "each class is taught in exactly one place")
	var s = arena()
	s.gold = 100000
	s.add_building("house", 0, Vector2i(5, 12))
	s.add_building("house", 0, Vector2i(5, 16))
	var x := 8
	for kind in ["barracks", "range", "shrine"]:
		var b = s.add_building(kind, 0, Vector2i(x, 5))
		x += 6
		for c in b.def.teaches:
			s.order_train([s.add_unit("commoner", 0, 0, Vector2(x, 10))], b, c)
	run(s, 80.0, func(): return s.units.all(func(u): return u.level == 3))
	check(Data.CLASSES.keys().all(func(k): return s.units.any(func(u): return u.kind == k and u.level == 3)), "all twelve classes can be trained")


func test_housing() -> void:
	var s = arena()
	s.add_building("shrine", 0, Vector2i(12, 5))
	var before: Vector2i = s.housing()
	check(before == Vector2i(10, 8) and s.work_rate() == 1.0, "the hall houses the first workers")
	for i in 30:
		s.add_unit("fighter", 1, 0, Vector2(15 + i % 6, 15 + floori(i / 6.0)))
	check(s.housing() == before, "an army needs no housing")
	s.add_building("barracks", 0, Vector2i(16, 5))
	check(s.work_rate() == 0.5, "too few homes means half speed")
	s.add_building("house", 0, Vector2i(20, 5))
	check(s.work_rate() == 1.0, "cottages fix it")


## Every class fights the same orcs beside two fighters, and uses its own tricks.
func test_classes() -> void:
	var tricks := {"cleric": "heal", "paladin": "smite", "monk": "stun", "wizard": "fireball", "druid": "lightning", "bard": "inspire", "sorcerer": "shot", "ranger": "arrow", "rogue": "arrow", "warlock": "eldritch"}
	for kind in Data.CLASSES:
		var s = arena()
		var seen := {}
		for i in 4:
			s.add_unit(kind, 6, 0, Vector2(20, 20 + i))
		for i in 2:
			s.add_unit("fighter", 6, 0, Vector2(21, 21 + i)).hp = 25  # someone to heal
		for i in 8:
			s.add_unit("orc", 0, 1, Vector2(30 + i % 2, 19 + floori(i / 2.0)))
		s.order_move(s.units.filter(func(u): return u.team == 0), Vector2(30, 21), true)
		var took := 0.0
		while took < 60.0 and s.units.any(func(u): return u.team == 1) and s.units.any(func(u): return u.team == 0):
			s.tick(DT)
			took += DT
			for e in s.effects:
				seen[e.type] = true
			if kind == "barbarian" and s.units.any(func(u): return u.raging > s.time):
				seen["rage"] = true
		var left: int = s.units.filter(func(u): return u.team == 0).size()
		print("   %-10s %4.1f s, %d of 6 left" % [kind, took, left])
		check(not s.units.any(func(u): return u.team == 1), kind + "s beat the orcs")
		check(seen.has(tricks.get(kind, "rage" if kind == "barbarian" else "melee")), kind + " uses its ability")


func a_build(kind: String, attack: String, from: int, level: int = 20) -> Dictionary:
	return Builds.parse({"format": "character-creator-rts-unit", "schema": 1, "stats": {"HP": 8 * level, "AC": 13, "Attack": 11, "Damage": 5, "Spell attack": 11, "Speed": 30, "Proficiency": 6},
		"unit": {"id": "hero_test", "name": "Test", "choices": {"class": kind, "level": level, "gear": "blade"}, "progression": [{"level": from, "tier": 1, "attack": attack}]}}).build


func test_builds() -> void:
	var r := Builds.read("res://builds/hero_d023f40a2006284dd751.zip")
	check(r.error == "", "the exported ZIP opens: " + r.error)
	var b: Dictionary = r.build
	check(b.name == "Missile Wizard" and b.kind == "wizard" and b.max_level == 20 and b.portrait != null, "name, class, level and portrait")
	var top := Builds.stats(b, 20)
	check(top.hp == 142 and top.guard == [0.0, 0.3, 0.1], "level 20 matches the creator (hp %d, resists %s)" % [top.hp, top.guard])
	check(Builds.stats(b, 1).hp == 9, "level 1 health is a d6 plus 3 (%d)" % Builds.stats(b, 1).hp)
	check(Builds.stats(b, 1).skill.name == "Seeking Motes" and Builds.stats(b, 1).skill.count == 3, "three missiles at level 1")
	check(Builds.stats(b, 16).skill.count == 10 and top.skill.name == "Falling Stars", "ten at level 16, then Falling Stars")
	var folder := "user://test_builds"
	check(Builds.add("res://builds/hero_d023f40a2006284dd751.zip", folder).error == "", "import saves it")
	check(Builds.load_all(folder).has(b.id), "and it is there next time")
	Builds.remove(b.id, folder)
	check(Builds.load_all(folder).is_empty(), "until removed")
	check(Builds.add("res://project.godot", folder).error != "", "other files are refused")
	check(DirAccess.get_files_at(folder).is_empty(), "and leave nothing behind")
	DirAccess.remove_absolute(folder)
	for bad in [null, [], {}, {"format": "character-creator-rts-unit", "schema": 1}, {"format": "character-creator-rts-unit", "schema": 1, "unit": {"id": "../x", "choices": {"class": "wizard"}}},
			{"format": "character-creator-rts-unit", "schema": 1, "unit": {"id": "x", "choices": {"class": "pirate"}}}]:
		check(Builds.parse(bad).error != "", "refuses %s" % str(bad).left(60))
	var odd := Builds.parse({"format": "character-creator-rts-unit", "schema": 1, "stats": "no", "unit": {"id": "x", "choices": {"class": "monk", "level": "9"}, "progression": [3, {"attack": "spell_new"}]}})
	check(odd.error == "" and odd.build.unknown == ["spell_new"] and Builds.stats(odd.build, 1).hp > 0, "unknown attacks are reported, not fatal")


func test_buying_builds() -> void:
	var s = arena()
	s.gold = 100000
	var b: Dictionary = Builds.read("res://builds/hero_d023f40a2006284dd751.zip").build
	s.builds[b.id] = b
	check(not s.queue_recruit(b.id), "a wizard needs an Arcane Circle")
	var school = s.add_building("shrine", 0, Vector2i(12, 5))
	s.add_building("house", 0, Vector2i(5, 12))
	for i in 3:
		check(s.queue_recruit(b.id), "buy one")
	run(s, 60.0, func(): return s.units.size() == 3 and s.units.all(func(u): return u.level == 3))
	check(s.units.size() == 3 and s.units.all(func(u): return u.kind == "wizard" and u.level == 3 and u.build.id == b.id), "three Missile Wizards walk in and train by themselves")
	check(s.units[0].title() == "Missile Wizard  Lv 3", "and carry its name")
	for i in 4:
		s.upgrade(school)
		run(s, 16.0)
	check(school.cap() == 20, "the top school teaches to level 20")
	s.order_train([s.units[0]], school)
	run(s, 280.0, func(): return s.units[0].level == 20)
	check(s.units[0].level == 20 and s.units[0].max_hp == 142 and s.units[0].stats.skill.name == "Falling Stars", "level 20 swaps in Falling Stars")
	var short = s.add_unit("commoner", 0, 0, Vector2(12, 12))
	short.build = a_build("wizard", "spell_fireball", 5, 6)
	s.order_train([short], school)
	run(s, 120.0, func(): return short.level == 6 and short.inside == null)
	check(short.level == 6 and not s.can_train(short, school), "a build exported at level 6 stops there")


## Four of each attack's users, at the level they get it, against ten orcs and a very tough ogre.
func test_skills() -> void:
	for id in Skills.ROWS:
		var row: Array = Skills.ROWS[id]
		var kind := "paladin" if row[2] == "weapon" else "wizard"
		var level := 1
		while Skills.slot(kind, level) < row[1]:
			level += 1
		var s = arena()
		for i in 4:
			var u = s.add_unit("commoner", 0, 0, Vector2(20, 20 + i))
			u.build = a_build(kind, id, 1)
			u.level = level
			u.kind = kind
			u.refresh(true)
		for i in 10:
			s.add_unit("orc", 0, 1, Vector2(30 + i % 2, 19 + floori(i / 2.0)))
		var brute = s.add_unit("ogre", 0, 1, Vector2(30, 23))
		brute.max_hp = 900
		brute.hp = 900
		s.order_move(s.units.filter(func(u): return u.team == 0), Vector2(30, 21), true)
		var hurt := false
		var held := false
		var took := 0.0
		while took < 30.0 and not (hurt and held and not s.units.any(func(u): return u.build.is_empty() and u != brute)) and s.units.any(func(u): return u.team == 0 and not u.build.is_empty()):
			s.tick(DT)
			took += DT
			for u in s.units:
				if u.build.is_empty():
					hurt = hurt or u.hp < u.max_hp
					held = held or (s._afflicted(u, row[8]) if not row[8] in ["", "push", "mark", "turn"] else true)
		check(hurt, row[0] + " does damage")
		check(held or row[8] == "", "%s: %s" % [row[0], row[8]])


func test_economy() -> void:
	var s = Sim.new()
	s.new_game()
	s.next_raid = INF
	check(not s.start_build("refinery"), "refinery needs a cottage")
	check(s.start_build("house"), "cottages start")
	run(s, 7.0)
	check(s.build.ready and s.gold == Data.START_GOLD - 300, "price drained exactly")
	check(not s.place_build(Vector2i(60, 64)), "cannot build away from base")
	check(s.place_build(s.HOME + Vector2i(4, -1)), "place cottages")
	s.start_build("refinery")
	run(s, 11.0)
	check(s.place_build(s.HOME + Vector2i(3, -6)), "place refinery")
	var before: int = s.gold
	run(s, 60.0)
	check(s.gold >= before + 800, "wagon brings gold, got %d" % (s.gold - before))
	s.start_build("barracks")
	run(s, 3.0)
	var spent: int = s.build.spent
	var g: int = s.gold
	s.cancel_build()
	check(s.gold == g + spent and spent > 0, "cancel refunds")


func test_movement() -> void:
	var s = arena()
	for y in range(15, 46):
		s.astar.set_point_solid(Vector2i(30, y), true)
	var group: Array = []
	for i in 30:
		group.append(s.add_unit("fighter", 1, 0, Vector2(18 + i % 6, 26 + floori(i / 6.0))))
	s.order_move(group, Vector2(42, 30))
	run(s, 40.0)
	var far := group.filter(func(u): return u.pos.distance_to(Vector2(42, 30)) > 7.0).size()
	check(far == 0, "%d of 30 did not get round the wall" % far)
	check(group.all(func(u): return u.order == "idle"), "everyone settled")
	check(group.all(func(u): return s.is_free(Vector2i(u.pos.floor()))), "nobody inside a wall")


func test_combat() -> void:
	var s = arena()
	var locks: Array = []
	for i in 5:
		locks.append(s.add_unit("warlock", 10, 0, Vector2(20, 20 + i)))
	for i in 12:
		s.add_unit("orc", 0, 1, Vector2(32 + i % 3, 19 + floori(i / 3.0)))
	s.order_move(locks, Vector2(33, 21), true)
	run(s, 40.0)
	check(s.units.filter(func(u): return u.team == 1).is_empty(), "five level 10 warlocks beat twelve orcs")
	check(s.units.size() >= 4, "and mostly survive")
	var rookie = s.add_unit("fighter", 1, 0, Vector2(20, 40))
	s._gain_xp(rookie, 320)
	check(rookie.level == 3 and rookie.xp == 20, "xp levels up")


func test_victory() -> void:
	var s = Sim.new()
	s.new_game()
	s.next_raid = INF
	var army: Array = []
	for i in 28:
		army.append(s.add_unit(["warlock", "fighter", "wizard", "cleric"][i % 4], 20, 0, Vector2(s.LAIR) + Vector2(-17 + i % 4, 5 + floori(i / 4.0))))
	s.order_move(army, Vector2(s.LAIR) + Vector2(-2, 4), true)
	for i in 12:
		run(s, 20.0, func(): return s.result != "")
		if s.result != "":
			break
		s.order_move(s.units.filter(func(u): return u.team == 0 and u.level > 0), s.buildings.filter(func(b): return b.team == 1)[0].pos, true)
	check(s.result == "victory", "army razes the camp, got '%s'" % s.result)


func test_raids_can_defeat_you() -> void:
	var s = Sim.new()
	s.new_game()
	s.next_raid = 1.0
	run(s, 700.0, func(): return s.result != "")
	check(s.wave >= 1, "raids launched")
	check(s.result == "defeat", "undefended base falls (wave %d, result '%s')" % [s.wave, s.result])


## Maps are random, so check that a good few of them can actually be played.
func test_maps() -> void:
	for seed_value in 12:
		var s = Sim.new(seed_value)
		s.new_game()
		var home := Vector2i(s.beside(s.buildings[0], Vector2(s.HOME)).floor())
		for b in s.buildings:
			var there := Vector2i(s.beside(b, Vector2(home)).floor())
			check(there == home or not s.astar.get_id_path(home, there).is_empty(), "seed %d: can walk to the %s" % [seed_value, b.kind])
		var cut := 0
		for c in s.ore:
			if (c.x + c.y) % 5 == 0 and s.astar.get_id_path(home, c).is_empty():
				cut += 1
		check(cut == 0, "seed %d: %d gold cells out of reach" % [seed_value, cut])
		var stuck := 0
		for y in s.SIZE:
			for x in s.SIZE:
				if s.is_free(Vector2i(x, y)) and [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)].all(func(d): return not s.is_free(Vector2i(x, y) + d)):
					stuck += 1
		check(stuck == 0, "seed %d: %d closed-in cells" % [seed_value, stuck])
		check(s.ore.size() > 250, "seed %d: enough gold (%d)" % [seed_value, s.ore.size()])
	var t = Sim.new()
	check(t.land(Vector2(t.HOME)) == Vector2.ZERO, "you start in the forest")
	check(t.land(Vector2(t.LAIR)).x > 0.9 and t.land(Vector2(t.OUTPOST)).y > 0.9, "the lair is in the dead lands, the outpost in the snow")


func test_losing_a_school_frees_trainees() -> void:
	var s = arena()
	var b = s.add_building("barracks", 0, Vector2i(12, 5))
	var u = s.add_unit("commoner", 0, 0, Vector2(12, 8))
	s.order_train([u], b)
	run(s, 2.0)
	check(u.inside == b, "entered")
	s.damage(b, 9999, null)
	run(s, 0.2)
	check(u.inside == null and u.alive and s.is_free(Vector2i(12, 5)), "trainee escapes, ground freed")


func test_monsters() -> void:
	# Trolls heal until burned.
	var s = arena()
	var troll = s.add_unit("troll", 0, 1, Vector2(30, 30))
	troll.hp = 20
	run(s, 4.0)
	check(troll.hp >= 38, "a troll heals (%d)" % troll.hp)
	s.damage(troll, 5, null, "fire")
	var burnt: int = troll.hp
	run(s, 3.0)
	check(troll.hp == burnt, "but not after fire")

	# Bosses are not held for long, and never change sides.
	var dragon = s.add_unit("dragon", 0, 1, Vector2(40, 40))
	var wizard = s.add_unit("wizard", 20, 0, Vector2(20, 20))
	s._afflict(wizard, dragon, "turn", 20.0)
	check(dragon.team == 1, "a dragon cannot be won over")
	s._afflict(wizard, dragon, "stun", 20.0)
	check(dragon.stunned > s.time and dragon.stunned <= s.time + 1.5, "a stunned dragon recovers fast")
	var until: float = dragon.stunned
	run(s, 2.0)
	s._afflict(wizard, dragon, "stun", 20.0)
	check(dragon.stunned > until and dragon.stunned <= s.time + 0.8, "and a second time only half as long")

	# Dragons fly over what others walk around, and their breath hits a group.
	s = arena()
	for y in range(0, s.SIZE):
		s.blocked[Vector2i(40, y)] = "water"
		s.astar.set_point_solid(Vector2i(40, y), true)
	dragon = s.add_unit("dragon", 0, 1, Vector2(46, 30))
	var crowd: Array = []
	for i in 5:
		crowd.append(s.add_unit("commoner", 0, 0, Vector2(34, 28 + i)))
	s.order_move([dragon], Vector2(34, 30), true)
	run(s, 8.0)
	check(dragon.pos.x < 41.5, "a dragon crosses water (%s)" % dragon.pos)
	check(crowd.filter(func(u): return not u.alive).size() >= 3, "its breath burns a crowd")

	# Liches raise the dead.
	s = arena()
	var lich = s.add_unit("lich", 0, 1, Vector2(30, 30))
	lich.spell_ready = INF
	for i in 3:
		s.damage(s.add_unit("goblin", 0, 1, Vector2(28, 28 + i)), 99, null)
	s.add_unit("paladin", 20, 0, Vector2(35, 30))
	run(s, 3.0)
	check(s.units.filter(func(u): return u.kind == "skeleton" and u.team == 1).size() == 3, "a lich raises three")

	# Shamans mend other monsters.
	s = arena()
	s.add_unit("shaman", 0, 1, Vector2(30, 30))
	var ogre = s.add_unit("ogre", 0, 1, Vector2(32, 30))
	ogre.hp = 10
	run(s, 2.0)
	check(ogre.hp > 10, "a shaman heals an ogre")


func test_raid_parties() -> void:
	var s = arena()
	var before := 0.0
	for w in range(1, 41):
		var party: Array = s.raid_party(w)
		var worth := 0.0
		for k in party:
			check(Data.MONSTERS[k].wave <= w, "wave %d is too early for a %s" % [w, k])
			worth += Data.MONSTERS[k].cost
		check(party.size() <= 45 and party.size() >= 4, "wave %d has %d raiders" % [w, party.size()])
		check(worth >= before - 3.0, "wave %d is no weaker than the one before (%d, %d)" % [w, worth, before])
		before = worth
		for k in Data.MONSTERS:
			if Data.MONSTERS[k].wave == w:
				check(k in party, "wave %d brings its first %s" % [w, k])


func test_techniques() -> void:
	for kind in Skills.TEACHES:
		var names := {}
		for level in Data.TIER_CAP.slice(1):
			var id: String = Skills.technique(kind, level).id
			names[id] = true
			var row: Array = Skills.MARTIAL[id]
			check(row[1] == level, "%s learns %s at level %d" % [kind, row[0], level])
			var s = arena()
			var u = s.add_unit(kind, level, 0, Vector2(20, 20))
			u.max_hp = 9999
			u.hp = 9999
			var far: float = 4.0 if row[10].has("leap") else 1.0
			var foes: Array = []
			for i in 3:
				var o = s.add_unit("ogre", 0, 1, Vector2(20.5 + far, 19.5 + i))
				o.max_hp = 9999
				o.hp = 9999
				o.rooted = INF
				o.stats.attacks = 0   # else they pick whom the hero faces
				foes.append(o)
			var held := false
			var burst := false
			for i in 30 * 25:
				s.tick(DT)
				held = held or foes.any(func(o): return s._afflicted(o, row[8]) or (row[8] == "mark" and o.marked))
				burst = burst or foes.filter(func(o): return o.hp < o.max_hp).size() == 3
			check(u.tech_ready > 0.0, row[0] + " is used")
			check(held or row[8] == "", "%s: %s" % [row[0], row[8]])
			check(burst or not row[2] in ["burst", "cone"], row[0] + " hits everyone near")
			check(not Skills.describe(u.stats.technique).contains("%"), "described: " + Skills.describe(u.stats.technique))
		check(names.size() == 5, kind + " learns five")
	check(Skills.technique("fighter", 2).is_empty() and Skills.technique("wizard", 20).is_empty(), "none too early, none for casters")
	check(Skills.martial("rts_whirlwind", 19).damage > Skills.martial("rts_whirlwind", 15).damage, "techniques grow with level")
	# Leaping ends beside the target, on open ground.
	var s = arena()
	var monk = s.add_unit("monk", 10, 0, Vector2(20, 20))
	var ogre = s.add_unit("ogre", 0, 1, Vector2(24, 20))
	ogre.rooted = INF
	for c in [Vector2i(22, 20), Vector2i(23, 20)]:
		s.blocked[c] = "rock"
		s.astar.set_point_solid(c, true)
	s.order_attack([monk], ogre)
	run(s, 1.0)
	check(monk.pos.distance_to(ogre.pos) < 2.0 and s.is_free(Vector2i(monk.pos.floor())), "a flying kick clears a rock (%s)" % monk.pos)
	# Builds from the creator learn them too, unless an attack was chosen for them.
	var b := a_build("fighter", "", 1)
	check(b.plan.is_empty() and Builds.stats(b, 15).technique.name == "Steel Tempest", "an imported fighter learns Steel Tempest")
	check(Builds.stats(a_build("fighter", "rts_cleave", 1), 20).technique.name == "Hew", "or what the creator picked")
	check(Builds.stats(a_build("paladin", "rts_sunlit_strike", 1), 20).technique.is_empty(), "a paladin keeps its own")


## A saved unit with these effects, standing in a quiet field.
func a_hero(s, kind: String, perks: Dictionary, at: Vector2, team: int = 0, level: int = 10):
	var b := a_build(kind, "", 1)
	b.perks = perks
	var u = s.add_unit("commoner", 0, team, at)
	u.build = b
	u.kind = kind
	u.level = level
	u.refresh(true)
	return u


func a_dummy(s, at: Vector2, hp: int = 1000):
	var o = s.add_unit("ogre", 0, 1, at)
	o.max_hp = hp
	o.hp = hp
	o.rooted = INF
	o.stats.attacks = 0
	return o


func test_specialties() -> void:
	const Perks = preload("res://scripts/perks.gd")
	const Unit = preload("res://scripts/unit.gd")
	# Every specialty can be saved, read and fought with.
	for id in Perks.SPECIAL:
		var kind: String = Perks.SPECIAL[id][0]
		var made: Dictionary = Builds.parse({"format": "character-creator-rts-unit", "schema": 1, "stats": {"HP": 80, "AC": 13, "Attack": 9, "Damage": 5, "Speed": 30, "Proficiency": 4},
			"unit": {"id": "x", "choices": {"class": kind, "level": 10, "race": "human", "background": "scribe", "specialty": id, "gear": kind + "_kit0" if kind not in ["fighter", "wizard"] else "staff"}}}).build
		check(made.special == id and made.perks.has("study") and made.perks.has("thrift") and made.perks.size() >= 3, "%s arrives in the game" % id)
		var f = arena()
		var u = f.add_unit("commoner", 0, 0, Vector2(20, 20))
		u.build = made
		u.kind = kind
		u.level = 10
		u.refresh(true)
		var o = a_dummy(f, Vector2(21, 20))
		f.order_attack([u], o)
		run(f, 6.0)
		check(o.hp < 1000, "%s fights" % id)
	check(Builds.read("res://builds/hero_d023f40a2006284dd751.zip").build.perks.is_empty(), "units from before have none")
	# Plain numbers.
	var base := Builds.stats(a_build("ranger", "", 1).merged({"weapon": ["Longbow", 5, 7.5, "pierce"]}, true), 10)
	var more := Builds.stats(a_build("ranger", "", 1).merged({"weapon": ["Longbow", 5, 7.5, "pierce"], "perks": {"hp": 0.1, "phys": 0.1, "tenacity": 0.2, "speed": 0.2, "range": 2}}, true), 10)
	check(more.hp == roundi(base.hp * 1.1) and is_equal_approx(more.guard[0], base.guard[0] + 0.1) and is_equal_approx(more.guard[2], base.guard[2] + 0.2) and is_equal_approx(more.speed, base.speed * 1.2) and more.range == base.range + 2, "health, resistance, tenacity, speed, reach")
	# Damage given and taken.
	var s = arena()
	var o = a_dummy(s, Vector2(21, 20))
	for row in [[{"power": 0.1}, 1000, 110], [{"finish": 0.4}, 1000, 100], [{"finish": 0.4}, 499, 140], [{"opener": 0.75}, 1000, 175], [{"opener": 0.75}, 900, 100], [{"giants": 0.35}, 900, 135], [{"rage": 0.5}, 900, 100], [{"pack": 0.25}, 900, 100]]:
		o.hp = row[1]
		check(s._worth(a_hero(s, "fighter", row[0], Vector2(40, 40)), o, 100) == row[2], "%s makes 100 into %d" % [row[0], row[2]])
	var angry = a_hero(s, "barbarian", {"rage": 0.5, "pack": 0.25}, Vector2(20, 20))
	angry.hp = 1
	a_hero(s, "fighter", {}, Vector2(21, 21))
	check(s._worth(angry, o, 100) == 175, "hurt and with a friend beside the foe")
	check(s._worth(o, a_hero(s, "monk", {"tough": 0.2}, Vector2(50, 50)), 100) == 80, "tough")
	# Helpers: guards and horns reach friends nearby, not far ones, and end with their bearer.
	s = arena()
	var near = s.add_unit("fighter", 5, 0, Vector2(21, 20))
	var far = s.add_unit("fighter", 5, 0, Vector2(35, 20))
	var helper = a_hero(s, "bard", {"ward": 0.12, "might": 0.12}, Vector2(20, 20))
	var foe = a_dummy(s, Vector2(60, 60))
	run(s, 1.0)
	check(s._worth(foe, near, 100) == 88 and s._worth(near, foe, 100) == 112 and s._worth(foe, far, 100) == 100, "ward and might")
	s._kill(helper, null)
	run(s, 1.5)
	check(s._worth(foe, near, 100) == 100, "until the helper falls")
	# What a hit sets off.
	s = arena()
	var hero = a_hero(s, "rogue", {"burn": 0.3, "chill": 2.5, "weaken": 3.0, "root": 2.5, "mock": 1, "drain": 0.15, "splash": 0.5}, Vector2(20, 20))
	hero.hp = 10
	hero.struck = 1.0
	o = a_dummy(s, Vector2(21, 20))
	o.rooted = 0.0
	var beside = a_dummy(s, Vector2(21, 21))
	var away = a_dummy(s, Vector2(28, 20))
	s._hurt(hero, o, 100, 0.0)
	s._hurt(hero, o, 100, 0.0)
	check(o.hp == 800 and beside.hp == 950 and away.hp == 1000, "splash once an attack, only beside (%d, %d)" % [o.hp, beside.hp])
	check(hero.hp == 40, "drain (%d)" % hero.hp)
	check(o.slowed > s.time and o.weak > s.time and o.rooted > s.time and o.mocked, "slowed, weakened, rooted and distracted")
	hero.stats.attacks = 0
	run(s, 12.0)
	check(o.hp == 740, "burns for 30%% more (%d)" % o.hp)
	# Thorns, up close only.
	s = arena()
	hero = a_hero(s, "druid", {"thorns": 0.4}, Vector2(20, 20))
	hero.max_hp = 999
	hero.hp = 999
	o = a_dummy(s, Vector2(21, 20))
	while hero.hp == 999:
		s._strike(o, hero, {"dice": [0, 0], "mod": 50}, "melee")
	check(hero.hp == 949 and o.hp == 980, "thorns (%d)" % o.hp)
	# Too stubborn to die, once a minute.
	hero = a_hero(s, "fighter", {"undying": 0.2}, Vector2(60, 20))
	hero.second_wind = 60.0
	s.damage(hero, 9999, null)
	check(hero.alive and hero.hp == ceili(hero.max_hp * 0.2), "stands up once")
	s.damage(hero, 9999, null)
	check(not hero.alive, "but not twice")
	# Healing.
	s = arena()
	hero = a_hero(s, "cleric", {"regen": 0.02}, Vector2(20, 20))
	hero.hp = 1
	run(s, 10.0)
	check(absi(hero.hp - 1 - roundi(hero.max_hp * 0.1)) <= 1, "regrows a tenth in 10 seconds (%d of %d)" % [hero.hp, hero.max_hp])
	near = s.add_unit("fighter", 5, 0, Vector2(41, 20))
	near.second_wind = 99.0
	near.hp = 5
	a_hero(s, "bard", {"mend": 1}, Vector2(40, 20))
	run(s, 1.0)
	check(near.hp == 21, "mends an ally (%d)" % near.hp)
	# Skeletons.
	s = arena()
	hero = a_hero(s, "warlock", {"raise": 1}, Vector2(20, 20))
	s.fallen = [{"pos": Vector2(22, 22), "time": 0.0}, {"pos": Vector2(22, 23), "time": 0.0}]
	o = a_dummy(s, Vector2(21, 20), 99999)
	s.order_attack([hero], o)
	run(s, 3.0)
	var risen: Array = s.units.filter(func(u): return u.kind == "skeleton")
	check(risen.size() == 1 and risen[0].team == 0, "one gets up for you")
	run(s, 45.0)
	check(not risen[0].alive, "and falls apart later")
	# Gold and lessons.
	s = arena()
	s.gold = 0
	s._kill(a_dummy(s, Vector2(20, 20)), a_hero(s, "rogue", {"gold": 6}, Vector2(21, 20)))
	check(s.gold == 6, "a purse from a foe")
	check(s._lesson_cost(a_hero(s, "wizard", {"thrift": 0.2}, Vector2(30, 30))) == roundi(Data.train_cost(11) * 0.8), "cheaper lessons")
	var times: Array = []
	for perks in [{}, {"study": 0.25}, {"quick": 0.2}]:
		s = arena()
		s.gold = 100000
		var b = s.add_building("shrine", 0, Vector2i(12, 5))
		s.add_building("house", 0, Vector2i(5, 12))
		b.tier = 3
		b.target_level = 10
		hero = a_hero(s, "wizard", perks, Vector2(14, 9), 0, 1)
		s.order_train([hero], b)
		var t0: float = s.time
		while hero.level < 5 and s.time < 200.0:
			s.tick(DT)
		times.append(s.time - t0)
	check(times[1] < times[0] * 0.86 and absf(times[2] - times[0]) < 1.0, "learns faster %s" % [times])
	var hits: Array = []
	for perks in [{}, {"quick": 0.2}]:
		s = arena()
		hero = a_hero(s, "barbarian", perks, Vector2(20, 20))
		o = a_dummy(s, Vector2(21, 20), 9999999)
		s.order_attack([hero], o)
		var n := 0
		var last := -9.0
		for i in 30 * 60:
			s.tick(DT)
			if hero.struck != last:
				last = hero.struck
				n += 1
		hits.append(n)
	check(absf(float(hits[1]) / hits[0] - 1.2) < 0.06, "attacks faster %s" % [hits])


const Gear = preload("res://scripts/gear.gd")


func test_resistance() -> void:
	var s = arena()
	var hero = a_hero(s, "fighter", {}, Vector2(20, 20))
	var o = a_dummy(s, Vector2(21, 20))
	o.stats.guard = [0.4, 0.2, 0.5]
	check(["slash", "pierce", "crush"].all(func(t): return s._worth(hero, o, 100, t) == 60), "physical resistance stops weapons")
	check(["fire", "force", "mind", "steel"].all(func(t): return s._worth(hero, o, 100, t) == 80), "magical resistance stops spells")
	check(s._worth(a_hero(s, "fighter", {"hone": 0.5}, Vector2(30, 30)), o, 100, "slash") == 80, "honing gets past half of it")
	check(s._worth(hero, o, 100, "") == 100, "nothing resists what cannot be resisted")
	var safe := Builds.stats(a_build("fighter", "", 1).merged({"perks": {"phys": 5.0}}, true), 20)
	check(safe.guard[0] == Data.MOST_RESIST, "nobody is untouchable")
	# Walls care about the kind of damage instead.
	var wall = s.add_building("hut", 1, Vector2i(30, 20))
	check(s._worth(hero, wall, 100, "crush") == 150 and s._worth(hero, wall, 100, "slash") == 100 and s._worth(hero, wall, 100, "pierce") == 50 and s._worth(hero, wall, 100, "death") == 25, "hammers break walls, arrows do not")
	# Tenacity shortens every condition, and repeated holds wear off.
	for what in ["stunned", "asleep", "feared", "rooted", "slowed", "weak", "hexed"]:
		o = a_dummy(s, Vector2(24, 24))
		o.stats.guard = [0.0, 0.0, 0.5]
		o.rooted = 0.0
		s._afflict(hero, o, {"stunned": "stun", "asleep": "sleep", "feared": "fear", "rooted": "root", "slowed": "slow", "weak": "weak", "hexed": "hex"}[what], 4.0)
		check(is_equal_approx(o.get(what), s.time + 2.0), "tenacity halves %s (%s)" % [what, o.get(what)])
	o = a_dummy(s, Vector2(24, 26))
	o.stats.guard = [0.0, 0.0, 0.0]
	var lasted: Array = []
	for i in 3:
		o.stunned = 0.0
		s._afflict(hero, o, "stun", 4.0)
		lasted.append(o.stunned - s.time)
	check(lasted == [4.0, 2.0, 1.0], "each repeat lasts half as long %s" % [lasted])


func test_gear() -> void:
	check(Gear.ITEMS.size() > 100, "plenty to choose from (%d)" % Gear.ITEMS.size())
	var used := {}
	for kind in Data.CLASSES:
		var first := Gear.starter(kind)
		check(Gear.tidy(first, kind) == first and Gear.price(first) == 0 and Gear.lessons(first) == 0.0, kind + " starts with plain gear it can use")
		for slot in Gear.SLOTS:
			var grades := {}
			for id in Gear.options(slot, kind, first.main if slot != "off" else ("shortbow" if kind == "ranger" else "dagger")):
				used[id] = true
				grades[Gear.ITEMS[id][4] if id != "" else 0] = true
			check(grades.size() == 3 or slot == "off", "%s has plain, fine and masterwork %s" % [kind, slot])
			for id in Gear.options(slot, kind, "shortbow"):
				used[id] = true
	for id in Gear.ITEMS:
		var row: Array = Gear.ITEMS[id]
		check(used.has(id), "someone can use " + id)
		check(row[5].keys().all(func(k): return Gear.SHARES.has(k) or Gear.SAYS.has(k)) and Gear.about(id).length() > 5 and not "{" in Gear.about(id), "described: " + id)
		check(row[1] != "main" or row.size() == 10 and Gear.TYPES.has(row[6]), "a whole weapon: " + id)
	for old in Gear.BEFORE:
		var kind: String = old.get_slice("_", 0) if "_" in old else ("wizard" if old in ["staff", "knife"] else "fighter")
		check(Gear.from_before(old, kind).main == Gear.BEFORE[old][0] and Gear.from_before(old, kind).off == Gear.BEFORE[old][1], "older gear carries over: " + old)
	check(Gear.tidy({"main": "greatsword", "off": "iron_shield", "armor": "star_mantle", "trinket": "nonsense"}, "fighter") == {"main": "greatsword", "off": "", "armor": "star_mantle", "trinket": ""}, "two hands leave none for a shield")
	check(Gear.tidy({"main": "greatsword", "armor": "full_plate"}, "wizard") == Gear.starter("wizard"), "a wizard cannot wear plate")
	# What it costs and does in a match.
	var make := func(gear): return Builds.parse({"format": "character-creator-rts-unit", "schema": 1, "stats": {"HP": 200, "Speed": 30, "Damage": 5},
		"unit": {"id": "x", "choices": {"class": "fighter", "level": 20, "race": "human", "background": "courier", "specialty": "duelist", "focus": "balanced", "gear": gear}}}).build
	var plain: Dictionary = make.call(Gear.starter("fighter"))
	var rich: Dictionary = make.call({"main": "flamebrand", "off": "tower_shield", "armor": "mountain_plate", "trinket": "phoenix_feather"})
	var a := Builds.stats(plain, 20)
	var b := Builds.stats(rich, 20)
	check(b.guard[0] > a.guard[0] + 0.2 and b.guard[2] > a.guard[2] and b.speed < a.speed and b.mod == a.mod + 1 and rich.perks.burn == 0.22, "better gear shows in the numbers %s %s" % [a.guard, b.guard])
	var s = arena()
	s.builds = {"plain": plain, "rich": rich}
	check("+0.5 reach" in Gear.about("recurve_bow") and "+1 reach" in Gear.about("oak_staff"), "reach reads as cells, not percent")
	check(s.recruit_def("plain").cost == 50 and s.recruit_def("rich").cost == 550, "and in the price")
	var u = s.add_unit("commoner", 0, 0, Vector2(20, 20))
	u.build = rich
	check(s._lesson_cost(u) == roundi(Data.train_cost(1) * 1.4), "and in every lesson")


func test_sight() -> void:
	var s = Sim.new(4)
	s.new_game()
	var home := Vector2i(s.HOME)
	check(s.sight.lit(home + Vector2i(5, 5)) and not s.sight.lit(home + Vector2i(30, 0)), "only the ground around home is known")
	check(s.units.all(func(u): return u.hidden) and s.buildings.all(func(b): return b.hidden), "neither side can see the other at first")
	s = arena()
	var scout = s.add_unit("ranger", 5, 0, Vector2(30, 30))
	run(s, 0.3)
	check(s.sight.lit(Vector2i(37, 30)) and not s.sight.lit(Vector2i(41, 30)), "people see about nine cells far")
	check(not s.can_place("house", Vector2i(60, 5)), "nothing can be built in the dark")
	s.order_move([scout], Vector2(50, 30))
	run(s, 12.0)
	check(s.sight.lit(Vector2i(26, 30)) and s.sight.lit(Vector2i(55, 30)), "what was found stays uncovered")
	var foe = s.add_unit("orc", 0, 1, Vector2(28, 30))
	run(s, 0.3)
	check(not foe.hidden, "and a foe who walks there is seen")


## Quiet ground at this hour, with someone who has walked over it by day.
func at_hour(h: float):
	var s = arena()
	s.time = (h - s.map.starts) * s.HOUR
	return s


func test_clock() -> void:
	var s = arena()
	check(s.hour() == 8.0 and not s.is_night() and s.darkness() == 0.0, "a match begins in the morning")
	s.time = 419.0
	check(not s.is_night() and s.darkness() > 0.9, "it is dark by seven minutes")
	run(s, 2.0)
	check(s.is_night() and s.messages.any(func(m): return m.text == "Night has fallen"), "then night falls, and you are told")
	s.time = 599.0
	check(s.is_night(), "for three minutes")
	run(s, 2.0)
	check(not s.is_night() and s.messages.any(func(m): return m.text == "Dawn breaks"), "until dawn")
	s.time = 720.0
	check(s.hour() == 8.0, "a day takes twelve minutes")


func test_night() -> void:
	var s = arena()
	var scout = s.add_unit("ranger", 5, 0, Vector2(30, 30))
	var den = s.add_building("hut", 1, Vector2i(36, 30))
	var unseen = s.add_building("hut", 1, Vector2i(80, 80))
	run(s, 0.3)
	check(not den.hidden and den.noticed, "by day you see nine cells far")
	s.time = 14.2 * s.HOUR
	run(s, 0.3)
	check(s.sight.lit(Vector2i(34, 30)) and not s.sight.lit(Vector2i(36, 30)) and s.sight.knows(Vector2i(36, 30)), "at night five, but you know the land")
	check(den.hidden and den.recalled and unseen.hidden and not unseen.recalled, "a building you have seen is remembered, others are not")
	var foe = s.add_unit("orc", 0, 1, Vector2(37, 28))
	foe.stats.attacks = 0
	run(s, 0.3)
	check(foe.hidden and s._find_target(scout, 9.0) == null, "nobody shoots at what they cannot see")
	var friend = s.add_unit("fighter", 5, 0, Vector2(37, 24.5))
	friend.stats.attacks = 0
	run(s, 0.3)
	check(not foe.hidden, "someone closer by can point it out")
	friend.hp = 0
	s._kill(friend, null)
	run(s, 0.3)
	check(foe.hidden, "and when he falls it is dark again")
	check(s.can_place("house", Vector2i(9, 9)), "you can still build at home")
	s.time = 20.1 * s.HOUR
	run(s, 0.3)
	check(not foe.hidden and not den.hidden and s.sight.lit(Vector2i(38, 30)), "dawn brings everything back")


func test_night_senses() -> void:
	for row in [["griffin", 14, 17], ["hellhound", 14, 17], ["goblin", 4, 7]]:
		var s = at_hour(23.0)
		s.add_unit(row[0], 0, 0, Vector2(40, 40))
		run(s, 0.3)
		check(s.sight.lit(Vector2i(40 + row[1], 40)) and not s.sight.lit(Vector2i(40 + row[2], 40)), "%s: sees as far as it should" % row[0])
	for row in [["ember", "raven", 14, 17], ["crown", "leira", 6, 9], ["crown", "priest", 6, 9], ["crown", "man_at_arms", 4, 7]]:
		var s = at_hour(23.0)
		var u = s.add_unit("commoner", 0, 0, Vector2(40, 40))
		s._enlist(u, Realms.people(Realms.ALL[row[0]])[row[1]], 10)
		run(s, 0.3)
		check(s.sight.lit(Vector2i(40 + row[2], 40)) and not s.sight.lit(Vector2i(40 + row[3], 40)), "%s: sees as far as it should" % row[1])


func test_sonar() -> void:
	var s = at_hour(23.0)
	var bat = s.add_unit("gobbat", 0, 0, Vector2(40, 40))
	bat.stats.attacks = 0
	var near = s.add_unit("orc", 0, 1, Vector2(50, 40))
	var far = s.add_unit("orc", 0, 1, Vector2(60, 40))
	for o in [near, far]:
		o.stats.attacks = 0
	run(s, 0.5)
	check(near.hidden and s.sight.echoes.size() == 1 and s.sight.echoes[0].pos.distance_to(near.pos) < 1.0, "sonar hears a foe it cannot see, and only the near one")
	check(s.sight.knows(Vector2i(53, 40)) and not s.sight.lit(Vector2i(53, 40)), "and learns the land around")
	near.pos = Vector2(44, 48)
	run(s, 3.4)
	check(s.sight.echoes.size() == 1 and s.sight.echoes[0].pos.distance_to(near.pos) < 1.0, "every few seconds anew")
	# By day too, in the darkness of a gloom tower.
	s = arena()
	s.add_unit("gobbat", 0, 0, Vector2(40, 40)).stats.attacks = 0
	s.add_building("gloom", 1, Vector2i(50, 40))
	var guard = s.add_unit("orc", 0, 1, Vector2(48, 42))
	guard.stats.attacks = 0
	run(s, 0.5)
	check(guard.hidden and s.sight.echoes.any(func(e): return e.pos.distance_to(guard.pos) < 1.0), "even in a gloom tower's darkness")


func test_light_towers() -> void:
	# The Crown's sees far, also into a foe's darkness.
	var s = at_hour(23.0)
	s.add_building("tower", 0, Vector2i(40, 40))
	s.add_building("beacon", 0, Vector2i(40, 80))
	run(s, 0.2)
	check(not s.sight.lit(Vector2i(52, 40)) and s.sight.lit(Vector2i(52, 80)), "a beacon shines far into the night")
	s.add_building("gloom", 1, Vector2i(45, 80))
	s.add_building("gloom", 1, Vector2i(45, 40))
	run(s, 0.2)
	check(s.sight.lit(Vector2i(46, 81)) and not s.sight.lit(Vector2i(46, 41)), "and through the darkness of a gloom tower, unlike other buildings")

	# The Ember Court's burns whoever steps into its light.
	s = arena()
	s.add_building("brazier", 0, Vector2i(40, 40))
	var near = s.add_unit("ogre", 0, 1, Vector2(44, 40))
	var far = s.add_unit("ogre", 0, 1, Vector2(52, 40))
	var friend = s.add_unit("fighter", 5, 0, Vector2(41, 43))
	for u in [near, far, friend]:
		u.stats.attacks = 0
		u.hp = u.max_hp
	run(s, 4.0)
	check(near.hp < near.max_hp and far.hp == far.max_hp and friend.hp == friend.max_hp, "a brazier burns only foes, and only close by (%d of %d)" % [near.hp, near.max_hp])
	var left: int = near.max_hp - near.hp
	check(left >= 4 and left <= 12, "slowly (%d in 4 seconds)" % left)

	# The goblins' goes wherever their people are, but makes no base there.
	s = arena()
	var spot := Vector2i(60, 30)
	s.sight._light(s.sight.known, Vector2(60, 30), 12.0)
	check(not s.can_place("lantern", spot), "a lantern needs someone to plant it")
	s.add_unit("rogue", 3, 0, Vector2(63, 30))
	run(s, 0.2)
	check(s.can_place("lantern", spot) and not s.can_place("house", spot), "and then stands far from home, unlike other buildings")
	s.add_building("lantern", 0, spot)
	check(not s.can_place("house", spot + Vector2i(2, 0)), "nothing else can be built around it")
	s.new_game()
	s.buildings = s.buildings.filter(func(b): return b.team == 1)
	s.add_building("lantern", 0, spot)
	run(s, 0.2)
	check(s.result == "defeat", "and it does not keep you in the game by itself")


func test_fires_at_night() -> void:
	var Glow = load("res://scripts/glow.gd")
	var s = at_hour(23.0)
	var mine = s.buildings.filter(func(b): return b.team == 0)[0]
	var his = s.buildings.filter(func(b): return b.team == 1)[0]
	mine.hidden = true
	his.hidden = true
	check(load("res://scripts/art.gd").SPRITES.glow[3] == 0, "the glow is on the first sheet, where it is drawn from")
	check(Glow.shines(mine), "your buildings shine at night, also when no foe sees them")
	check(not Glow.shines(his), "his do not while you only remember them")
	his.hidden = false
	check(Glow.shines(his), "and do when you see them")


func test_lights() -> void:
	var s = arena()
	s.add_light("torch", Vector2i(40, 40))
	s.add_light("lava", Vector2i(80, 40))
	var scout = s.add_unit("ranger", 5, 0, Vector2(34, 40))
	run(s, 0.3)
	check(s.lights[0].seen == [true, false] and s.lights[1].seen == [false, false], "you find a light, for yourself only")
	scout.pos = Vector2(20, 60)
	var foe = s.add_unit("orc", 0, 1, Vector2(43, 41))
	var other = s.add_unit("orc", 0, 1, Vector2(78, 42))
	for o in [foe, other]:
		o.stats.attacks = 0
	s.time = 14.2 * s.HOUR
	run(s, 0.3)
	check(not foe.hidden and other.hidden, "at night a light you have found shows who passes, one you have not does nothing")
	check(not s.is_free(Vector2i(80, 40)) and s.is_free(Vector2i(80, 43)), "nobody walks through lava")
	var spire = s.add_building("gloom", 1, Vector2i(42, 42))
	run(s, 0.3)
	check(foe.hidden, "a gloom tower smothers it")
	spire.hp = 0
	s._kill(spire, null)
	run(s, 0.3)
	check(not foe.hidden, "until it falls")
	var m = Sim.new(3)
	m.new_game()
	for l in m.lights:
		var land: Vector2 = m.land(l.pos)
		check(l.kind == "torch" or land.distance_to({"fireflies": Vector2(0, 0), "lava": Vector2(1, 0), "crystals": Vector2(0, 1)}[l.kind]) < 0.3, "%s at %s lies in its own land %s" % [l.kind, l.pos, land])
		check(m.is_free(Vector2i(l.pos) + Vector2i(2, 2)) and m.ore.keys().all(func(c): return l.pos.distance_to(Vector2(c)) > 3.0), "%s at %s stands free" % [l.kind, l.pos])
		check(l.pos.distance_to(Vector2(m.HOME)) > 15.0 and l.pos.distance_to(Vector2(m.LAIR)) > 13.0, "%s at %s is away from the halls" % [l.kind, l.pos])


func test_witch() -> void:
	var got := {}
	for kind in ["fiend", "witch"]:
		var s = a_realm("ember")
		s.add_building("furnace", 0, s.HOME + Vector2i(3, -6))
		s.add_unit(kind, 0, 0, Vector2(s.HOME) + Vector2(4.5, -2.5))
		s.gold = 0
		run(s, 300.0)
		got[kind] = s.gold
	check(got.witch < got.fiend * 0.95 and got.witch > got.fiend * 0.65, "a witch brings a little less than a fiend (%s)" % got)
	# The same raiders against each of them, while they dig.
	var left := {}
	for kind in ["fiend", "witch"]:
		var s = arena()
		var prey = s.add_unit(kind, 0, 0, Vector2(30, 30))
		var orcs: Array = range(2).map(func(i): return s.add_unit("orc", 0, 1, Vector2(37, 30 + i)))
		s.order_attack(orcs, prey)
		run(s, 40.0, func(): return not prey.alive or orcs.all(func(o): return not o.alive))
		left[kind] = float(prey.hp) / prey.max_hp if prey.alive else 0.0
	check(left.witch > 0.2 and left.fiend < left.witch, "she fights off two orcs, better than a fiend does (%s)" % left)


func test_horde() -> void:
	var s = a_realm("horde")
	check(s.units.filter(func(u): return u.team == 0 and u.level > 0).size() == 8, "the goblins begin with eight")
	put(s, "warren")
	run(s, 0.1)
	check(s.unlocked("warcamp") and s.unlocked("kennel") and s.unlocked("loot"), "the first housing opens barracks, beasts and gold at once")
	for kind in ["warren", "warren", "warren", "warcamp", "kennel", "loot", "bombshop", "batroost"]:
		put(s, kind)
	run(s, 0.1)
	check(s.can_recruit("witch") and not a_realm("ember").can_recruit("witch"), "the witch works for the goblins too")
	var before: int = s.units.size()
	var gold: int = s.gold
	s.queue_recruit("skirmisher")
	run(s, 12.0, func(): return s.units.size() > before)
	check(s.units.size() == before + 3 and s.gold <= gold - 150, "three skirmishers for one price")
	var witch = s.add_unit("witch", 0, 0, Vector2(s.HOME) + Vector2(4.5, -2.5))
	gold = s.gold
	run(s, 150.0, func(): return s.gold > gold + 200)
	check(witch.alive and s.gold > gold, "and she brings gold to the loot pile")
	# Bombs: everyone near the target is hurt, and buildings suffer most.
	var a = arena()
	var folk := Realms.people(Realms.ALL.horde)
	var thrower = a.add_unit("commoner", 0, 0, Vector2(30, 30))
	a._enlist(thrower, folk.bombardier, 5)
	var foes: Array = range(3).map(func(i): return a.add_unit("ogre", 0, 1, Vector2(34.5, 29.4 + i * 0.6)))
	for o in foes:
		o.stats.attacks = 0
	a.order_attack([thrower], foes[1])
	run(a, 3.0)
	check(foes.all(func(o): return o.hp < o.max_hp), "one bomb hurts everyone around")
	var bow = a.add_unit("commoner", 0, 0, Vector2(30, 32))
	a._enlist(bow, Realms.people(Realms.ALL.crown).longbowman, 5)
	var hut = a.add_building("hut", 1, Vector2i(50, 50))
	check(a._worth(thrower, hut, 100, "crush") > 2 * a._worth(bow, hut, 100, "pierce"), "and cracks buildings")
	a = arena()
	a.add_building("bombtower", 0, Vector2i(30, 30))
	foes = range(3).map(func(i): return a.add_unit("orc", 0, 1, Vector2(34, 29.6 + i * 0.6)))
	for o in foes:
		o.stats.speed = 0.0
	run(a, 0.2)
	check(foes.all(func(o): return o.hp < o.max_hp), "so do those of a bomb tower")
	# The hero.
	a = arena()
	var hero = a.add_unit("commoner", 0, 0, Vector2(30, 30))
	a._enlist(hero, folk.terazora, 10)
	var orcs: Array = range(4).map(func(i): return a.add_unit("orc", 0, 1, Vector2(31, 28.8 + i * 0.8)))
	run(a, 60.0, func(): return not hero.alive or orcs.all(func(o): return not o.alive))
	check(hero.alive and hero.rounds >= 2, "Terazora beats four orcs alone (%d of %d left, %d rounds)" % [hero.hp, hero.max_hp, hero.rounds])


func test_blink() -> void:
	var who: Dictionary = Realms.people(Realms.ALL.horde).terazora
	for wide in [5.0, 9.0]:
		var a = arena()
		var hero = a.add_unit("commoner", 0, 0, Vector2(30, 30))
		a._enlist(hero, who, 10)
		var foe = a.add_unit("ogre", 0, 1, Vector2(30 + wide, 30))
		foe.stats.attacks = 0
		foe.stats.speed = 0.0
		a.order_attack([hero], foe)
		run(a, 0.2)
		check((a.gap(hero, foe) < 1.6) == (wide < 6.0), "from %d cells: %.1f left" % [wide, a.gap(hero, foe)])
		run(a, 3.0)
		check(foe.hp < foe.max_hp, "and then the foe is hit")
	var b = arena()
	var hero = b.add_unit("commoner", 0, 0, Vector2(28, 30))
	b._enlist(hero, who, 10)
	for y in b.SIZE:
		b.astar.set_point_solid(Vector2i(30, y), true)
	var foe = b.add_unit("ogre", 0, 1, Vector2(33, 30))
	foe.stats.attacks = 0
	b.order_attack([hero], foe)
	run(b, 0.3)
	check(hero.pos.x > 30.9 and b.is_free(Vector2i(hero.pos.floor())), "a wall is no hindrance")
	var second = b.add_unit("ogre", 0, 1, Vector2(38, 30))
	b.order_attack([hero], second)
	run(b, 0.3)
	check(hero.pos.x < 35.0, "but not twice in a row")
	b = arena()
	hero = b.add_unit("commoner", 0, 0, Vector2(30, 30))
	b._enlist(hero, who, 10)
	b.add_unit("ogre", 0, 1, Vector2(35, 30))
	b.order_move([hero], Vector2(22, 30))
	run(b, 0.3)
	check(hero.pos.x < 30.5, "someone who is told to walk away walks")


func test_exposed() -> void:
	# At night, far from anyone's eyes but its target's.
	for who in ["longbow", "caster", "tower"]:
		var s = at_hour(23.0)
		var foe = s.add_unit("ogre", 0, 0, Vector2(30, 30))
		foe.max_hp = 9000
		foe.hp = 9000
		foe.stats.attacks = 0
		foe.stats.speed = 0.0
		var shooter
		if who == "tower":
			shooter = s.add_building("tower", 1, Vector2i(37, 30))
		else:
			shooter = s.add_unit("commoner", 0, 1, Vector2(37.2, 30) if who == "longbow" else Vector2(36.9, 30))
			s._enlist(shooter, Realms.people(Realms.ALL.crown).longbowman if who == "longbow" else Realms.people(Realms.ALL.ember).demonlock, 5)
			shooter.guard = false
		s.sights[0].refresh(s)
		check(shooter.hidden_from(0), "%s: unseen in the night" % who)
		if who != "tower":
			s.order_attack([shooter], foe)
			foe.unseen = 0
		run(s, 1.5)
		check(foe.hp < foe.max_hp, "%s: shoots" % who)
		check(shooter.exposed < 0.0 if who == "caster" else not shooter.hidden_from(0), "%s: %s" % [who, "stays hidden, for it does not reach that far" if who == "caster" else "shows itself while it shoots"])
		foe.alive = false
		if who != "caster":
			check(s.sight.lit(Vector2i(shooter.pos.floor())), "%s: and the ground under it" % who)
		run(s, 4.0)
		check(shooter.hidden_from(0) and shooter.exposed < s.time, "%s: and is gone again" % who)


func test_force() -> void:
	for kind in ["fighter", "ranger", "wizard", "barbarian", "monk", "druid"]:
		var a = arena()
		var u = a.add_unit(kind, 5, 0, Vector2(30, 30))
		var friend = a.add_unit("commoner", 0, 0, Vector2(34, 30))
		friend.max_hp = 9000
		friend.hp = 9000
		var xp: int = u.xp
		a.order_force([u, friend], friend, friend.pos)
		run(a, 4.0)
		check(friend.hp < 9000 and friend.target == null, "%s attacks its own when told to, who does not hit back" % kind)
		friend.hp = 1
		run(a, 4.0)
		check(not friend.alive and u.order == "idle" and u.xp == xp, "%s stops when it is done, none the wiser" % kind)
		# Bare ground, then someone walks onto the spot.
		a.order_force([u], null, Vector2(34.5, 34.5))
		run(a, 5.0)
		check(u.rounds > 1 and u.order == "force" and u.target.team == -1, "%s keeps attacking bare ground" % kind)
		check(a.gap(u, u.target) <= u.stats.range + 0.5, "%s from within its reach" % kind)
		check(not a.effects.any(func(e): return e.type == "number"), "%s hurts nobody there" % kind)
		var late = a.add_unit("commoner", 0, 0, Vector2(34.5, 34.5))
		late.max_hp = 9000
		late.hp = 9000
		run(a, 3.0)
		check(late.hp < 9000, "%s hits who stands there" % kind)
		a.order_move([u], Vector2(25, 30))
		run(a, 1.0)
		check(u.order == "move", "%s can be called off" % kind)
	var a = arena()
	var bow = a.add_unit("ranger", 5, 0, Vector2(30, 30))
	var house = a.add_building("house", 0, Vector2i(34, 30))
	a.order_force([bow], house, house.pos)
	run(a, 3.0)
	check(house.hp < house.max_hp, "a building of your own can be shot")


func test_fury() -> void:
	for realm in Realms.ALL.values():
		for who in Realms.people(realm).values():
			for perk in who.perks:
				check(perk in ["hp", "speed", "quick", "range", "phys", "magic", "tenacity", "hone", "power", "rage", "finish", "opener", "giants", "pack", "might", "ward", "tough", "burn", "splash", "siege", "drain", "chill", "weaken", "root", "mock", "mend", "regen", "thorns", "raise", "undying", "gold", "study", "thrift"], "known perk: " + perk)
	var folk := Realms.people(Realms.ALL.horde)
	var a = arena()
	var group: Array = range(9).map(func(i): return a.add_unit("commoner", 0, 0, Vector2(20 + i * 0.5, 30)))
	for u in group:
		a._enlist(u, folk.skirmisher, 1)
	var far = a.add_unit("commoner", 0, 0, Vector2(20, 40))
	a._enlist(far, folk.skirmisher, 1)
	var other = a.add_unit("commoner", 0, 0, Vector2(20, 31))
	a._enlist(other, Realms.people(Realms.ALL.crown).man_at_arms, 1)
	a.damage(group[8], 9999, null)
	check(group[0].fury == 1 and far.fury == 0 and other.fury == 0, "one death stirs the goblins close by, and only them")
	var pace := func(u) -> float:
		var from: Vector2 = u.pos
		a.order_move([u], u.pos + Vector2(20, 12))
		run(a, 1.0)
		return u.pos.distance_to(from)
	for i in 7:
		a.damage(group[7 - i], 9999, null)
	check(group[0].fury == 5, "it stops at five")
	var fast: float = pace.call(group[0])
	var slow: float = pace.call(far)
	check(fast > slow * 1.85 and fast < slow * 2.15, "which is twice the speed (%.2f and %.2f)" % [fast, slow])
	run(a, 9.0)
	a.damage(other, 9999, null)
	check(group[0].furious < a.time, "and it wears off")


func test_horde_powers() -> void:
	var s = a_power("frenzy", "horde")
	var at := Vector2(40, 90)
	var pair: Array = range(2).map(func(i): return s.add_unit("fighter", 5, 0, at + Vector2(0, i * 6)))
	check(s.use_power("frenzy", at) == "" and pair[0].frenzied > s.time and pair[1].frenzied == 0.0, "frenzy takes those around the spot")
	var from: Array = pair.map(func(u): return u.pos)
	for u in pair:
		s.order_move([u], u.pos + Vector2(14, 0))
	run(s, 3.0)
	var ran: float = pair[0].pos.distance_to(from[0])
	var walked: float = pair[1].pos.distance_to(from[1])
	check(ran > walked * 1.25 and ran < walked * 1.55, "they run faster (%.1f and %.1f)" % [ran, walked])

	s = a_power("swarm", "horde")
	run(s, 301.0)
	check(s.use_power("swarm", Vector2(100, 20)) != "", "the tunnels do not open in the unknown")
	var mine := func(): return s.units.filter(func(u): return u.team == 0).size()
	var before: int = mine.call()
	at = Vector2(s.HOME) + Vector2(7, 9)
	check(s.use_power("swarm", at) == "" and mine.call() == before + 12, "twelve goblins pour out")
	check(s.units.slice(-12).all(func(u): return u.level == 8 and u.look == "skirmisher" and s.is_free(Vector2i(u.pos.floor()))), "of level 8, on open ground")
	run(s, 62.0)
	check(mine.call() <= before, "and are gone after a minute")


func test_leira() -> void:
	var s = a_realm("crown")
	for kind in ["house", "house", "house", "barracks", "citadel"]:
		put(s, kind)
	run(s, 0.1)
	check(s.queue_recruit("leira") and not s.can_recruit("leira"), "Leira can be called once")
	run(s, 60.0, func(): return s.units.any(func(u): return u.look == "leira"))
	var leira = s.units.filter(func(u): return u.look == "leira")[0]
	check(leira.level == 10 and leira.kind == "paladin", "and arrives at level 10")
	s = arena()
	var hero = s.add_unit("commoner", 0, 0, Vector2(30, 30))
	s._enlist(hero, Realms.people(Realms.ALL.crown).leira, 10)
	var orcs: Array = range(4).map(func(i): return s.add_unit("orc", 0, 1, Vector2(31, 28.8 + i * 0.8)))
	run(s, 60.0, func(): return not hero.alive or orcs.all(func(o): return not o.alive))
	check(hero.alive, "she beats four orcs alone (%d of %d left)" % [hero.hp, hero.max_hp])


func test_raven() -> void:
	var s = a_realm("ember")
	for kind in ["quarters", "quarters", "quarters", "pact", "sanctum"]:
		put(s, kind)
	s.gold = 9000
	run(s, 0.1)
	check(s.can_recruit("raven") and s.queue_recruit("raven") and not s.can_recruit("raven"), "Raven can be called once")
	run(s, 60.0, func(): return s.units.any(func(u): return u.look == "raven"))
	var raven = s.units.filter(func(u): return u.look == "raven")[0]
	check(raven.level == 10 and not s.can_recruit("raven"), "and not again while she lives")
	raven.pos = Vector2(50, 90)
	raven.max_hp = 5000
	raven.hp = 5000
	var friend = s.add_unit("fighter", 5, 0, Vector2(52, 90))
	var far = s.add_unit("fighter", 5, 0, Vector2(50, 97))
	var archer = s.add_unit("orc", 0, 1, Vector2(57, 92))
	archer.guard = true
	s._clear_orders(raven)
	s.sights[1].refresh(s)
	check(raven.hidden and friend.hidden and not far.hidden, "night hides her and those near her")
	raven.pos = Vector2(50, 97)
	s.sights[1].refresh(s)
	check(not friend.hidden and raven.hidden and far.hidden, "and walks with her")
	archer.pos = Vector2(51.5, 97)
	s.sights[1].refresh(s)
	check(not raven.hidden, "close by she is seen")
	s._kill(raven, null)
	run(s, 0.1)
	s.sights[1].refresh(s)
	check(not far.hidden and s.can_recruit("raven"), "when she falls the night is gone, and she can be called again")


func test_gloom_tower() -> void:
	# Yours: a raider inside sees nothing until it stands next to it.
	var s = arena()
	s.add_building("house", 0, Vector2i(5, 12))
	var spire = s.add_building("gloom", 0, Vector2i(30, 30))
	var archer = s.add_unit("warlock", 5, 0, Vector2(32, 30))
	archer.max_hp = 5000
	archer.hp = 5000
	var brute = s.add_unit("ogre", 0, 1, Vector2(25, 30))
	brute.guard = true
	run(s, 0.3)
	check(archer.hidden and spire.hidden, "people in your darkness are hidden")
	check(s._find_target(brute, 7.5) != archer and s._find_target(archer, 7.5) == brute, "you see out of it, foes do not see in")
	brute.pos = Vector2(31.5, 30.5)
	s.sights[1].refresh(s)
	check(s._find_target(brute, 7.5) == archer, "right beside them they do")
	brute.hp = 0
	s._kill(brute, null)
	s.sell(s.buildings.filter(func(b): return b.kind == "house")[0])
	for i in 4:
		s.add_building("tower", 0, Vector2i(34 + i * 2, 40))
	run(s, 0.3)
	check(s.work_rate() < 1.0 and not archer.hidden, "the darkness goes out when housing runs short")

	# Theirs: it covers ground you had already found, and hides who is there.
	s = arena()
	var party: Array = []
	for i in 4:
		party.append(s.add_unit("fighter", 12, 0, Vector2(20, 30 + i)))
	s.add_unit("ranger", 5, 0, Vector2(32, 30))
	run(s, 0.3)
	check(s.sight.lit(Vector2i(32, 34)), "found first")
	s.units[-1].alive = false
	var dark = s.add_building("gloom", 1, Vector2i(32, 30))
	var guard = s.add_unit("orc", 0, 1, Vector2(30, 32))
	guard.guard = true
	run(s, 0.3)
	check(not s.sight.lit(Vector2i(32, 34)) and s.sight.lit(Vector2i(20, 30)), "then it goes dark again")
	check(dark.hidden and guard.hidden and s._find_target(party[0], 20.0) == null, "with everything in it")
	check(s.sight.found.get_pixel(32, 34).a > 0.5, "but it is not forgotten")
	s.order_attack(party, dark)
	run(s, 60.0, func(): return not dark.alive)
	check(not dark.alive, "people can still walk up to the tower and tear it down (%d)" % dark.hp)
	run(s, 0.3)
	check(s.sight.lit(Vector2i(32, 34)) and s.sight.lit(Vector2i(32, 24)), "and then the light returns")


## Seven minutes of the warchief on his own, with each realm.
func test_rival_ember() -> void:
	_rival_builds("ember")


func test_rival_crown() -> void:
	_rival_builds("crown")


func test_rival_horde() -> void:
	_rival_builds("horde")


func _rival_builds(id: String) -> void:
	var r = Sim.new(6)
	r.new_game()
	r.rival.play(r, id)
	r.rival.next_scout = INF
	run(r, 420.0)
	var realm: Dictionary = Realms.ALL[id]
	var his: Array = r.buildings.filter(func(b): return b.team == 1 and not b.kind in ["stronghold", "hut", "gloom"]).map(func(b): return b.kind)
	check(r.rival.has_all_schools(r) and r.has_building(r.rival.mine, 1), "%s: he builds a way to gold and all his schools (%s)" % [id, his])
	check(his.all(func(k): return k in realm.menu.operational + realm.menu.tactical), "%s: only what his realm has" % id)
	check(r.rival.band(r).any(func(u): return u.level > 0) and r.rival.band(r).all(func(u): return realm.people.has(u.build.id)), "%s: he trains his realm's people" % id)
	check(r.rival.pack(r).size() > 0, "%s: and tames beasts" % id)
	check(r.units.any(func(u): return u.team == 1 and u.gathers()), "%s: his own gatherers bring the gold" % id)
	check(r.gold == Data.START_GOLD, "%s: not yours" % id)
	check(r.rival.known.is_empty() and r.rival.attacks == 0, "%s: without scouts he never finds you, so no attack comes" % id)


## A hostile warchief of this level with these fighters at home, who knows where you live.
func a_warchief(how: String, id: String = "crown"):
	var s = Sim.new(6)
	s.new_game()
	s.units = s.units.filter(func(u): return u.team == 0)
	s.rival.play(s, id, how)
	s.rival.hostile = true
	s.rival.next_scout = INF
	s.purse[1] = 0
	s.rival.known[s.buildings[0].id] = s.buildings[0]
	return s


func _his(s, id: String, level: int, at: Vector2):
	var u = s.add_unit("commoner", 0, 1, at)
	s._enlist(u, s.peoples[1][id], level)
	u.guard = true
	return u


func test_levels() -> void:
	var sent := {}
	for how in ["easy", "normal", "hard"]:
		var s = a_warchief(how)
		for i in 10:
			_his(s, "man_at_arms", 6, Vector2(s.LAIR) + Vector2(-8 + i % 5, 6 + floori(i / 5.0)))
		sent[how] = s.rival.muster(s).size()
	check(sent == {"easy": 4, "normal": 5, "hard": 9}, "the higher the level, the more of his army marches %s" % [sent])

	# He answers what he has seen of you.
	for how in ["easy", "hard"]:
		var s = a_warchief(how)
		for i in 6:
			s.rival.met[1000 + i] = {"time": 0.0, "flies": true, "shoots": false}
		var bows := 0
		for i in 60:
			bows += 1 if s.rival._pick(s, ["man_at_arms", "longbowman"]) == "longbowman" else 0
		check(bows == 60 if how == "hard" else bows < 50, "%s: against flyers he trains archers (%d of 60)" % [how, bows])

	# Heroes turn back in time, everyone does on hard, nobody on easy.
	for row in [["easy", false, false], ["normal", true, false], ["hard", true, true]]:
		var s = a_warchief(row[0])
		var hero = _his(s, "marshal", 10, Vector2(60, 60))
		var man = _his(s, "man_at_arms", 6, Vector2(62, 60))
		for u in [hero, man]:
			u.home = Vector2(s.LAIR) + Vector2(-6, 6)
			u.guard = false
			u.hp = ceili(u.max_hp * 0.2)
		s.rival._withdraw(s)
		check(hero.guard == row[1] and man.guard == row[2], "%s: who turns back when hurt" % row[0])
		check(not hero.guard or (hero.order == "move" and hero.dest.distance_to(hero.home) < 3.0), "%s: and goes home" % row[0])


func test_attacks() -> void:
	var s = Sim.new(3)
	s.new_game()
	check(s.next_raid == INF, "no waves of monsters in a match")
	for how in ["easy", "normal", "hard"]:
		s = a_warchief(how)
		s.time = 1000.0
		s.rival._attack(s)
		check(s.rival.attacks == 0, "%s: without an army he stays at home" % how)
		for i in 12:
			_his(s, "man_at_arms", 6, Vector2(s.LAIR) + Vector2(-8 + i % 6, 6 + floori(i / 6.0)))
		s.time = s.rival.level.waits[0] - 1.0
		s.rival._attack(s)
		check(s.rival.attacks == 0, "%s: he does not come before his time" % how)
		# He has just seen far more than he has.
		for i in 40:
			s.rival.met[1000 + i] = {"time": s.time, "flies": false, "shoots": false, "worth": 16.0}
		s.time += 2.0
		s.rival._attack(s)
		check(s.rival.attacks == 0, "%s: he waits when you look stronger" % how)
		s.time += s.rival.level.waits[2]
		s.rival._attack(s)
		var out: Array = s.units.filter(func(u): return u.team == 1 and not u.guard)
		check(s.rival.attacks == 1 and out.size() >= 4 and out.all(func(u): return u.order == "amove" and Data.CLASSES.has(u.kind)), "%s: but not forever, and comes with his own people (%d)" % [how, out.size()])
		s.rival._attack(s)
		check(s.rival.attacks == 1, "%s: then he rests" % how)
		# Against someone who looks weak he does not wait.
		s.rival.met = {}
		for u in s.rival.band(s):
			u.guard = true
			u.order = "idle"
		s.time = s.rival.next_attack + 1.0
		s.rival._attack(s)
		check(s.rival.attacks == 2, "%s: he comes at once when you look weak" % how)
	s = a_warchief("hard")
	for i in 12:
		_his(s, "man_at_arms", 6, Vector2(s.LAIR) + Vector2(-8 + i % 6, 6 + floori(i / 6.0)))
	s.rival.known = {}
	s.time = 1000.0
	s.rival._attack(s)
	check(s.rival.attacks == 0, "and never before he has found you")


func test_retreat_and_hunt() -> void:
	var s = a_warchief("hard")
	var men: Array = []
	for i in 2:
		men.append(_his(s, "man_at_arms", 6, Vector2(60 + i, 60)))
		men[i].guard = false
	var foes: Array = []
	for i in 8:
		foes.append(s.add_unit("fighter", 10, 0, Vector2(62 + i % 4, 62 + floori(i / 4.0))))
		foes[i].hidden = false
	men[0].target = foes[0]
	men[1].target = foes[0]
	s.rival._withdraw(s)
	check(men.all(func(u): return u.guard), "an attack that meets far too much turns back")
	for f in foes.slice(1):
		f.alive = false
	for u in men:
		u.guard = false
		u.target = foes[0]
	s.rival._withdraw(s)
	check(men.all(func(u): return not u.guard), "but not from someone it can beat")

	s = a_warchief("hard")
	s.time = 300.0
	var ox = s.add_unit("aurochs", 0, 0, Vector2(50, 100))
	var pack: Array = []
	for i in 3:
		pack.append(s.add_unit("hound", 0, 1, Vector2(s.LAIR) + Vector2(-8 + i, 8)))
		pack[i].guard = true
	s.rival._hunt(s)
	check(pack.all(func(u): return u.guard), "he hunts only gatherers he has seen")
	ox.hidden = false
	s.rival._watch(s)
	s.rival._hunt(s)
	check(pack.all(func(u): return not u.guard and u.order == "amove" and u.dest.distance_to(ox.pos) < 4.0), "then quick beasts go for them")


func test_keeps_to_himself() -> void:
	var s = Sim.new(6)
	s.new_game()
	s.rival.play(s, "ember", "hard")
	s.rival.known[s.buildings[0].id] = s.buildings[0]
	var ox = s.add_unit("aurochs", 0, 0, Vector2(40, 90))
	s.rival.prey[ox.id] = {"pos": ox.pos, "time": 0.0}
	var early := 0
	var astray := 0
	for i in 420:
		run(s, 1.0)
		if i == 200:
			early = s.rival.band(s).size() + s.rival.pack(s).size()
		for u in s.units:
			if u.team == 1 and not u.gathers() and not s.buildings.any(func(b): return b.team == 1 and b.pos.distance_to(u.pos) < 22.0):
				astray += 1
	check(astray == 0, "his people stay at home, though he knows where you are (%d astray)" % astray)
	check(s.rival.attacks == 0 and s.wave == 0 and s.rival.scouts.is_empty(), "no attack, no wave, no scouts")
	var later: int = s.rival.band(s).size() + s.rival.pack(s).size()
	check(later > early, "and his army grows (%d, then %d)" % [early, later])
	# But whoever comes to him has a fight.
	var guest = s.add_unit("fighter", 12, 0, Vector2(s.LAIR) + Vector2(-9, 9))
	run(s, 60.0, func(): return not guest.alive)
	check(not guest.alive, "he defends his base")


func test_rivals() -> void:
	var s = Sim.new(3, "ring")
	s.new_game(2)
	for i in 2:
		s.others[i].play(s, ["ember", "horde"][i], "normal")
	s.join(Realms.ALL.crown, Realms.people(Realms.ALL.crown))
	var halls: Array = [0, 2, 3].map(func(side): return s.buildings.filter(func(b): return b.team == side and b.kind == "hall")[0])
	check(halls.size() == 3 and s.purse == [s.gold, s.gold, s.gold, s.gold], "everyone begins with a hall and the same gold")
	check([2, 3].all(func(side): return s.units.filter(func(u): return u.team == side).size() == [5, 8][side - 2]), "and the people of their realm")
	var lair := Vector2(s.LAIR) + Vector2(2, 2)
	for h in halls:
		check(absf(h.pos.distance_to(lair) - halls[0].pos.distance_to(lair)) < 3.0, "as far from the warchief (%.0f)" % h.pos.distance_to(lair))
		var near: Array = s.ore.keys().map(func(c): return h.pos.distance_to(Vector2(c)))
		near.sort()
		check(near[0] < 14.0 and near.filter(func(d): return d < 20.0).size() > 40, "with gold close by (%.0f, %d)" % [near[0], near.filter(func(d): return d < 20.0).size()])
		var way: PackedVector2Array = s.astar.get_point_path(s.nearest_free(Vector2i(h.pos) + Vector2i(4, 4)), s.nearest_free(s.LAIR + Vector2i(-3, 5)))
		check(way.size() > 0 and way.size() < 95, "and a way to him (%d steps)" % way.size())

	# Three of them see and fight each other, each with its own eyes.
	var a = s.add_unit("fighter", 5, 2, Vector2(60, 30))
	var b = s.add_unit("fighter", 5, 3, Vector2(62, 30))
	run(s, 0.7)
	check(not a.hidden_from(3) and not b.hidden_from(2) and a.hidden_from(0) and a.hidden_from(1), "two rivals who meet see each other, you see neither")
	run(s, 3.0)
	check(a.hp < a.max_hp or b.hp < b.max_hp, "and they fight")
	# Someone whose mind is taken fights for whoever took it, and comes back.
	b.loyal = 3
	s._turn(b, s.time + 1.0, 0)
	check(b.team == 0, "a mind can be taken")
	run(s, 1.2)
	check(b.team == 3 or not b.alive, "and goes back to its own side")

	# Whom to go for: the weaker of two, and the warchief only with an army to match.
	var r = s.others[0]
	for i in 12:
		_enlisted(s, "brandguard", 10, 2, halls[1].pos + Vector2(5 + i % 4, 5 + floori(i / 4.0)))
	r.next_attack = 0.0
	r.met = {900: {"time": s.time, "flies": false, "shoots": false, "worth": 400.0, "team": 0}, 901: {"time": s.time, "flies": false, "shoots": false, "worth": 20.0, "team": 3}}
	r.known = {halls[0].id: halls[0], halls[2].id: halls[2]}
	r._attack(s)
	check(r.aim == 3 and r.attacks == 1, "a rival goes for the weaker of two")
	r.next_attack = 0.0
	var keep = s.buildings.filter(func(o): return o.kind == "stronghold")[0]
	r.known = {keep.id: keep}
	for u in s.units:
		if u.team == 2:
			u.guard = true
			u.order = "idle"
			u.target = null
	r.met[902] = {"time": s.time, "flies": false, "shoots": false, "worth": 300.0, "team": 1}
	r._attack(s)
	check(r.attacks == 1, "but leaves a warchief alone who is stronger")
	r.met.erase(902)
	r._attack(s)
	check(r.attacks == 2 and r.aim == 1, "and goes for his hoard when he looks weak")

	# The hoard, and who is out.
	var before: int = s.purse[3]
	var his: int = s.purse[1]
	s._kill(keep, b)
	check(s.purse[3] == before + his + Data.HOARD and s.purse[1] == 0, "whoever takes the stronghold gets the hoard")
	for o in s.buildings:
		if o.team == 1:
			o.alive = false
	s.tick(0.03)
	check(1 in s.gone and s.result == "", "the match goes on without the warchief")
	for side in [2, 3]:
		check(s.result == "", "and as long as a rival stands")
		for o in s.buildings:
			if o.team == side:
				o.alive = false
		s.tick(0.03)
		s.tick(0.03)
		check(side in s.gone and not s.units.any(func(u): return u.team == side), "without a base a rival is out, with everyone")
	check(s.result == "victory", "the last one standing wins")

	# With the warchief still there, too.
	s = Sim.new(4, "ring")
	s.new_game(1)
	for o in s.buildings:
		if o.team == 2:
			o.alive = false
	s.tick(0.03)
	s.tick(0.03)
	check(s.result == "victory" and not 1 in s.gone, "you need not beat the warchief")


## A person of a realm for a rival's side.
func _enlisted(s, id: String, level: int, team: int, at: Vector2):
	var u = s.add_unit("commoner", 0, team, at)
	s._enlist(u, s.peoples[team][id], level)
	u.guard = true
	return u


func test_goes_to_war() -> void:
	var s = a_warchief("easy")
	s.rival.hostile = false
	s.rival.known = {}
	var more := func(n: int):
		for i in n:
			_his(s, "templar", 10, Vector2(s.LAIR) + Vector2(-9 + i % 6, 6 + floori(i / 6.0)))
	# A templar of level 10 is worth 16.
	more.call(20)
	s.rival.tick(s)
	check(s.rival.attacks == 0 and not s.rival.stirred, "a fair army is not enough for him")
	more.call(4)
	s.rival.next_scout = 0.0
	s.rival.tick(s)
	check(s.rival.stirred and s.rival.attacks == 0, "when it is nearly overwhelming, his scouts go out")
	more.call(10)
	s.rival.tick(s)
	check(s.rival.attacks == 0, "he cannot march on a base nobody has found")
	s.rival.known[s.buildings[0].id] = s.buildings[0]
	for i in 30:
		s.rival.met[5000 + i] = {"time": s.time, "flies": false, "shoots": false, "worth": 16.0}
	s.rival.tick(s)
	check(s.rival.attacks == 0, "nor when he has seen an army that matches his")
	s.rival.met = {}
	s.rival.tick(s)
	check(s.rival.attacks == 1 and s.rival.war.size() >= 30 and s.rival.war.size() < 34, "then he comes with nearly all of it (%d of 34)" % s.rival.war.size())
	check(s.rival.war.all(func(u): return u.order == "amove" and u.dest.distance_to(s.buildings[0].pos) < 8.0), "for that base")
	for u in s.rival.war.slice(5):
		u.alive = false
	s.units = s.units.filter(func(u): return u.alive)
	s.rival.tick(s)
	check(s.rival.war.is_empty() and s.rival.needs > 600.0, "beaten, he goes home and waits for an even larger army")
	check(s.rival.band(s).all(func(u): return u.guard), "with everyone who is left")

	# It is enough to end a match against someone who has only a base.
	s = a_warchief("hard")
	s.rival.hostile = false
	for i in 36:
		_his(s, "templar", 10, Vector2(s.LAIR) + Vector2(-9 + i % 6, 6 + floori(i / 6.0)))
	run(s, 400.0, func(): return s.result != "")
	check(s.result == "defeat", "and he wipes out who did not prepare")


func test_rival_finds_you() -> void:
	var s = Sim.new(6)
	s.new_game()
	s.rival.hostile = true
	s.rival.next_scout = INF
	run(s, 260.0)

	# A gloom tower hides the base from a scout who walks past, until it goes out.
	for at in [Vector2i(20, 104), Vector2i(20, 100)]:
		s.add_building("house", 0, at)
	var spire = s.add_building("gloom", 0, s.HOME + Vector2i(1, 5))
	run(s, 0.5)
	var scout = s.add_unit("goblin", 0, 1, Vector2(s.HOME) + Vector2(-5.5, 1))
	scout.stats.attacks = 0
	run(s, 1.5)
	var hall = s.buildings[0]
	check(hall.hidden and not s.rival.known.has(hall.id), "your darkness hides the hall from a scout")
	s.sell(spire)
	run(s, 1.5)
	check(not hall.hidden and s.rival.known.has(hall.id), "without it, he sees the hall")
	run(s, 120.0, func(): return s.rival.attacks > 0)
	check(s.rival.attacks == 1, "and then the attack comes")
	var raid: Array = s.units.filter(func(u): return u.team == 1 and not u.guard and u.order == "amove")
	check(not raid.is_empty() and raid.all(func(u): return Data.CLASSES.has(u.kind) or Data.BEASTS.has(u.kind)), "with his own army and nobody else")

	# Losing his furnaces and fiends leaves him broke.
	s = Sim.new(7)
	s.new_game()
	s.rival.next_scout = INF
	run(s, 60.0)
	s.purse[1] = 0
	s.rival.build = {}
	for i in 20:
		for t in s.units + s.buildings:
			if t.team == 1 and t.kind in ["fiend", "furnace"]:
				t.alive = false
		run(s, 1.0)
	var levels: int = s.rival.band(s).reduce(func(a, u): return a + u.level, 0)
	run(s, 60.0)
	check(s.rival.band(s).reduce(func(a, u): return a + u.level, 0) <= levels, "without gold he trains nobody")


## A new match with a realm, a purse that never runs dry and no enemy.
func a_realm(id: String, seed_value: int = 7):
	var s = Sim.new(seed_value)
	s.new_game()
	s.next_raid = INF
	s.rival = null
	s.join(Realms.ALL[id], Realms.people(Realms.ALL[id]))
	s.gold = 100000
	return s


func a_crown(seed_value: int = 7):
	return a_realm("crown", seed_value)


## Puts a building on the nearest spot that will take it.
func put(s, kind: String):
	for r in range(2, 12):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) == r and s.can_place(kind, s.HOME + Vector2i(x, y)) \
						and not s.buildings.any(func(b): return b.team == 0 and Rect2i(b.cell, Vector2i.ONE * b.size).grow(1).intersects(Rect2i(s.HOME + Vector2i(x, y), Vector2i.ONE * Data.BUILDINGS[kind].size))):
					return s.add_building(kind, 0, s.HOME + Vector2i(x, y))
	check(false, "no room for " + kind)


func test_crown_tree() -> void:
	var s = a_crown()
	check(s.units.filter(func(u): return u.team == 0).size() == 5 and s.units.all(func(u): return u.team == 1 or (u.level == 1 and u.kind in ["fighter", "ranger"])), "you begin with soldiers instead of commoners")
	var menu: Dictionary = s.realm.menu
	# (A dry map leaves the yard and its beast out.)
	var all: Array = (menu.operational + menu.tactical + menu.monstrous + s.builds.keys()).filter(func(k): return not s.dry(k))
	var open := func(): return all.filter(func(k): return s.missing(k).is_empty())
	check(open.call() == ["house"], "only housing at first (%s)" % [open.call()])
	put(s, "house")
	check(open.call() == ["house", "barracks", "vault", "wall", "tower"], "housing opens both branches, and for the Crown its defenses (%s)" % [open.call()])
	put(s, "vault")
	check("forge" in open.call() and "chapel" in open.call() and "aurochs" in open.call() and not "menagerie" in open.call(), "gold opens forge and chapel, not beasts")
	put(s, "house")
	var yard = put(s, "barracks")
	check("menagerie" in open.call() and "man_at_arms" in open.call() and not "priest" in open.call(), "the barracks opens beasts and soldiers")
	put(s, "menagerie")
	check("hound" in open.call() and "roost" in open.call() and not "griffin" in open.call(), "then the roost")
	put(s, "roost")
	check("griffin" in open.call() and not "citadel" in open.call(), "one branch alone does not reach the citadel")
	put(s, "chapel")
	check("citadel" in open.call() and not "templar" in open.call() and not "manor" in open.call(), "both together do")
	put(s, "citadel")
	put(s, "forge")
	check(open.call().size() == all.size(), "and that opens everything (%s)" % [all.filter(func(k): return not k in open.call())])
	s.sell(yard)
	check(not s.can_recruit("templar") and not s.can_recruit("man_at_arms") and s.can_recruit("hound"), "without a barracks no more soldiers, until it stands again")


func test_crown_people() -> void:
	var s = a_crown()
	for kind in ["house", "house", "house", "barracks", "chapel", "menagerie"]:
		put(s, kind)
	var yard = s.buildings.filter(func(b): return b.kind == "barracks")[0]
	check(s.queue_recruit("man_at_arms") and s.queue_recruit("longbowman") and s.queue_recruit("priest"), "orders taken")
	run(s, 60.0, func(): return s.units.filter(func(u): return u.team == 0 and u.level == 3 and u.inside == null).size() == 3)
	var fresh: Array = s.units.filter(func(u): return u.team == 0 and u.level == 3)
	check(fresh.map(func(u): return u.kind).has("ranger") and fresh.map(func(u): return u.kind).has("cleric") and fresh.size() == 3, "they learn by themselves, archers in the barracks too (%s)" % [fresh.map(func(u): return u.title())])
	yard.tier = 3
	check(not s.upgrade(yard), "no school goes beyond level 10")
	check(s.queue_recruit("hound") and s.queue_recruit("hound") and s.queue_recruit("man_at_arms"), "beasts have their own orders")
	run(s, 11.0)
	check(s.units.filter(func(u): return u.kind == "hound").size() == 2 and s.recruits.is_empty(), "both lines work at the same time")
	put(s, "citadel")
	put(s, "manor")
	check(s.upgrade(yard), "with a citadel it does")
	check(s.queue_recruit("marshal") and not s.queue_recruit("marshal"), "one hero at a time")
	run(s, 4.0)
	var hero = s.units.filter(func(u): return u.build.get("id", "") == "marshal")
	check(hero.size() == 1 and hero[0].level == 10 and hero[0].max_hp > 180, "who arrives at level 10")
	check(not s.can_recruit("marshal"), "and cannot be called twice")
	s._kill(hero[0], null)
	run(s, 0.1)
	check(s.can_recruit("marshal"), "until he falls")


func test_aurochs() -> void:
	var s = a_crown()
	put(s, "house")
	s.build = {"kind": "vault", "progress": 1.0, "spent": 0, "ready": true}
	check(s.place_build(s.HOME + Vector2i(3, -6)), "the vault is placed")
	s.gold = 0
	run(s, 120.0)
	var ox: int = s.gold
	check(s.units.any(func(u): return u.kind == "aurochs"), "an aurochs comes with it")
	var t = Sim.new()
	t.new_game()
	t.next_raid = INF
	t.rival = null
	t.add_building("refinery", 0, t.HOME + Vector2i(3, -6))
	t.add_unit("wagon", 0, 0, Vector2(t.HOME) + Vector2(4.5, -2.5))
	t.gold = 0
	run(t, 120.0)
	check(ox > 0 and absf(ox - t.gold) < t.gold * 0.25, "it earns about what a wagon does (%d and %d)" % [ox, t.gold])


func test_walls() -> void:
	var s = a_crown()
	put(s, "house")
	var at := Vector2i(-1, -1)
	for y in range(-8, 9):
		for x in range(-8, 9):
			if at.x < 0 and range(6).all(func(i): return s.can_place("wall", s.HOME + Vector2i(x + i, y))):
				at = s.HOME + Vector2i(x, y)
	s.gold = 1000
	s.start_build("wall")
	run(s, 2.0)
	check(s.place_build(at) and s.build.get("ready", false), "the next piece is ready at once")
	check(s.place_build(at + Vector2i(5, 0)), "a second piece further on")
	check(s.buildings.filter(func(b): return b.kind == "wall").size() == 6, "fills the gap")
	s.cancel_build()
	check(s.gold == 1000 - 6 * 50, "and every piece is paid for, once (%d)" % s.gold)
	# Someone shut in behind walls can still be reached: the wall comes down first.
	s = arena()
	s.realm = Realms.ALL.crown
	var brave = s.add_unit("commoner", 0, 0, Vector2(30.5, 30.5))
	brave.max_hp = 9000
	brave.hp = 9000
	for y in range(28, 34):
		for x in range(28, 34):
			if x in [28, 33] or y in [28, 33]:
				s.add_building("wall", 0, Vector2i(x, y))
	var brute = s.add_unit("ogre", 0, 1, Vector2(24, 30))
	s.order_attack([brute], brave)
	run(s, 90.0, func(): return brave.hp < 9000)
	check(brave.hp < 9000 and s.buildings.filter(func(b): return b.kind == "wall").size() < 20, "a foe breaks through a closed wall")
	for b in s.buildings:
		if b.kind == "hall":
			b.alive = false
	run(s, 0.1)
	check(s.result == "defeat", "walls alone do not keep you in the war")


func test_forge() -> void:
	var s = a_crown()
	for kind in ["house", "house", "forge"]:
		put(s, kind)
	var smith = s.buildings.filter(func(b): return b.kind == "forge")[0]
	var knight = s.add_unit("fighter", 5, 0, Vector2(60, 60))
	var ogre = s.add_unit("ogre", 0, 1, Vector2(61, 60))
	var out: int = s._worth(knight, ogre, 100, "slash")
	var taken: int = s._worth(ogre, knight, 100, "slash")
	check(s.start_craft(smith, "blades") and not s.start_craft(smith, "armor"), "one thing at a time")
	run(s, 31.0)
	check(s.start_craft(smith, "armor"), "then the other")
	run(s, 31.0)
	check(s._worth(knight, ogre, 100, "slash") > out and s._worth(ogre, knight, 100, "slash") < taken, "everyone hits harder and takes less")
	check(s._worth(ogre, ogre, 100, "slash") == s._worth(ogre, ogre, 100, "slash") and s.crafted("blades", 1) == 0, "the enemy gets nothing from it")
	check(not s.start_craft(smith, "blades"), "the second time needs the citadel")


func test_ember_tree() -> void:
	var s = a_realm("ember")
	check(s.buildings[0].look == "obsidian" and s.buildings[0].title() == "Obsidian Hall", "the court has a hall of its own")
	var menu: Dictionary = s.realm.menu
	# (A dry map leaves the yard and its beast out.)
	var all: Array = (menu.operational + menu.tactical + menu.monstrous + s.builds.keys()).filter(func(k): return not s.dry(k))
	var open := func(): return all.filter(func(k): return s.missing(k).is_empty())
	check(open.call() == ["quarters"], "only housing at first (%s)" % [open.call()])
	put(s, "quarters")
	check(open.call() == ["quarters", "brandyard", "furnace", "pact"], "housing opens both branches and the caster school (%s)" % [open.call()])
	for kind in ["quarters", "quarters", "pact"]:
		put(s, kind)
	check("demonlock" in open.call() and "gloom" in open.call() and not "spitter" in open.call(), "warlocks and darkness come early, towers do not")
	for kind in ["brandyard", "furnace", "pit", "spire"]:
		put(s, kind)
	check("sanctum" in open.call() and not "prophet" in open.call() and "wyvern" in open.call(), "spire and circle together open the sanctum")
	for kind in ["sanctum", "palace", "brandforge"]:
		put(s, kind)
	check(open.call().size() == all.size(), "and that opens everything (%s)" % [all.filter(func(k): return not k in open.call())])
	for kind in ["imp", "colossus", "soulblade", "prophet", "demonlock", "cultist"]:
		check(s.queue_recruit(kind), "ordered: " + kind)
	run(s, 60.0)
	var mine: Array = s.units.filter(func(u): return u.team == 0)
	check(mine.filter(func(u): return u.kind == "imp" and u.flies()).size() == 3 and mine.any(func(u): return u.kind == "colossus"), "one order of imps is three of them")
	for look in ["soulblade", "prophet", "demonlock", "cultist"]:
		check(mine.any(func(u): return u.look == look and u.level >= 3), look + " is trained and has pictures of their own (%s)" % [mine.map(func(u): return [u.look, u.level])])


func test_fiend() -> void:
	# As much gold as a wagon brings, from the same field.
	var got := {}
	for pair in [["furnace", "fiend"], ["refinery", "wagon"]]:
		var s = a_realm("ember")
		s.add_building(pair[0], 0, s.HOME + Vector2i(3, -6))
		s.add_unit(pair[1], 0, 0, Vector2(s.HOME) + Vector2(4.5, -2.5))
		s.gold = 0
		run(s, 240.0)
		got[pair[1]] = s.gold
	check(absf(got.fiend - got.wagon) < got.wagon * 0.25, "a fiend earns about what a wagon does (%s)" % got)
	var s = arena()
	var prey = s.add_unit("fiend", 0, 0, Vector2(30, 30))
	prey.order = "idle"
	var hunter = s.add_unit("orc", 0, 1, Vector2(31, 30))
	hunter.max_hp = 500
	hunter.hp = 500
	s.order_attack([hunter], prey)
	run(s, 6.0, func(): return hunter.hp < 500)
	check(hunter.hp < 500 and prey.alive, "it claws back")
	run(s, 60.0, func(): return not prey.alive)
	var before: int = hunter.hp
	run(s, 0.1)
	check(not prey.alive and before <= 500 - 26, "and bursts into flame when it dies (%d)" % before)


## The things around which the powers are tested: a realm with everything it needs, without waiting.
func a_power(id: String, realm: String):
	var s = a_realm(realm)
	for kind in s.realm.homes + s.realm.homes + s.realm.homes:
		put(s, kind)
	for kind in s.realm.menu.operational.filter(func(k): return not s.dry(k)) + Data.POWERS[id].needs:
		if not s.has_building(kind):
			put(s, kind)
	run(s, 0.1)
	return s


func test_powers() -> void:
	var s = a_power("rally", "crown")
	check(s.power_ready("rally") and not s.power_ready("mercy"), "an ability is ready as soon as its building stands")
	check(s.use_power("rally", Vector2(60, 60)) != "" and s.power_ready("rally"), "used where nobody stands it is not lost")
	var at := Vector2(40, 90)
	var guard = s.add_unit("fighter", 5, 0, at)
	var brute = s.add_unit("ogre", 0, 1, at + Vector2(1, 0))
	var plain: int = s._worth(brute, guard, 100, "crush")
	check(s.use_power("rally", at) == "" and not s.power_ready("rally"), "used, and then it has to come back")
	check(absf(s._worth(brute, guard, 100, "crush") - plain * 0.6) <= 1.0, "rallied troops take 40% less")
	run(s, 11.0)
	check(s._worth(brute, guard, 100, "crush") == plain, "for a while")
	run(s, 80.0)
	check(s.power_ready("rally"), "and it comes back after 90 seconds")

	s = a_power("mercy", "crown")
	check(s.charge[0].mercy < 0.01, "a superpower starts from nothing")
	run(s, 301.0)
	check(s.power_ready("mercy"), "and is ready after five minutes")
	guard = s.add_unit("fighter", 5, 0, at)
	guard.hp = 1
	s.use_power("mercy", at)
	check(guard.hp == guard.max_hp, "Dawn's Mercy heals")
	s.damage(guard, 9999, null)
	check(guard.alive, "and nothing kills them")
	run(s, 10.5)
	s.damage(guard, 9999, null)
	check(not guard.alive, "until it ends")
	run(s, 60.0)
	s._kill(s.buildings.filter(func(b): return b.kind == "altar")[0], null)
	run(s, 0.2)
	check(not s.charge[0].has("mercy"), "without the altar the light is lost")

	s = a_power("wings", "ember")
	var folk: Array = []
	for i in 3:
		var u = s.add_unit("commoner", 0, 0, at + Vector2(i, 0))
		s._enlist(u, s.builds.brandguard, 5)
		folk.append(u)
	for y in s.SIZE:
		for x in 4:
			s.astar.set_point_solid(Vector2i(46 + x, y), true)
	s.order_move(folk, Vector2(56, 90))
	run(s, 6.0)
	check(folk.all(func(u): return u.pos.x < 46.5), "nobody walks through")
	check(s.use_power("wings", folk[0].pos) == "" and folk.all(func(u): return u.flies()), "they take off")
	s.order_move(folk, Vector2(56, 90))
	run(s, 12.0)
	check(folk.all(func(u): return u.pos.x > 50.0), "and fly over")
	s.order_move(folk, Vector2(48, 90))
	run(s, 10.0)
	check(folk.all(func(u): return not u.flies() and s.is_free(Vector2i(u.pos.floor()))), "when the wings burn up they stand on open ground")

	s = a_power("avatar", "ember")
	run(s, 301.0)
	check(s.use_power("avatar", Vector2(100, 20)) != "", "the Avatar cannot be called into the unknown")
	at = Vector2(s.HOME) + Vector2(7, 9)
	var foes: Array = range(6).map(func(i): return s.add_unit("orc", 0, 1, at + Vector2(i * 0.5, 1)))
	check(s.use_power("avatar", at) == "", "it comes")
	run(s, 12.0)
	check(foes.all(func(u): return not u.alive), "and burns whoever is there")
	check(s.units.any(func(u): return u.kind == "avatar"), "it stays")
	run(s, 34.0)
	check(not s.units.any(func(u): return u.kind == "avatar"), "for 45 seconds")


func test_flyers() -> void:
	var s = arena()
	var sword = s.add_unit("fighter", 5, 0, Vector2(30, 30))
	var bow = s.add_unit("ranger", 5, 0, Vector2(30, 31))
	var wyvern = s.add_unit("wyvern", 0, 1, Vector2(33, 30))
	var griffin = s.add_unit("griffin", 0, 1, Vector2(31, 30))
	var dragon = s.add_unit("dragon", 0, 1, Vector2(60, 30))
	check(not s.can_hit(sword, wyvern) and s.can_hit(bow, wyvern) and s.can_hit(griffin, wyvern), "only archers, casters and flyers reach a wyvern")
	check(s.can_hit(sword, dragon), "a dragon lands to fight")
	griffin.struck = s.time
	check(s.can_hit(sword, griffin), "a griffin can be hit while it strikes")
	griffin.struck = s.time - 5.0
	check(not s.can_hit(sword, griffin), "and not while it is up")
	s.order_attack([sword, bow], wyvern)
	check(sword.target == null and bow.target == wyvern, "nobody is sent after what they cannot reach")


func test_rival_powers() -> void:
	for id in ["ember", "crown", "horde", "rune"]:
		var s = Sim.new(6)
		s.new_game()
		s.rival.play(s, id)
		s.rival.next_scout = INF
		s.purse[1] = 60000
		run(s, 240.0, func(): return s.charge[1].size() == 2)
		check(s.charge[1].size() == 2, "%s: the warchief gets both (%s)" % [id, s.charge[1]])
		for key in s.charge[1]:
			s.charge[1][key] = 1.0
		# A strong band of yours in the middle of his base.
		for i in 14:
			s.add_unit("fighter", 12, 0, Vector2(s.LAIR) + Vector2(-9 + i % 4, 7 + floori(i / 4.0)))
		run(s, 60.0, func(): return s.charge[1].values().any(func(c): return c < 0.9))
		check(s.charge[1].values().any(func(c): return c < 0.9), "%s: and uses them when you attack him (%s)" % [id, s.charge[1]])


func test_beasts() -> void:
	# Each beast against its price in men-at-arms, at level 5.
	for kind in ["bear", "griffin", "mammoth", "hellhound", "imp", "wyvern", "colossus", "gobhound", "gobbat", "skyeye", "falcon", "rhino", "mechanist", "marauder"]:
		var s = arena()
		s.join({"start": []}, Realms.people(Realms.ALL.crown))
		var men: Array = []
		for i in maxi(1, roundi(Data.BEASTS[kind].cost / 600.0)):
			# Swords cannot reach what throws fire from the air.
			var high: bool = kind in ["imp", "wyvern", "gobbat", "skyeye", "falcon", "marauder"]
			var u = s.add_unit("ranger" if high else "fighter", 5, 0, Vector2(30, 30 + i))
			u.build = s.builds.longbowman if high else s.builds.man_at_arms
			u.refresh(true)
			men.append(u)
		var pack: Array = range(Data.BEASTS[kind].get("count", 1)).map(func(i): return s.add_unit(kind, 0, 1, Vector2(34, 30 + i)))
		var beast = pack[0]
		run(s, 60.0, func(): return pack.all(func(o): return not o.alive) or men.all(func(u): return not u.alive))
		print("   %s against %d men: beast %d%%, men %d%%" % [kind, men.size(), 100 * pack.reduce(func(a, o): return a + o.hp, 0) / (beast.max_hp * pack.size()), 100 * men.reduce(func(a, u): return a + u.hp, 0) / men.reduce(func(a, u): return a + u.max_hp, 0)])
	# The two realms against each other, for the same gold, at level 6.
	for pair in [["man_at_arms", "brandguard"], ["longbowman", "cultist"], ["priest", "demonlock"], ["templar", "soulblade"], ["marshal", "prophet"]]:
		var won := [0, 0]
		for sd in 4:
			var a = arena()
			a.rng.seed = sd
			var sides := [[], []]
			for team in 2:
				var folk := Realms.people(Realms.ALL[["crown", "ember"][team]])
				var hero: bool = folk[pair[team]].most == 1
				for i in 1 if hero else 6:
					var guide: Array = [[30, 30], [38, 30]][team]
					var u = a.add_unit("commoner", 0, team, Vector2(guide[0], guide[1] + i))
					a._enlist(u, folk[pair[team]], 10 if hero else 6)
					sides[team].append(u)
			a.order_move(sides[0], Vector2(38, 32), true)
			a.order_move(sides[1], Vector2(30, 32), true)
			run(a, 60.0, func(): return sides.any(func(side): return side.all(func(u): return not u.alive)))
			for team in 2:
				won[team] += 100 * sides[team].reduce(func(n, u): return n + u.hp, 0) / sides[team].reduce(func(n, u): return n + u.max_hp, 0)
		print("   6 %s against 6 %s: %d%% and %d%% left" % [pair[0], pair[1], won[0] / 4, won[1] / 4])
	var s = arena()
	var bird = s.add_unit("griffin", 0, 0, Vector2(20, 30))
	for y in s.SIZE:
		s.astar.set_point_solid(Vector2i(30, y), true)
	s.order_move([bird], Vector2(40, 30))
	run(s, 10.0)
	check(bird.pos.distance_to(Vector2(40, 30)) < 2.0, "griffins fly over whatever is in the way")


func test_rival_rune() -> void:
	_rival_builds("rune")


## A cannon, someone who sees for it, and a foe far away.
func a_battery(foe: String = "ogre", far: float = 12.0) -> Array:
	var s = arena()
	var gun = s.add_unit("cannon", 0, 0, Vector2(20, 30))
	var eye = s.add_unit("skyeye", 0, 0, Vector2(20 + far - 4.0, 34))
	eye.stats.attacks = 0
	var t = s.add_unit(foe, 0, 1, Vector2(20 + far, 30))
	t.stats.attacks = 0
	t.stats.speed = 0.0
	return [s, gun, eye, t]


func test_rocket() -> void:
	var a := a_battery()
	var s = a[0]
	var gun = a[1]
	var ogre = a[3]
	run(s, 6.0, func(): return s.units.any(func(u): return u.rocket))
	var r = s.units.filter(func(u): return u.rocket)
	check(r.size() == 1 and gun.pos.distance_to(Vector2(20.5, 30.5)) < 1.0, "it fires from where it stands, 12 cells far")
	r = r[0]
	run(s, 0.5)
	check(not r.hidden_from(1) and r.flies() and r.hp == Data.ROCKET.hp, "everyone sees the rocket in the air")
	var took: float = s.time
	run(s, 9.0, func(): return not r.alive)
	took = s.time - took
	check(took > 2.4 and took < 5.0, "it takes a few seconds to arrive (%.1f)" % took)
	check(ogre.max_hp - ogre.hp >= 45 or not ogre.alive, "and hits hard (%d)" % (ogre.max_hp - ogre.hp))
	# It flies to a spot: whoever walks away is not hit.
	a = a_battery()
	s = a[0]
	run(s, 6.0, func(): return s.units.any(func(u): return u.rocket))
	a[3].pos += Vector2(0, 6)
	r = s.units.filter(func(u): return u.rocket)[0]
	run(s, 9.0, func(): return not r.alive)
	check(a[3].hp == a[3].max_hp, "who has left the spot is safe")
	# Archers shoot it down before it lands; swordsmen cannot.
	for guard in ["ranger", "fighter"]:
		a = a_battery("ogre", 13.0)
		s = a[0]
		for i in 5:
			s.add_unit(guard, 5, 1, Vector2(31, 28 + i)).guard = true
		run(s, 6.0, func(): return s.units.any(func(u): return u.rocket))
		r = s.units.filter(func(u): return u.rocket)[0]
		run(s, 9.0, func(): return not r.alive)
		check((a[3].hp == a[3].max_hp) == (guard == "ranger"), "%s: %s" % [guard, "shot down in the air" if guard == "ranger" else "nothing stops it"])
		if guard == "ranger":
			check(s.effects.any(func(e): return e.type == "airburst"), "it bursts in the air")
	# Forced at a spot it does not ask whose people stand there.
	s = arena()
	gun = s.add_unit("cannon", 0, 0, Vector2(20, 30))
	var friend = s.add_unit("bear", 0, 0, Vector2(30, 30))
	s.order_force([gun], null, Vector2(30.5, 30.5))
	run(s, 8.0)
	check(friend.hp < friend.max_hp, "a forced shot at bare ground hits friends as well")
	# Up close it is helpless, and says so by doing nothing.
	a = a_battery("ogre", 3.0)
	run(a[0], 8.0)
	check(a[3].hp == a[3].max_hp and not a[0].units.any(func(u): return u.rocket), "it does not fire at what is too close")
	a[0].order_attack([a[1]], a[3])
	run(a[0], 12.0)
	check(a[3].hp < a[3].max_hp and a[1].pos.distance_to(a[3].pos) >= 5.0, "told to attack it, it steps back first (%.1f)" % a[1].pos.distance_to(a[3].pos))
	# Without anyone who sees that far it does not know of its target.
	a = a_battery()
	a[0].units.erase(a[2])
	a[0].rival = Rival.new()
	run(a[0], 6.0)
	check(not a[0].units.any(func(u): return u.rocket), "it needs someone who sees the target")


func test_marks() -> void:
	var s = arena()
	var gun = s.add_unit("mechanist", 0, 0, Vector2(20, 30))
	check(gun.mark == 1 and gun.look == "mechanist1" and gun.title().ends_with("Mark I"), "machines start at Mark I")
	var hp: int = gun.max_hp
	var hit: int = s._worth(gun, s.add_unit("ogre", 0, 1, Vector2(50, 50)), 100, "pierce")
	gun.hp = 10
	var need: float = gun.next_mark()
	s._learn(gun, need - 1.0)
	check(gun.mark == 1, "not before it has earned it")
	s._learn(gun, 2.0)
	check(gun.mark == 2 and gun.look == "mechanist2" and gun.max_hp > hp and gun.hp < gun.max_hp, "Mark II is tougher, but not mended by it")
	check(s._worth(gun, s.units[-1], 100, "pierce") > hit * 1.15, "and hits harder")
	s._learn(gun, 100000.0)
	check(gun.mark == 3 and gun.next_mark() == 0.0, "Mark III is the last")
	var before: int = gun.hp
	run(s, 10.0)
	check(gun.hp > before + 5, "and repairs itself (%d to %d)" % [before, gun.hp])
	# It learns in proportion to the damage it does, also from buildings.
	s = arena()
	var ram = s.add_unit("rhino", 0, 0, Vector2(30, 30))
	var hall = s.add_building("barracks", 1, Vector2i(33, 29))
	s.order_attack([ram], hall)
	run(s, 60.0, func(): return not hall.alive)
	check(not hall.alive and absf(ram.earned - 500 * Data.MARKS.building) < 3.0, "a building is worth a share of its price (%.0f)" % ram.earned)
	var soldier = s.add_unit("fighter", 3, 0, Vector2(20, 20))
	check(soldier.next_mark() == 0.0, "people have levels instead")


func test_machines() -> void:
	# The rhino shoves, and is far better at walls than at people.
	var s = arena()
	var ram = s.add_unit("rhino", 0, 0, Vector2(30, 30))
	var ogre = s.add_unit("ogre", 0, 1, Vector2(31, 30))
	ogre.stats.attacks = 0
	var at: Vector2 = ogre.pos
	s.order_attack([ram], ogre)
	run(s, 2.0, func(): return ogre.hp < ogre.max_hp)
	check(ogre.pos.distance_to(at) > 0.8, "a rhino throws its foe back")
	var wall = s.add_building("wall", 1, Vector2i(40, 40))
	check(s._worth(ram, wall, 10, "crush") > s._worth(ram, ogre, 10, "crush") * 3, "and tears buildings down")
	# The spider walks straight over trees, a cannon goes around them.
	s = arena()
	for y in range(20, 41):
		s.blocked[Vector2i(30, y)] = "tree"
		s._solid(Vector2i(30, y), true)
	for y in range(20, 41):
		s.blocked[Vector2i(50, y)] = "water"
		s._solid(Vector2i(50, y), true)
	var spider = s.add_unit("spider", 0, 0, Vector2(27, 30))
	var gun = s.add_unit("cannon", 0, 0, Vector2(27, 32))
	s.order_move([spider], Vector2(33, 30))
	s.order_move([gun], Vector2(33, 32))
	run(s, 4.5)
	check(spider.pos.x > 32.0 and gun.pos.x < 31.0, "spiders walk over trees (%.1f, %.1f)" % [spider.pos.x, gun.pos.x])
	s.order_move([spider], Vector2(53, 30))
	run(s, 12.0)
	check(not Vector2i(spider.pos.floor()) in s.blocked and spider.pos.distance_to(Vector2(33, 30)) > 8.0, "but not over water")
	# Three rockets in a row.
	s.units.erase(gun)
	s.order_stop([spider])
	var brute = s.add_unit("giant", 0, 1, spider.pos + Vector2(-8, 0))
	brute.stats.attacks = 0
	var seen := {}
	run(s, 6.0, func():
		for u in s.units:
			if u.rocket:
				seen[u.id] = true
		return false)
	check(seen.size() == 3, "a spider fires three (%d)" % seen.size())
	# Falcons rule the air.
	s = arena()
	var falcon = s.add_unit("falcon", 0, 0, Vector2(30, 30))
	var bat = s.add_unit("wyvern", 0, 1, Vector2(31, 30))
	check(s._worth(falcon, bat, 100, "pierce") > s._worth(falcon, s.add_unit("ogre", 0, 1, Vector2(50, 50)), 100, "pierce") * 2, "falcons are made for other flyers")
	# A tower cannot hit who stands at its foot.
	s = arena()
	for i in 2:
		s.add_building("boilerhouse", 0, Vector2i(10 + i * 3, 5))
	s.add_building("boltcaster", 0, Vector2i(20, 20))
	var near = s.add_unit("ogre", 0, 1, Vector2(21, 21))
	near.stats.attacks = 0
	run(s, 5.0)
	check(near.hp == near.max_hp, "a boltcaster cannot hit what is right beside it")
	near.pos = Vector2(27, 21)
	run(s, 5.0)
	check(near.hp < near.max_hp, "but from further away")


func test_rune_powers() -> void:
	var s = a_power("repulse", "rune")
	var at := Vector2(40, 90)
	for x in range(-9, 10):
		for y in range(-9, 10):   # nothing for him to be thrown against
			s.blocked.erase(Vector2i(at) + Vector2i(x, y))
			s._solid(Vector2i(at) + Vector2i(x, y), false)
	s.add_unit("fighter", 5, 0, at)
	var brute = s.add_unit("ogre", 0, 1, at + Vector2(1, 0))
	run(s, 0.3)
	brute.pos = at + Vector2(1.5, 0.5)
	check(s.use_power("repulse", Vector2(60, 60)) != "" and s.power_ready("repulse"), "Repulse needs foes in sight")
	check(s.use_power("repulse", at) == "" and brute.pos.distance_to(at) > 4.0 and brute.slowed > s.time, "and throws them away (%.1f)" % brute.pos.distance_to(at))
	s = a_power("armada", "rune")
	s.charge[0].armada = 1.0
	s.add_unit("fighter", 5, 0, at)
	run(s, 0.3)
	var before: int = s.units.size()
	check(s.use_power("armada", at) == "", "the armada comes where you can see")
	var fleet: Array = s.units.slice(before)
	check(fleet.size() == 6 and fleet.all(func(u): return u.mark == 2 and u.flies()), "two Marauders and four Falcons of Mark II")
	run(s, 47.0)
	check(fleet.all(func(u): return not u.alive), "and is gone after 45 seconds")
	check(not s.taken("artificer") and s.queue_recruit("artificer") and s.taken("artificer"), "one Grand Artificer at a time")
	# Machines are mended better by those who know them.
	var smith = s.add_unit("cleric", 6, 0, at)
	s._enlist(smith, s.builds.tinker, 6)
	var gun = s.add_unit("mechanist", 0, 0, at + Vector2(1, 0))
	gun.hp = 10
	s._mend(smith)
	var got: int = gun.hp - 10
	var man = s.add_unit("fighter", 12, 0, at + Vector2(1, 1))
	man.hp = 10
	gun.hp = gun.max_hp
	s._mend(smith)
	check(got >= (man.hp - 10) * 2 - 1 and got > 0, "Runewrights mend machines twice as well (%d, %d)" % [got, man.hp - 10])


## The sea map, with halls and nothing else.
func at_sea():
	var s = Sim.new(5, "sunken")
	s.new_game(1)
	for u in s.units:
		u.alive = false
	s.units = []
	s.rival = null
	s.others = []
	s.next_raid = INF
	return s


func test_water() -> void:
	var s = at_sea()
	check(s.sea and s.is_water(Vector2i(72, 72)) and not s.is_water(s.HOME), "a sea in the middle")
	check(not s.dry("crownyard") and Sim.new(1).dry("crownyard") and Sim.new(1).dry("sub"), "no yards on a dry map")
	var boat = s.add_unit("serpent", 0, 0, Vector2(72, 72))
	s.order_move([boat], Vector2(s.HOME))
	run(s, 30)
	check(s.is_water(Vector2i(boat.pos.floor())), "a swimmer never comes ashore")
	check(boat.pos.distance_to(Vector2(s.HOME)) < 20.0, "and swims as close as the water goes")
	for who in [["crown", "crownyard"], ["ember", "emberyard"], ["horde", "hordeyard"], ["rune", "runeyard"]]:
		var spot := Vector2i(-1, -1)
		for y in range(-14, 15):
			for x in range(-14, 15):
				var c: Vector2i = s.HOME + Vector2i(x, y)
				s.sights[0].found.set_pixelv(c, Color.WHITE)
				s.sights[0].known.set_pixelv(c, Color.WHITE)
				if spot.x < 0 and s.can_place(who[1], c):
					spot = c
		check(spot.x >= 0 and s.on_shore(spot, 2), "%s can build a yard from home" % who[0])
	check(not s.can_place("crownyard", s.HOME + Vector2i(-6, 6)), "a yard needs water beside it")


func test_subs() -> void:
	var s = at_sea()
	var sub = s.add_unit("sub", 0, 2, Vector2(70, 72))
	var mine = s.add_unit("commoner", 1, 0, Vector2(s.HOME))
	for i in 4:
		s.sights[0].refresh(s)
	check(sub.hidden_from(0), "a sub is not seen")
	var hunter = s.add_unit("serpent", 0, 0, Vector2(77, 72))
	s.sights[0].refresh(s)
	check(not sub.hidden_from(0), "until something that hunts it comes near")
	hunter.alive = false
	s.units.erase(hunter)
	s.sights[0].refresh(s)
	check(sub.hidden_from(0), "and it is gone again after")
	sub.exposed = s.time + 3.0
	s.sights[0].refresh(s)
	check(not sub.hidden_from(0), "firing gives it away")
	var sword = mine
	sword.stats.range = 1.3
	check(not s.can_hit(sword, sub), "no wading out to it")
	var bird = s.add_unit("griffin", 0, 0, Vector2(70, 70))
	check(not s.can_hit(sub, bird) and s.can_hit(bird, sub), "torpedoes do not fly, griffins reach down")


func test_sea_fight() -> void:
	var s = at_sea()
	var sub = s.add_unit("sub", 0, 2, Vector2(70, 72))
	var turtle = s.add_unit("turtle", 0, 0, Vector2(76, 72))
	var whole: int = sub.hp
	s.order_attack([turtle], sub)
	run(s, 40, func(): return not sub.alive or not turtle.alive)
	check(sub.hp < whole and not sub.alive, "a turtle beats a sub it has found")


func test_sea_rivals() -> void:
	var s = at_sea()
	var r := Rival.new(0)
	r.play(s, "crown", "hard")
	s.partner = r
	s.purse[0] = 60000
	var hall = null
	for b in s.buildings:
		if b.team == 0 and b.kind == "hall":
			hall = b
	for i in 5:
		s.add_unit("commoner", 0, 0, s.beside(hall, hall.pos + Vector2(4, i))).guard = true
	run(s, 600, func(): return s.units.any(func(u): return u.team == 0 and u.swims))
	check(s.has_building("crownyard", 0), "a computer player builds a yard")
	check(s.units.any(func(u): return u.team == 0 and u.swims), "and sends something to sea")
