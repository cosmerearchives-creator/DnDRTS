extends SceneTree
## godot --headless --path . -s tests/run.gd -- [test names...]   (no names = all)

const Data = preload("res://scripts/data.gd")
const Sim = preload("res://scripts/sim.gd")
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
	check(Data.beams(4) == 1 and Data.beams(5) == 2 and Data.beams(10) == 2, "eldritch blast beams")
	check(Data.beams(11) == 3 and Data.beams(17) == 4, "high level beams")
	check(Data.stats("warlock", 10).hit == 9, "level 10 warlock to-hit")
	check(Data.stats("fighter", 5).attacks == 2, "extra attack")


func test_training() -> void:
	var s = arena()
	s.gold = 100000
	var b = s.add_building("shrine", 0, Vector2i(12, 5))
	s.add_building("well", 0, Vector2i(5, 12))
	var group: Array = []
	for i in 7:
		group.append(s.add_unit("commoner", 0, 0, Vector2(10 + i, 12)))
	check(s.order_train(group, b) == 7, "all commoners accepted")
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


func test_economy() -> void:
	var s = Sim.new()
	s.new_game()
	s.next_raid = INF
	check(not s.start_build("refinery"), "refinery needs a well")
	check(s.start_build("well"), "well starts")
	run(s, 7.0)
	check(s.build.ready and s.gold == Data.START_GOLD - 300, "price drained exactly")
	check(not s.place_build(Vector2i(60, 64)), "cannot build away from base")
	check(s.place_build(s.HOME + Vector2i(4, -1)), "place well")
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
	for i in 12:
		army.append(s.add_unit("warlock" if i % 2 else "fighter", 10, 0, Vector2(s.LAIR) + Vector2(-14 + i % 4, 5 + floori(i / 4.0))))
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
