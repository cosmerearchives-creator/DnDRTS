extends RefCounted
## How the warchief plays. He has a realm like you, with the same tree and the same prices. He pays with gold his own
## gatherers bring, and knows only what his side has seen: until a scout finds you, he cannot attack.

const Data = preload("res://scripts/data.gd")
const Realms = preload("res://scripts/realms.gd")
const ME := Data.ENEMY
const MOST := 14          # trained people at the same time, a few at first and one more every so many seconds
const GROWS := 80.0
const MOST_BEASTS := 8    # the same for beasts
const BEASTS_GROW := 150.0
const TIER_FROM := [0, 0, 330, 660, 1050, 1500]   # the game time from which he improves a school to each tier
const LEVEL_WORTH := 1.6  # what a level counts for in a raid, on the scale of the monsters
const BEAST_WORTH := 75.0 # and how much gold of beast counts as one point
const FIRST_SCOUT := 25.0
const SCOUT_PAUSE := 30.0

var realm := {}
var mine := ""            # his building for gold, and who fetches it
var schools: Array = []   # the kinds of buildings his people learn in
var build := {}           # {kind, progress, spent}
var orders := [{}, {}]    # people and beasts: {kind, progress, spent}
var known := {}           # your buildings his side has seen: id -> building
var scouts: Array = []
var next_scout := FIRST_SCOUT
var found_at := -1.0      # when he first saw your base


## Takes up a realm, before the match begins.
func play(sim, id: String) -> void:
	realm = Realms.ALL[id]
	sim.join(realm, Realms.people(realm), ME)
	schools = []
	for who in realm.people.values():
		if not who.needs[0] in schools:
			schools.append(who.needs[0])
	for kind in realm.menu.operational:
		if Data.BUILDINGS[kind].has("gathers"):
			mine = kind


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
		_forge(sim)
		_call(sim)
		_teach(sim)


func has_all_schools(sim) -> bool:
	return schools.all(func(k): return sim.has_building(k, ME))


## His trained people, wherever they are.
func band(sim) -> Array:
	return sim.units.filter(func(u): return u.team == ME and u.alive and (u.kind == "commoner" or Data.CLASSES.has(u.kind)))


## The beasts he has bought. The monsters of the huts are not among them.
func pack(sim) -> Array:
	return sim.units.filter(func(u): return u.team == ME and u.alive and Data.BEASTS.has(u.kind) and not u.gathers())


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
	if b.def.has("gathers"):
		sim.add_unit(b.def.gathers, 0, ME, sim.beside(b, b.pos + Vector2(0, 3)))
	build = {}


func _wanted(sim) -> String:
	var have := {}
	for b in sim.buildings:
		if b.team == ME:
			have[b.kind] = have.get(b.kind, 0) + 1
	var home: String = realm.homes[1] if sim.missing(realm.homes[1], ME).is_empty() else realm.homes[0]
	if not have.has(home) and not realm.homes.any(func(h): return have.has(h)):
		return home
	var rooms: Vector2i = sim.housing(ME)
	for kind in realm.plan:
		if have.get(kind, 0) > 0:
			have[kind] -= 1
		elif sim.missing(kind, ME).is_empty():
			return kind if rooms.y - Data.BUILDINGS[kind].housing <= rooms.x else home
	return home if rooms.y > rooms.x else ""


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
		var d: float = Vector2(at).distance_to(Vector2(sim.SIZE, sim.SIZE) * 0.5 if Data.BUILDINGS[kind].has("weapon") else hall.pos)
		if d < least:
			least = d
			best = at
	return best


func _recruit(sim, rate: float) -> void:
	for i in 2:
		if orders[i].is_empty():
			var kind: String = _next_person(sim) if i == 0 else _next_beast(sim)
			if kind == "":
				continue
			orders[i] = {"kind": kind, "progress": 0.0, "spent": 0}
		var o: Dictionary = orders[i]
		var def: Dictionary = sim.recruit_def(o.kind, ME)
		var from: Array = sim.buildings.filter(func(b): return b.team == ME and b.alive and b.kind == def.needs[0])
		if from.is_empty():
			sim.purse[ME] += o.spent
			orders[i] = {}
			continue
		var r: Array = sim._advance(o.progress, o.spent, def.cost, rate / def.time, ME)
		o.progress = r[0]
		o.spent = r[1]
		if o.progress >= 1.0:
			sim._arrive(o.kind, from[sim.rng.randi() % from.size()], ME)
			orders[i] = {}


## Schools first; while there is one, everyone but the first few waits for the others.
func _next_person(sim) -> String:
	var have := band(sim).size()
	if have >= mini(MOST, 4 + floori(sim.time / GROWS)) * realm.get("crowd", 1.0) or (not has_all_schools(sim) and have >= 4):
		return ""
	var open: Array = realm.people.keys().filter(func(k): return sim.can_recruit(k, ME) and realm.people[k].cost <= maxi(300, sim.purse[ME]) \
		and sim.buildings.any(func(b): return b.team == ME and b.kind == realm.people[k].needs[0] and b.trainees.size() < Data.TRAIN_SLOTS))
	return open[sim.rng.randi() % open.size()] if not open.is_empty() else ""


