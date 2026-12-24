extends RefCounted
## How the warchief plays. He pays for everything with gold his own wagons bring, trains people in his own
## schools, and knows only what his side has seen: until a scout finds you, he cannot attack.

const Data = preload("res://scripts/data.gd")
const ME := Data.ENEMY
# What he builds, in this order. Whatever is lost gets built again. Cottages come by themselves when housing runs short.
const PLAN := ["refinery", "barracks", "range", "shrine", "tower", "refinery", "tower", "gloom", "tower"]
const MOST := 16          # trained people at the same time, a few at first and one more every so many seconds
const GROWS := 80.0
const TIER_FROM := [0, 0, 330, 660, 1050, 1500]   # the game time from which he improves a school to each tier
const LEVEL_WORTH := 1.6  # what a level counts for in a raid, on the scale of the monsters
const FIRST_SCOUT := 25.0
const SCOUT_PAUSE := 30.0

var build := {}           # {kind, progress, spent}
var recruit := {}         # {kind, progress, spent, learn}
var known := {}           # your buildings his side has seen: id -> building
var scouts: Array = []
var next_scout := FIRST_SCOUT
var found_at := -1.0      # when he first saw your base


## Once a second.
func tick(sim) -> void:
	for id in known.keys():
		if not known[id].alive:
			known.erase(id)
	for b in sim.buildings:
		if b.team != ME and b.alive and not b.hidden and not b.def.has("wall"):
			if known.is_empty() and found_at < 0.0:
				found_at = sim.time
				sim.say("The warchief's scouts have found you!")
			known[b.id] = b
	_scout(sim)
	_command(sim)
	if sim.has_building("stronghold", ME):
		_build(sim, sim.work_rate(ME))
		_recruit(sim, sim.work_rate(ME))
		_teach(sim)


func has_all_schools(sim) -> bool:
	return ["barracks", "range", "shrine"].all(func(k): return sim.has_building(k, ME))


## His trained people, wherever they are.
func band(sim) -> Array:
	return sim.units.filter(func(u): return u.team == ME and u.alive and (u.kind == "commoner" or Data.CLASSES.has(u.kind)))


# --- base ----------------------------------------------------------------

func _build(sim, rate: float) -> void:
	if build.is_empty():
		var kind := _wanted(sim)
		if kind == "":
			return
		build = {"kind": kind, "progress": 0.0, "spent": 0}
	var def: Dictionary = Data.BUILDINGS[build.kind]
	var r: Array = sim._advance(build.progress, build.spent, def.cost, rate / def.time, ME)
	build.progress = r[0]
	build.spent = r[1]
	if build.progress < 1.0:
		return
	var at := _site(sim, build.kind)
	if at.x < 0:
		sim.purse[ME] += build.spent
		build = {}
		return
	var b = sim.add_building(build.kind, ME, at)
	if b.kind == "refinery":
		sim.add_unit("wagon", 0, ME, sim.beside(b, b.pos + Vector2(0, 3)))
	build = {}


func _wanted(sim) -> String:
	var have := {}
	for b in sim.buildings:
		if b.team == ME:
			have[b.kind] = have.get(b.kind, 0) + 1
	var rooms: Vector2i = sim.housing(ME)
	for kind in PLAN:
		if have.get(kind, 0) > 0:
			have[kind] -= 1
			continue
		return kind if rooms.y - Data.BUILDINGS[kind].housing <= rooms.x else "house"
	return "house" if rooms.y > rooms.x else ""


## A spot near his hall with a way around it on every side. Towers go toward the middle of the map.
func _site(sim, kind: String) -> Vector2i:
	var hall = sim.buildings.filter(func(b): return b.kind == "stronghold" and b.team == ME)[0]
	var size: int = Data.BUILDINGS[kind].size
	var best := Vector2i(-1, -1)
	var least := INF
	for i in 120:
		var at: Vector2i = hall.cell + Vector2i(sim.rng.randi_range(-13, 13), sim.rng.randi_range(-13, 13))
		if not sim.can_place(kind, at, ME):
			continue
		var room := true
		for y in range(-1, size + 1):
			for x in range(-1, size + 1):
				room = room and sim.is_free(at + Vector2i(x, y))
		if not room:
			continue
		var d: float = Vector2(at).distance_to(Vector2(sim.SIZE, sim.SIZE) * 0.5 if kind == "tower" else hall.pos)
		if d < least:
			least = d
			best = at
	return best