func _next_beast(sim) -> String:
	var fetchers: int = sim.units.filter(func(u): return u.team == ME and u.gathers()).size()
	var mines: int = sim.buildings.filter(func(b): return b.team == ME and b.kind == mine).size()
	if mines > 0 and fetchers < mines + (1 if sim.time > 240.0 else 0):
		var kinds: Array = realm.menu.monstrous.filter(func(k): return Data.GATHERERS.has(k))
		return kinds[sim.rng.randi() % kinds.size()]
	if not has_all_schools(sim) or pack(sim).size() >= mini(MOST_BEASTS, 1 + floori(sim.time / BEASTS_GROW)):
		return ""
	var open: Array = realm.menu.monstrous.filter(func(k): return not Data.GATHERERS.has(k) and sim.can_recruit(k, ME) and Data.BEASTS[k].cost <= sim.purse[ME])
	return open[sim.rng.randi() % open.size()] if not open.is_empty() else ""


## Sends everyone who can still learn something to school, and improves the schools with what is left.
func _teach(sim) -> void:
	for b in sim.buildings:
		if b.team != ME or not b.kind in schools:
			continue
		b.target_level = b.cap()
		var room: int = Data.TRAIN_SLOTS - b.trainees.size() - sim.units.filter(func(u): return u.goal_building == b).size()
		for u in band(sim):
			if room <= 0 or sim.purse[ME] < 200:
				break
			if u.guard and u.inside == null and u.order == "idle" and u.target == null and sim.can_train(u, b):
				sim.order_train([u], b)
				room -= 1
		if has_all_schools(sim) and b.tier < Data.TIER_CAP.size() - 1 and sim.time > TIER_FROM[b.tier + 1] and sim.purse[ME] > Data.UPGRADE_COST[b.tier] + 400:
			sim.upgrade(b)


func _forge(sim) -> void:
	for b in sim.buildings:
		if b.team == ME and b.def.has("crafts"):
			for id in Data.CRAFTS:
				if sim.purse[ME] > 1200:
					sim.start_craft(b, id)


## Abilities where they do the most: in the thick of a fight, or over your walls.
func _call(sim) -> void:
	for id in realm.powers:
		if not sim.power_ready(id, ME):
			continue
		var best = null
		var most := 0
		for u in sim.units:
			if u.team != ME or not u.alive or u.inside != null or u.gathers():
				continue
			var fights: bool = u.target != null and sim.time - u.struck < 3.0
			var near: Array = []
			match id:
				"rally", "frenzy":
					if fights:
						near = sim.power_catch(id, u.pos, ME)
				"mercy":
					if fights and u.hp * 4 < u.max_hp * 3:
						near = sim.power_catch(id, u.pos, ME).filter(func(o): return o.hp * 5 < o.max_hp * 4)
				"wings":
					var to := goal(u.pos)
					if not u.guard and to.x >= 0.0 and to.distance_to(u.pos) < 22.0 and to.distance_to(u.pos) > 3.0:
						near = sim.power_catch(id, u.pos, ME)
				"avatar", "swarm":
					# With a raid that has arrived, or when his own base is under attack.
					if fights and (u.guard or goal(u.pos).distance_to(u.pos) < 12.0):
						near = [u, u, u]
			if near.size() > most:
				most = near.size()
				best = u
		if most >= (2 if id == "wings" else 3):
			sim.use_power(id, best.pos, ME)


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
			if not sim.sights[ME].knows(Vector2i(x, y)):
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


## The trained people and beasts who march with a raid, for up to this much of its strength.
func muster(sim, strength: float) -> Array:
	var free := (band(sim).filter(func(u): return u.level >= 2) + pack(sim)).filter(func(u): return u.guard and u.inside == null and u.order in ["idle", "amove"] and u.target == null)
	var out: Array = []
	for u in free:
		var worth: float = u.level * LEVEL_WORTH * realm.get("worth", 1.0) if u.level > 0 else Data.BEASTS[u.kind].cost / BEAST_WORTH / Data.BEASTS[u.kind].get("count", 1)
		if out.is_empty() or strength >= worth:
			strength -= worth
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
			var ready := (band(sim).filter(func(u): return u.level > 0) + pack(sim)).filter(func(u): return u.guard and u.inside == null and u.order == "idle" and u.target == null and u.pos.distance_to(foe.pos) < 40.0 and u.home.distance_to(foe.pos) < 40.0)
			if not ready.is_empty():
				sim.order_move(ready, foe.pos, true)
			return