func _recruit(sim, rate: float) -> void:
	if recruit.is_empty():
		var wagons: int = sim.units.filter(func(u): return u.team == ME and u.kind == "wagon").size()
		var mills: int = sim.buildings.filter(func(b): return b.team == ME and b.kind == "refinery").size()
		if mills > 0 and wagons < mills:
			recruit = {"kind": "wagon", "progress": 0.0, "spent": 0}
		elif band(sim).size() < mini(MOST, 4 + floori(sim.time / GROWS)):
			# Schools first; while there is one, everyone but the first few waits for the others.
			var schools: Array = sim.buildings.filter(func(b): return b.team == ME and b.def.has("teaches") and b.trainees.size() < Data.TRAIN_SLOTS)
			if schools.is_empty() or (not has_all_schools(sim) and band(sim).size() >= 4):
				return
			var kinds: Array = schools[sim.rng.randi() % schools.size()].def.teaches
			recruit = {"kind": "commoner", "progress": 0.0, "spent": 0, "learn": kinds[sim.rng.randi() % kinds.size()]}
		else:
			return
	var def: Dictionary = Data.RECRUITS[recruit.kind]
	var r: Array = sim._advance(recruit.progress, recruit.spent, def.cost, rate / def.time, ME)
	recruit.progress = r[0]
	recruit.spent = r[1]
	if recruit.progress < 1.0:
		return
	var from: Array = sim.buildings.filter(func(b): return b.team == ME and b.kind == ("refinery" if recruit.kind == "wagon" else "stronghold"))
	if not from.is_empty():
		var u = sim.add_unit(recruit.kind, 0, ME, sim.beside(from[0], from[0].pos + Vector2(-3, 3)))
		if u.kind == "commoner":
			u.guard = true
			u.learn = recruit.learn
	recruit = {}


## Sends everyone who can still learn something to school, and improves the schools with what is left.
func _teach(sim) -> void:
	for b in sim.buildings:
		if b.team != ME or not b.def.has("teaches"):
			continue
		b.target_level = b.cap()
		var room: int = Data.TRAIN_SLOTS - b.trainees.size() - sim.units.filter(func(u): return u.goal_building == b).size()
		for u in band(sim):
			if room <= 0 or sim.purse[ME] < 200:
				break
			if u.guard and u.inside == null and u.order == "idle" and u.target == null and (u.kind != "commoner" or u.learn in b.def.teaches) and sim.can_train(u, b):
				sim.order_train([u], b, u.learn)
				room -= 1
		if has_all_schools(sim) and b.tier < Data.TIER_CAP.size() - 1 and sim.time > TIER_FROM[b.tier + 1] and sim.purse[ME] > Data.UPGRADE_COST[b.tier] + 400:
			sim.upgrade(b)


# --- scouting and war ----------------------------------------------------

func _scout(sim) -> void:
	scouts = scouts.filter(func(u): return u.alive)
	if scouts.size() < (2 if known.is_empty() else 1) and sim.time >= next_scout:
		var free: Array = sim.units.filter(func(u): return u.team == ME and u.kind == "goblin" and u.guard and u.target == null)
		if not free.is_empty():
			var u = free[sim.rng.randi() % free.size()]
			u.guard = false
			scouts.append(u)
			next_scout = sim.time + SCOUT_PAUSE
	for u in scouts:
		if u.order != "move":
			var to := _unseen(sim, u.pos)
			if to.x >= 0.0:
				sim.order_move([u], to)


## Somewhere his side has not been, rather close by.
func _unseen(sim, from: Vector2) -> Vector2:
	var best := Vector2(-1, -1)
	var least := INF
	for y in range(6, sim.SIZE, 9):
		for x in range(6, sim.SIZE, 9):
			if not sim.sights[ME].lit(Vector2i(x, y)):
				var d: float = from.distance_to(Vector2(x, y)) + sim.rng.randf() * 40.0
				if d < least:
					least = d
					best = Vector2(x, y)
	return best


## The nearest of your buildings that he knows of.
func goal(from: Vector2) -> Vector2:
	var best := Vector2(-1, -1)
	for b in known.values():
		if best.x < 0.0 or b.pos.distance_to(from) < best.distance_to(from):
			best = b.pos
	return best


## The trained people who march with a raid, for up to this much of its strength.
func muster(sim, strength: float) -> Array:
	var free := band(sim).filter(func(u): return u.level >= 2 and u.guard and u.inside == null and u.order in ["idle", "amove"] and u.target == null)
	var out: Array = []
	for u in free:
		if out.is_empty() or strength >= u.level * LEVEL_WORTH:
			strength -= u.level * LEVEL_WORTH
			u.guard = false
			out.append(u)
	return out


func _command(sim) -> void:
	# Raiders who are done go for the next thing they know of, or look for one.
	for u in sim.units:
		if u.team == ME and not u.guard and u.alive and u.order == "idle" and u.target == null and u.turned <= 0.0 and u.stats.attacks > 0 and u.inside == null and not u in scouts:
			var to := goal(u.pos)
			if to.x >= 0.0 and to.distance_to(u.pos) < 3.0:
				continue
			if to.x < 0.0:
				to = _unseen(sim, u.pos)
			if to.x >= 0.0:
				sim.order_move([u], to, true)
	# Whoever comes near his base meets the whole band.
	for foe in sim.units:
		if foe.team != ME and not foe.hidden and foe.inside == null and sim.buildings.any(func(b): return b.team == ME and b.pos.distance_to(foe.pos) < 11.0):
			var ready := band(sim).filter(func(u): return u.level > 0 and u.guard and u.inside == null and u.order == "idle" and u.target == null and u.pos.distance_to(foe.pos) < 40.0 and u.home.distance_to(foe.pos) < 40.0)
			if not ready.is_empty():
				sim.order_move(ready, foe.pos, true)
			return
