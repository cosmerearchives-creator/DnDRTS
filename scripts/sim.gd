extends RefCounted
## The whole game state and rules. Knows nothing about drawing or input.

const Data = preload("res://scripts/data.gd")
const Unit = preload("res://scripts/unit.gd")
const Skills = preload("res://scripts/skills.gd")
const Perks = preload("res://scripts/perks.gd")
const Gear = preload("res://scripts/gear.gd")
const Building = preload("res://scripts/building.gd")
const Sight = preload("res://scripts/sight.gd")
const Rival = preload("res://scripts/rival.gd")
const Maps = preload("res://scripts/maps.gd")

const HOUR := 30.0                  # seconds to an hour of the day, so a day takes 12 minutes
const NIGHTFALL := 22.0
const DAWN := 4.0
const SIGHT := 7.5                  # how close a foe must be for people to attack by themselves

var map: Dictionary                 # a row of maps.gd
var SIZE: int
var HOME: Vector2i                  # your town hall
var LAIR: Vector2i                  # the warchief's hall
var OUTPOST: Vector2i               # a goblin camp

var rng := RandomNumberGenerator.new()
var units: Array = []
var buildings: Array = []
var ore := {}        # Vector2i -> gold left
var blocked := {}    # Vector2i -> "tree" / "rock" / "water" / "lava" / "light"
var lights: Array = []  # what shines on the map: {pos, kind, r, seen: whether each side has found it}
var borders := FastNoiseLite.new()
var astar := AStarGrid2D.new()
var climb := AStarGrid2D.new()   # the same for those who walk over rocks and trees
var swim := AStarGrid2D.new()    # and the water, for those who live in it
var sea := false                 # whether this map has water worth sailing
var rockets: Array = []          # those in the air now
var buckets := {}
var sights: Array    # what each side sees
var sight: Sight     # yours
var rival: Rival     # who plays the warchief; nobody in most tests
var others: Array = []  # who plays the rivals, sides 2 and 3
var sides := 2       # you, the warchief and the rivals
var gone: Array = [] # the sides that have fallen
var partner: Rival   # who plays yours; only in tests that watch two of them

var purse := [Data.START_GOLD, Data.START_GOLD]   # what each side has
var gold: int:       # yours
	get:
		return purse[Data.PLAYER]
	set(value):
		purse[Data.PLAYER] = value
var build := {}      # {kind, progress, spent, ready}
var peoples := [{}, {}]   # what each side can recruit: id -> what the unit builder or realms.gd made; see builds.gd
var builds: Dictionary:
	get:
		return peoples[Data.PLAYER]
	set(v):
		peoples[Data.PLAYER] = v
var fallen: Array = []  # where people died lately, for a lich to raise
var met := {}           # kinds of monster that have raided you
var zones: Array = []   # spells that stay for a while
var lines := [{"list": [], "progress": 0.0, "spent": 0}, {"list": [], "progress": 0.0, "spent": 0}]   # people and beasts on order
var recruits: Array:
	get:
		return lines[0].list
var realms := [{}, {}]  # the faction each side plays, a row of realms.gd, or nothing
var realm: Dictionary:
	get:
		return realms[Data.PLAYER]
	set(v):
		realms[Data.PLAYER] = v
var craft := [{}, {}]   # what each side's forges have made: id of CRAFTS -> how many times

var charge := [{}, {}]  # each side's abilities and superpowers: id of POWERS -> 0 to 1, ready at 1

var time := 0.0
var wave := 0
var next_raid := INF     # no waves in a match, see _tick_raids()
var result := ""     # "", "victory", "defeat"
var effects: Array = []
var messages: Array = []
var next_id := 1
var ticks := 0


func _init(seed_value: int = 7, map_id: String = "three_lands") -> void:
	map = Maps.ALL[map_id]
	SIZE = map.size
	HOME = map.home
	LAIR = map.lair
	OUTPOST = map.get("outpost", map.lair)
	sights = [Sight.new(SIZE, Data.PLAYER), Sight.new(SIZE, Data.ENEMY)]
	sight = sights[Data.PLAYER]
	rng.seed = seed_value
	borders.seed = map.borders
	borders.frequency = 0.035
	sea = map.get("sea", false)
	for grid in [astar, climb, swim]:
		grid.region = Rect2i(0, 0, SIZE, SIZE)
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()


## rivals: how many others play for themselves, each with a hall like yours. The map needs a home for each of them.
## They wait until somebody tells them which realm to play; see play() in rival.gd.
func new_game(rivals: int = 0) -> void:
	for i in rivals:
		sides += 1
		sights.append(Sight.new(SIZE, sides - 1))
		purse.append(Data.START_GOLD)
		for row in [peoples, realms, craft, charge]:
			row.append({})
		others.append(Rival.new(sides - 1))
	for lake in map.lakes:
		_blob(Vector2i(lake[0], lake[1]), lake[2], "water")
	for y in SIZE:
		for x in SIZE:
			swim.set_point_solid(Vector2i(x, y), blocked.get(Vector2i(x, y), "") != "water")
	for field in map.gold:
		_ore_field(Vector2i(field[0], field[1]), field[2])
	for l in map.lights:
		add_light(l[2], Vector2i(l[0], l[1]))
	rival = Rival.new()
	_grow_scenery()
	_fill_pockets()
	_settle(Data.PLAYER, HOME)
	for i in rivals:
		_settle(2 + i, map.homes[i])
	add_building("stronghold", Data.ENEMY, LAIR)
	add_building("hut", Data.ENEMY, LAIR + Vector2i(-5, 0))
	add_building("hut", Data.ENEMY, LAIR + Vector2i(1, 6))
	add_building("gloom", Data.ENEMY, LAIR + Vector2i(-5, 4))
	for p in [Vector2(-6, 4), Vector2(-5, 5), Vector2(-4, 6), Vector2(-3, 7), Vector2(-1, 9)]:
		_spawn_guard("goblin", Vector2(LAIR) + p)
	for p in [Vector2(-3, 4), Vector2(-2, 6)]:
		_spawn_guard("orc", Vector2(LAIR) + p)
	_spawn_guard("ogre", Vector2(LAIR) + Vector2(-1.5, 3.5))
	for p in [["skeleton", -5, 2], ["skeleton", 0, 9], ["shaman", -1, 4], ["troll", -4, 4], ["troll", 0, 7], ["giant", -2, 5], ["lich", 0, 4], ["dragon", -3, 3]]:
		_spawn_guard(p[0], Vector2(LAIR) + Vector2(p[1], p[2]))
	# The one that lives here is ancient.
	units[-1].max_hp = 546
	units[-1].hp = 546
	units[-1].stats.dice = [4, 10]
	if map.has("outpost"):
		add_building("hut", Data.ENEMY, OUTPOST)
		for p in [Vector2(-1, 3), Vector2(1, 3), Vector2(3, 2)]:
			_spawn_guard("goblin", Vector2(OUTPOST) + p)
		_spawn_guard("orc", Vector2(OUTPOST) + Vector2(3, 0))
	rival.play(self, "ember")
	for s in sights:
		s.refresh(self)


## A hall with five people, for anyone but the warchief.
func _settle(team: int, at: Vector2i) -> void:
	add_building("hall", team, at)
	for i in 5:
		add_unit("commoner", 0, team, Vector2(at) + Vector2(4.5 + i % 3, 3.5 + floori(i / 3.0))).guard = team != Data.PLAYER


## What the messages call a side.
func title(team: int) -> String:
	return "You" if team == Data.PLAYER else "The warchief" if team == Data.ENEMY else str(realms[team].get("name", "A rival"))


## How dead (x) and how snowy (y) the land is here, 0 to 1. Neither means forest.
func land(p: Vector2) -> Vector2:
	var near := [INF, INF, INF]
	for s in map.lands:
		near[s[2]] = minf(near[s[2]], p.distance_to(Vector2(s[0], s[1])))
	var wobble := borders.get_noise_2dv(p) * 14.0
	return Vector2(smoothstep(3.0, -3.0, near[1] - minf(near[0], near[2]) + wobble),
		smoothstep(3.0, -3.0, near[2] - minf(near[0], near[1]) + wobble))


## Groves and boulder fields, thin enough to see through but not to walk straight through.
func _grow_scenery() -> void:
	var clearings: Array = [HOME, LAIR, OUTPOST] + map.get("homes", [])
	var wide := SIZE * SIZE / 16384.0  # as many on every map for its size
	for i in roundi(380 * wide):
		var at := Vector2i(rng.randi_range(1, SIZE - 2), rng.randi_range(1, SIZE - 2))
		var grove := i < 90 * wide
		var clear := 13.0 if grove else 9.0
		if clearings.any(func(c): return Vector2(at - c).length() < clear):
			continue
		var r := rng.randi_range(2, 4) if grove else 0
		var type := "rock" if rng.randf() < 0.25 else "tree"
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var c := at + Vector2i(x, y)
				if Vector2(x, y).length() <= r and rng.randf() < 0.62 and is_free(c) and not ore.has(c) and not lights.any(func(l): return l.pos.distance_to(Vector2(c)) < 3.0):
					blocked[c] = type
					_solid(c, true)


## Closes clearings that scenery has cut off, so that nobody can end up stuck in one.
func _fill_pockets() -> void:
	var reached := {HOME: true}
	var open: Array = [HOME]
	while not open.is_empty():
		var c: Vector2i = open.pop_back()
		for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not reached.has(n) and is_free(n):
				reached[n] = true
				open.append(n)
	for y in SIZE:
		for x in SIZE:
			var c := Vector2i(x, y)
			if is_free(c) and not reached.has(c) and not ore.has(c):
				blocked[c] = "tree" if blocked.get(c + Vector2i(0, 1), "tree") == "tree" else "rock"
				_solid(c, true)


## Something that shines, for everyone who has found it.
func add_light(kind: String, at: Vector2i) -> void:
	var def: Dictionary = Maps.LIGHTS[kind]
	lights.append({"pos": Vector2(at) + Vector2(0.5, 0.5), "kind": kind, "r": def.r, "seen": range(sides).map(func(_i): return false)})
	for y in range(-def.wide, def.wide + 1):
		for x in range(-def.wide, def.wide + 1):
			if Vector2(x, y).length() < def.wide:
				blocked[at + Vector2i(x, y)] = "lava" if kind == "lava" else "light"
				_solid(at + Vector2i(x, y), true)


func _blob(center: Vector2i, r: int, type: String) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if Vector2(x, y).length() < r - rng.randf() * 1.2:
				var c := center + Vector2i(x, y)
				blocked[c] = type
				_solid(c, true)


func _ore_field(center: Vector2i, r: int) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var c := center + Vector2i(x, y)
			if Vector2(x, y).length() < r - rng.randf() and is_free(c):
				ore[c] = 800


# --- time of day ---------------------------------------------------------

## The time on the clock, 0 to 24.
func hour() -> float:
	return fmod(map.starts + time / HOUR, 24.0)


## At night people only see what is near them, or near a light. See sight.gd.
func is_night() -> bool:
	return hour() >= NIGHTFALL or hour() < DAWN


## How dark the sky is, 0 to 1. It turns slowly, before nightfall and after dawn.
func darkness() -> float:
	var h := hour()
	return smoothstep(NIGHTFALL - 1.5, NIGHTFALL, h) if h > 12.0 else smoothstep(DAWN + 1.5, DAWN, h)


## Tells you when the light changes.
func _tick_clock(dt: float) -> void:
	var before := fmod(hour() - dt / HOUR + 24.0, 24.0)
	for news in [[NIGHTFALL - 1.0, "Dusk is falling. Soon you will only see what is near your people, or near a light."],
			[NIGHTFALL, "Night has fallen"], [DAWN, "Dawn breaks"]]:
		if before < news[0] and hour() >= news[0]:
			say(news[1])


# --- map helpers ---------------------------------------------------------

func is_free(c: Vector2i) -> bool:
	return astar.is_in_boundsv(c) and not astar.is_point_solid(c)


## Closes a cell or opens it again.
func _solid(c: Vector2i, yes: bool) -> void:
	astar.set_point_solid(c, yes)
	climb.set_point_solid(c, yes and not blocked.get(c, "") in ["tree", "rock"])


## Whether this one can stand there. Flyers do not ask.
func _fits(u, c: Vector2i) -> bool:
	if u.swims:
		return is_water(c)
	return is_free(c) or (u.climbs and climb.is_in_boundsv(c) and not climb.is_point_solid(c))


func is_water(c: Vector2i) -> bool:
	return swim.is_in_boundsv(c) and not swim.is_point_solid(c)


func nearest_water(c: Vector2i, from: Vector2 = Vector2(-1, -1)) -> Vector2i:
	c = c.clamp(Vector2i.ZERO, Vector2i.ONE * (SIZE - 1))
	if is_water(c):
		return c
	var toward: Vector2 = from if from.x >= 0 else Vector2(c)
	for r in range(1, 56):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for i in range(-r, r + 1):
			for n in [c + Vector2i(i, -r), c + Vector2i(i, r), c + Vector2i(-r, i), c + Vector2i(r, i)]:
				if is_water(n):
					var d := (Vector2(n) + Vector2(0.5, 0.5)).distance_squared_to(toward)
					if d < best_d:
						best_d = d
						best = n
		if best.x >= 0:
			return best
	return c


## The closest place to this one where it can be: land, or water for those who swim.
func nearest_fit(u, c: Vector2i, from: Vector2 = Vector2(-1, -1)) -> Vector2i:
	return nearest_water(c, from) if u.swims else nearest_free(c, from)


func nearest_free(c: Vector2i, from: Vector2 = Vector2(-1, -1)) -> Vector2i:
	c = c.clamp(Vector2i.ZERO, Vector2i.ONE * (SIZE - 1))
	if is_free(c):
		return c
	var toward: Vector2 = from if from.x >= 0 else Vector2(c)
	for r in range(1, 14):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var n := c + Vector2i(x, y)
				if is_free(n):
					var d := (Vector2(n) + Vector2(0.5, 0.5)).distance_squared_to(toward)
					if d < best_d:
						best_d = d
						best = n
		if best.x >= 0:
			return best
	return c


## Closest walkable cell touching a building.
func beside(b, from: Vector2) -> Vector2:
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in range(-1, b.size + 1):
		for x in range(-1, b.size + 1):
			var c: Vector2i = b.cell + Vector2i(x, y)
			if is_free(c):
				var d := (Vector2(c) + Vector2(0.5, 0.5)).distance_squared_to(from)
				if d < best_d:
					best_d = d
					best = c
	if best.x < 0:
		best = nearest_free(b.cell, from)
	return Vector2(best) + Vector2(0.5, 0.5)


func gap(u, t) -> float:
	if t.is_building:
		return t.distance_to(u.pos)
	return u.pos.distance_to(t.pos)


func say(text: String) -> void:
	messages.append({"text": text, "time": time})
	if messages.size() > 5:
		messages.pop_front()


# --- creating things -----------------------------------------------------

func add_unit(kind: String, level: int, team: int, at: Vector2):
	var u := Unit.new()
	u.id = next_id
	next_id += 1
	u.team = team
	u.setup(kind, level)
	u.pos = Vector2(nearest_fit(u, Vector2i(at.floor()))) + Vector2(0.5, 0.5)
	u.home = u.pos
	u.think = rng.randf() * 0.4
	if u.gathers():
		u.order = "harvest"
	if rival != null:
		for side in sides:
			u.hide_from(side, side != team and not sights[side].lit(Vector2i(u.pos.floor())))
	units.append(u)
	return u


func _spawn_guard(kind: String, at: Vector2) -> void:
	add_unit(kind, 0, Data.ENEMY, at).guard = true


func add_building(kind: String, team: int, at: Vector2i):
	var b := Building.new()
	b.id = next_id
	next_id += 1
	b.team = team
	b.setup(kind, at)
	b.spawn_timer = 20.0
	buildings.append(b)
	for y in b.size:
		for x in b.size:
			_solid(at + Vector2i(x, y), true)
	# Shove anyone standing on the site to the edge.
	for u in units:
		if u.inside == null and not u.rocket and not _fits(u, Vector2i(u.pos.floor())):
			u.pos = Vector2(nearest_free(Vector2i(u.pos.floor()), u.pos)) + Vector2(0.5, 0.5)
		u.repath = 0.0
		if u.path.size() > 0:
			_set_path(u, u.path[-1])
	sights[team].refresh(self)
	return b


func has_building(kind: String, team: int = Data.PLAYER) -> bool:
	return buildings.any(func(b): return b.kind == kind and b.team == team and b.alive)


func can_place(kind: String, at: Vector2i, team: int = Data.PLAYER) -> bool:
	var size: int = Data.BUILDINGS[kind].size
	for y in size:
		for x in size:
			var c := at + Vector2i(x, y)
			if not is_free(c) or ore.has(c) or not sights[team].knows(c):
				return false
			for u in units:
				if u.team != team and not u.rocket and Vector2i(u.pos.floor()) == c:
					return false
	var site := Rect2i(at, Vector2i.ONE * size)
	var def: Dictionary = Data.BUILDINGS[kind]
	if def.has("shore") and not on_shore(at, size):
		return false
	for b in buildings:
		if b.team == team and not b.def.has("wall") and not b.def.has("roams") and Rect2i(b.cell, Vector2i.ONE * b.size).grow(def.get("reach", Data.BUILD_RADIUS)).intersects(site):
			return true
	var roams: float = Data.BUILDINGS[kind].get("roams", 0.0)
	return roams > 0.0 and units.any(func(u): return u.team == team and u.alive and u.inside == null and not u.gathers() and u.pos.distance_to(site.get_center()) <= roams)


## Whether a site of this size touches the water.
func on_shore(at: Vector2i, size: int) -> bool:
	for y in range(-1, size + 1):
		for x in range(-1, size + 1):
			if is_water(at + Vector2i(x, y)):
				return true
	return false


## Whether a map without a sea leaves this out: a yard, or what only comes from one.
func dry(kind: String) -> bool:
	return not sea and (Data.BUILDINGS.get(kind, {}).has("shore") or Data.BEASTS.get(kind, {}).has("swims"))


# --- player commands -----------------------------------------------------

## Gives a side its realm. Your own people take the place of the commoners you begin with.
func join(with: Dictionary, people: Dictionary, team: int = Data.PLAYER) -> void:
	realms[team] = with
	peoples[team] = people
	for b in buildings:
		if b.team == team and b.kind in ["hall", "stronghold"] and with.has("hall"):
			b.look = with.hall[0]
			if team != Data.ENEMY:
				b.def = b.def.merged({"name": with.hall[1]}, true)
	var start: Array = with.start.duplicate() if team != Data.ENEMY else []
	for u in units:
		if u.team == team and u.kind == "commoner" and not start.is_empty():
			_enlist(u, people[start.pop_front()], 1)
	# Some realms begin with more of them than usual.
	var hall = null
	for b in buildings:
		if b.team == team and b.kind == "hall":
			hall = b
	for i in start.size() if hall != null else 0:
		var u = add_unit("commoner", 0, team, beside(hall, hall.pos + Vector2(4, 1 + i * 0.7)))
		u.guard = team != Data.PLAYER
		_enlist(u, people[start[i]], 1)


func _enlist(u, who: Dictionary, level: int) -> void:
	u.build = who
	u.kind = who.kind
	u.level = level
	u.refresh(true)


## What a building needs to have standing before it. A realm may bend that.
func needs(kind: String, team: int = Data.PLAYER) -> Array:
	return realms[team].get("needs", {}).get(kind, Data.BUILDINGS[kind].needs)


## The names of whatever is still missing for a building, a unit or a beast.
func missing(kind: String, team: int = Data.PLAYER) -> Array:
	var all: Array = Data.POWERS[kind].needs if Data.POWERS.has(kind) else needs(kind, team) if Data.BUILDINGS.has(kind) else recruit_def(kind, team).needs
	return all.filter(func(n): return not has_building("stronghold" if n == "hall" and team == Data.ENEMY else n, team)).map(func(n): return Data.BUILDINGS[n].name)


func unlocked(kind: String) -> bool:
	return missing(kind).is_empty() and has_building("hall")


## Whether a side's strongest things are open. Without a realm nothing stands in the way.
func risen(team: int = Data.PLAYER) -> bool:
	return realms[team].is_empty() or has_building(realms[team].last, team)


func start_build(kind: String) -> bool:
	if not build.is_empty() or not unlocked(kind):
		return false
	build = {"kind": kind, "progress": 0.0, "spent": 0, "ready": false}
	return true


func cancel_build() -> void:
	if not build.is_empty():
		gold += build.spent
		build = {}


func place_build(at: Vector2i) -> bool:
	if build.is_empty() or not build.ready or not can_place(build.kind, at):
		return false
	var b = add_building(build.kind, Data.PLAYER, at)
	build = {}
	if b.def.has("gathers"):
		add_unit(b.def.gathers, 0, Data.PLAYER, beside(b, b.pos + Vector2(0, 3)))
	if b.def.has("wall"):
		_join_wall(b)
		if gold >= b.def.cost:   # the next piece is ready at once
			gold -= b.def.cost
			build = {"kind": b.kind, "progress": 1.0, "spent": b.def.cost, "ready": true}
	return true


## Fills the gap to the nearest piece of wall in line with this one, as far as the gold goes.
func _join_wall(b) -> void:
	var walls := {}
	for o in buildings:
		if o.team == b.team and o != b and o.def.has("wall"):
			walls[o.cell] = true
	var best: Array = []
	var found := false
	for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
		var between: Array = []
		for i in range(1, Data.WALL_REACH + 1):
			var c: Vector2i = b.cell + d * i
			if walls.has(c):
				if not found or between.size() < best.size():
					found = true
					best = between
				break
			if not can_place(b.kind, c, b.team):
				break
			between.append(c)
	for c in best:
		if purse[b.team] >= b.def.cost:
			purse[b.team] -= b.def.cost
			add_building(b.kind, b.team, c)


## What the menus need to know about a commoner, a beast or a build. It comes out of the first building it needs.
func recruit_def(kind: String, team: int = Data.PLAYER) -> Dictionary:
	if peoples[team].has(kind):
		var c: Dictionary = Data.RECRUITS.commoner
		var who: Dictionary = peoples[team][kind]
		if who.has("needs"):
			return {"name": who.many, "cost": who.cost, "time": c.time * (1.0 + 0.4 * (who.count - 1)), "needs": who.needs, "school": who.needs[0]}
		var school := Data.school_of(who.kind)
		return {"name": who.name, "cost": c.cost + Gear.price(who.gear), "time": c.time, "needs": [c.needs, school], "school": school}
	if Data.BEASTS.has(kind):
		if realms[team].get("needs", {}).has(kind):
			return Data.BEASTS[kind].merged({"needs": realms[team].needs[kind]}, true)
		return Data.BEASTS[kind]
	var def: Dictionary = Data.RECRUITS[kind].duplicate()
	def.needs = [def.needs]
	return def


## The order book a kind belongs in: people or beasts. Both work at the same time.
func line_of(kind: String) -> Dictionary:
	return lines[1 if Data.BEASTS.has(kind) or Data.GATHERERS.has(kind) else 0]


## A hero who is alive or on order cannot be called a second time.
func taken(kind: String, team: int = Data.PLAYER) -> bool:
	var most: int = peoples[team][kind].get("most", 0) if peoples[team].has(kind) else 0
	return most > 0 and (recruits.count(kind) if team == Data.PLAYER else 0) + units.filter(func(u): return u.team == team and u.build.get("id", "") == kind).size() >= most


func can_recruit(kind: String, team: int = Data.PLAYER) -> bool:
	return missing(kind, team).is_empty() and not taken(kind, team)


func queue_recruit(kind: String) -> bool:
	var line := line_of(kind)
	if line.list.size() >= 20 or not can_recruit(kind):
		return false
	line.list.append(kind)
	return true


func cancel_recruit(kind: String) -> void:
	var line := line_of(kind)
	var i: int = line.list.rfind(kind)
	if i < 0:
		return
	if i == 0:
		gold += line.spent
		line.spent = 0
		line.progress = 0.0
	line.list.remove_at(i)


## How often a side's forges have made something.
func crafted(id: String, team: int = Data.PLAYER) -> int:
	return craft[team].get(id, 0)


## What stands in the way of making this now, or "" if nothing does.
func craft_block(b, id: String) -> String:
	var n := crafted(id, b.team)
	if n >= Data.CRAFTS[id].cost.size():
		return "Finished"
	if buildings.any(func(o): return o.team == b.team and o.making == id):
		return "Being made"
	if b.upgrading > 0.0:
		return "Busy"
	if n > 0 and not risen(b.team):
		return "Needs " + Data.BUILDINGS[realms[b.team].last].name
	return "" if purse[b.team] >= Data.CRAFTS[id].cost[n] else "Not enough gold"


func start_craft(b, id: String) -> bool:
	if not b.def.has("crafts") or craft_block(b, id) != "":
		return false
	purse[b.team] -= Data.CRAFTS[id].cost[crafted(id, b.team)]
	b.making = id
	b.upgrade_time = Data.CRAFT_TIME
	b.upgrading = Data.CRAFT_TIME
	return true


func upgrade(b) -> bool:
	if not b.def.has("teaches") or b.tier >= Data.TIER_CAP.size() - 1 or b.upgrading > 0.0 or (Data.TIER_CAP[b.tier] >= 10 and not risen(b.team)) or purse[b.team] < Data.UPGRADE_COST[b.tier]:
		return false
	purse[b.team] -= Data.UPGRADE_COST[b.tier]
	b.upgrade_time = Data.UPGRADE_TIME
	b.upgrading = Data.UPGRADE_TIME
	return true


func sell(b) -> void:
	if b.team != Data.PLAYER or not b.alive:
		return
	gold += floori(b.def.cost * 0.5)
	b.hp = 0
	_kill(b, null)


func eject(b) -> void:
	for u in b.trainees.duplicate():
		_leave(u, b)


## Whether a unit made to a plan, or anyone of a class, learns at this kind of building.
func learns_at(who: Dictionary, kind: String, b) -> bool:
	return who.needs[0] == b.kind if who.has("needs") else (who.kind if not who.is_empty() else kind) in b.def.teaches


func can_train(u, b) -> bool:
	return b.alive and b.team == u.team and b.def.has("teaches") and u.level < mini(b.target_level, u.cap()) \
		and ((u.kind == "commoner" and u.build.is_empty() and not b.def.teaches.is_empty()) or learns_at(u.build, u.kind, b))


func order_move(group: Array, to: Vector2, attack_move: bool = false) -> void:
	var spots := _formation(to, group.size())
	var i := 0
	for u in group:
		_clear_orders(u)
		u.order = "amove" if attack_move and not u.gathers() else "move"
		u.dest = spots[i]
		_set_path(u, spots[i])
		i += 1


func order_attack(group: Array, target) -> void:
	for u in group:
		if u.stats.attacks == 0 or not can_hit(u, target):
			continue
		_clear_orders(u)
		u.order = "attack"
		u.target = target


## Attacks whatever you say, your own people and buildings too, or bare ground when foe is null. Goes on until told otherwise.
func order_force(group: Array, foe, at: Vector2) -> void:
	for u in group:
		if u.stats.attacks == 0 or u == foe or (foe != null and not can_hit(u, foe)):
			continue
		_clear_orders(u)
		u.order = "force"
		u.target = foe if foe != null else _mark(at)


## A spot on the ground that can be aimed at like a unit. It belongs to nobody and is never on the map.
func _mark(at: Vector2):
	var mark := Unit.new()
	mark.team = -1
	mark.setup("commoner", 0)
	mark.home = at.clamp(Vector2(0.5, 0.5), Vector2.ONE * (SIZE - 0.5))
	mark.pos = mark.home
	return mark


## Commoners learn the given class or build. Returns how many of the group could go and train there.
func order_train(group: Array, b, learn: String = "") -> int:
	var sent := 0
	for u in group:
		if builds.has(learn) and u.kind == "commoner":
			u.build = builds[learn]
		if can_train(u, b):
			_clear_orders(u)
			u.order = "train"
			u.goal_building = b
			if not u.build.is_empty():
				u.learn = u.build.kind
			else:
				u.learn = learn if learn in b.def.teaches else b.def.teaches[0]
			_set_path(u, beside(b, u.pos))
			sent += 1
	return sent


func order_harvest(group: Array) -> void:
	for u in group:
		if u.gathers():
			_clear_orders(u)
			u.order = "harvest"


func order_stop(group: Array) -> void:
	for u in group:
		_clear_orders(u)


func _clear_orders(u) -> void:
	u.order = "idle"
	u.target = null
	u.goal_building = null
	u.path = PackedVector2Array()
	u.path_i = 0
	u.stuck = 0.0
	u.repath = 0.0
	u.ore_cell = Vector2i(-1, -1)


func _formation(to: Vector2, count: int) -> Array:
	var origin := nearest_free(Vector2i(to.floor()))
	var spots: Array = []
	var seen := {origin: true}
	var open: Array = [origin]
	while not open.is_empty() and spots.size() < count:
		var c: Vector2i = open.pop_front()
		spots.append(Vector2(c) + Vector2(0.5, 0.5))
		for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not seen.has(n) and is_free(n):
				seen[n] = true
				open.append(n)
	while spots.size() < count:
		spots.append(Vector2(origin) + Vector2(0.5, 0.5))
	return spots


# --- simulation ----------------------------------------------------------

## How many workers a side's buildings can house, and how many they need. Your army does not count.
func housing(team: int = Data.PLAYER) -> Vector2i:
	var made := 0
	var used := 0
	for b in buildings:
		if b.team == team:
			if b.def.housing > 0:
				made += b.def.housing
			else:
				used -= b.def.housing
	return Vector2i(made, used)


## Everything you build or train runs at half speed without enough housing.
func work_rate(team: int = Data.PLAYER) -> float:
	var m := housing(team)
	return 1.0 if m.x >= m.y else 0.5


func tick(dt: float) -> void:
	for e in effects:
		e.t += dt
	effects = effects.filter(func(e): return e.t < e.dur)
	if result != "":
		return
	time += dt
	ticks += 1
	_tick_clock(dt)
	var rates := range(sides).map(func(side): return work_rate(side))
	_tick_production(dt * rates[Data.PLAYER])
	if rival != null and ticks % 30 == 0:
		rival.tick(self)
	for o in others:
		if ticks % 30 == (o.me - 1) * 10 and not o.me in gone:
			o.tick(self)
	if partner != null and ticks % 30 == 15:
		partner.tick(self)
	buckets.clear()
	rockets = units.filter(func(u): return u.rocket)
	for u in units:
		if u.inside == null and not u.rocket:
			var c := Vector2i(u.pos.floor())
			if not buckets.has(c):
				buckets[c] = []
			buckets[c].append(u)
	for b in buildings.duplicate():
		if b.alive:
			_tick_building(b, dt, rates[b.team])
	for u in units.duplicate():
		if u.alive and u.inside == null:
			_tick_unit(u, dt)
	_tick_zones()
	_tick_powers(dt, rates)
	if ticks % 3 == 0:
		# You look around every other time, whatever the number of sides; the rest take turns.
		var turn := floori(ticks / 3.0)
		sights[0 if turn % 2 == 0 else 1 + floori(turn / 2.0) % (sides - 1)].refresh(self)
	units = units.filter(func(u): return u.alive)
	buildings = buildings.filter(func(b): return b.alive)
	_tick_raids()
	_judge()


## A side is out when all it has left are walls and lanterns. The last player standing wins. Against rivals the warchief
## may stay where he is; without any it is he who has to fall.
func _judge() -> void:
	for side in range(1, sides):
		if not side in gone and not _stands(side):
			_fall(side)
	if range(2, sides).all(func(side): return side in gone) if sides > 2 else Data.ENEMY in gone:
		result = "victory"
	elif not _stands(Data.PLAYER):
		result = "defeat"


func _stands(side: int) -> bool:
	return buildings.any(func(b): return b.team == side and not b.def.has("roams") and not b.def.has("wall"))


## Whoever is left of a side that has lost its base goes away.
func _fall(side: int) -> void:
	gone.append(side)
	if sides == 2:
		return
	say("Out of the match: %s!" % title(side))
	for b in buildings.duplicate():
		if b.team == side:
			_kill(b, null)
	for u in units:
		if (u.loyal if u.turned > 0.0 else u.team) == side:
			u.alive = false
			effects.append({"type": "death", "from": u.pos, "to": u.pos, "t": 0.0, "dur": 0.7})
	units = units.filter(func(u): return u.alive)
	buildings = buildings.filter(func(b): return b.alive)


## Red Alert style: the price drains as the work progresses, and stalls when broke.
func _advance(progress: float, spent: int, cost: int, step: float, team: int = Data.PLAYER) -> Array:
	var wanted := minf(1.0, progress + step)
	var due := roundi(cost * wanted) - spent
	if due > purse[team]:
		return [progress, spent]
	purse[team] -= due
	return [wanted, spent + due]


func _tick_production(dt: float) -> void:
	if not build.is_empty() and not build.ready:
		var def: Dictionary = Data.BUILDINGS[build.kind]
		var r := _advance(build.progress, build.spent, def.cost, dt / def.time)
		build.progress = r[0]
		build.spent = r[1]
		if build.progress >= 1.0:
			build.ready = true
			say("%s ready to place" % def.name)
	for line in lines:
		if not line.list.is_empty():
			_tick_line(line, dt)


func _tick_line(line: Dictionary, dt: float) -> void:
	var kind: String = line.list[0]
	var rec := recruit_def(kind)
	var source = null
	for b in buildings:
		if b.team == Data.PLAYER and b.alive and b.kind == rec.needs[0]:
			source = b
			break
	if source == null:
		return
	var r2 := _advance(line.progress, line.spent, rec.cost, dt / rec.time)
	line.progress = r2[0]
	line.spent = r2[1]
	if line.progress >= 1.0:
		line.list.pop_front()
		line.progress = 0.0
		line.spent = 0
		_arrive(kind, source, Data.PLAYER)


## Someone who has been paid for comes out of a building. People who still have to learn go to their school.
func _arrive(kind: String, source, team: int) -> void:
	var out := beside(source, source.pos + Vector2(3, 3))
	var who: Dictionary = peoples[team].get(kind, {})
	for i in who.get("count", 1) if not who.is_empty() else Data.BEASTS.get(kind, {}).get("count", 1):
		var u = add_unit("commoner" if not who.is_empty() else kind, 0, team, out)
		u.guard = team != Data.PLAYER or partner != null
		if not who.is_empty():
			u.build = who
			if who.get("starts", 0) > 0:
				_enlist(u, who, who.starts)
				if team == Data.PLAYER:
					say("%s has answered the call" % who.name)
			var wanted: String = recruit_def(kind, team).school
			var school = null
			for b in buildings:
				if b.team == team and b.alive and b.kind == wanted and (school == null or b.trainees.size() < school.trainees.size()):
					school = b
			if school != null and order_train([u], school) > 0:
				continue
		if u.kind == "commoner":
			order_move([u], out + Vector2(rng.randf_range(0, 3), rng.randf_range(0, 3)))


func _tick_building(b, dt: float, rate: float) -> void:
	if b.upgrading > 0.0:
		b.upgrading -= dt * rate
		if b.upgrading <= 0.0:
			var was_max: bool = b.target_level == b.cap()
			if b.making != "":
				craft[b.team][b.making] = crafted(b.making, b.team) + 1
				if b.team == Data.PLAYER:
					say("%s: ready, for your whole army" % Data.CRAFTS[b.making].name)
				b.making = ""
				return
			b.tier += 1
			if was_max:
				b.target_level = b.cap()
			if b.team == Data.PLAYER:
				say("%s is now tier %d: trains to level %d" % [b.def.name, b.tier, b.cap()])
	elif not b.trainees.is_empty():
		for u in b.trainees.duplicate():
			_tick_trainee(u, b, dt * rate)
	if b.def.has("weapon"):
		b.cooldown -= dt
		if b.cooldown <= 0.0 and rate >= 1.0:
			var t = _find_target(b, b.def.weapon.range)
			if t != null:
				b.cooldown = Data.ROUND
				if b.def.weapon.range >= Data.LONG:
					b.exposed = time + Data.EXPOSED
				_strike(b, t, b.def.weapon, b.def.weapon.get("throws", "bolt"), 0, b.def.weapon.get("col", ""))
	if b.def.has("burns") and rate >= 1.0 and ticks % 15 == b.id % 15:
		for u in units:
			if u.team != b.team and u.alive and not u.rocket and u.inside == null and u.pos.distance_to(b.pos) <= b.def.burns + u.radius():
				if u.burn_left <= 0.0:
					u.burn_tick = time + 1.0
					u.burn_by = b
				u.burn_left = maxf(u.burn_left, Data.SCORCH)
	if b.kind == "hut":
		b.spawn_timer -= dt
		if b.spawn_timer <= 0.0:
			b.spawn_timer = 25.0
			var guards := units.filter(func(u): return u.guard and Data.MONSTERS.has(u.kind)).size()
			var late := maxi(0, floori((time - 110.0) / 100.0))  # the longer the match, the more and the tougher
			if guards < 20 + mini(late, 8):
				var kind := "orc" if rng.randf() < 0.35 else "goblin"
				var tougher := ["skeleton", "ogre", "shaman", "troll", "giant"].filter(func(k): return late > Data.MONSTERS[k].wave)
				if not tougher.is_empty() and rng.randf() < 0.45:
					kind = tougher[rng.randi() % tougher.size()]
				_spawn_guard(kind, beside(b, b.pos + Vector2(-2, 3)))


func _tick_trainee(u, b, dt: float) -> void:
	if u.level >= mini(b.target_level, u.cap()):
		_leave(u, b)
		return
	var next: int = u.level + 1
	if u.train_progress <= 0.0:
		if purse[b.team] < _lesson_cost(u):
			return
		purse[b.team] -= _lesson_cost(u)
	u.train_progress += dt * (1.0 + u.perk("study")) / Data.train_time(next)
	if u.train_progress >= 1.0:
		u.train_progress = 0.0
		if u.kind == "commoner":
			u.kind = u.learn
		u.level = next
		u.xp = 0
		u.refresh(true)
		if u.level >= mini(b.target_level, u.cap()):
			_leave(u, b)


func _lesson_cost(u) -> int:
	return roundi(Data.train_cost(u.level + 1) * (1.0 - u.perk("thrift") + (Gear.lessons(u.build.gear) if not u.build.is_empty() else 0.0)))


func _enter(u, b) -> void:
	_clear_orders(u)
	u.inside = b
	u.pos = b.pos
	u.train_progress = 0.0
	b.trainees.append(u)


func _leave(u, b) -> void:
	# Leaving mid-lesson refunds the unfinished level.
	if u.train_progress > 0.0:
		purse[b.team] += _lesson_cost(u)
		u.train_progress = 0.0
	b.trainees.erase(u)
	u.inside = null
	u.pos = beside(b, b.pos + Vector2(rng.randf_range(-3, 3), 3))
	order_move([u], u.pos + Vector2(rng.randf_range(-1, 2), rng.randf_range(1, 3)))


## Waves of monsters on a clock, each stronger than the last. No match has them: they wait for a mode of their own,
## which only has to set next_raid.
func _tick_raids() -> void:
	if time < next_raid:
		return
	next_raid = time + 100.0
	var huts := buildings.filter(func(b): return b.kind == "hut")
	if huts.is_empty() or units.filter(func(u): return u.team == Data.ENEMY and not u.guard).size() > 50:
		return
	wave += 1
	var goal := Vector2(HOME)
	for b in buildings:
		if b.team == Data.PLAYER:
			goal = b.pos
			break
	var raiders: Array = []
	var news := ""
	for kind in raid_party(wave):
		var hut = huts[raiders.size() % huts.size()]
		raiders.append(add_unit(kind, 0, Data.ENEMY, hut.pos + Vector2(rng.randf_range(-3, 1), rng.randf_range(2, 4))))
		if not met.has(kind) and wave > 1:
			news = kind  # the toughest is last
		met[kind] = true
	say("Raiders are coming! (wave %d)" % wave + (" The first %s is with them." % news if news != "" else ""))
	march(raiders, goal)


## Sends a group to attack, all at the speed of the slowest.
func march(group: Array, goal: Vector2) -> void:
	var pace: float = group.reduce(func(a, u): return a if u.swims else minf(a, u.stats.speed), INF)
	for u in group:
		u.pace = INF if u.swims else pace
	order_move(group, goal, true)


## Who joins a raid: a few of the toughest kinds that dare to come, then lesser ones to fill it, weakest first in the list.
func raid_party(number: int, scale: float = 1.0) -> Array:
	var left := Data.raid_strength(number) * scale
	var party: Array = []
	var kinds := Data.MONSTERS.keys().filter(func(k): return Data.MONSTERS[k].wave <= number)
	kinds.sort_custom(func(a, b): return Data.MONSTERS[a].cost > Data.MONSTERS[b].cost)
	for k in kinds:
		var m: Dictionary = Data.MONSTERS[k]
		var share: float = left if k == kinds[-1] else left * 0.4
		var n := mini(floori(share / m.cost), m.get("most", 12))
		# A kind that has just turned up is sure to be seen.
		if n == 0 and left >= m.cost and m.wave == number:
			n = 1
		for i in n:
			if party.size() < 45:
				party.append(k)
		left -= n * m.cost
	party.reverse()
	return party


# --- units ---------------------------------------------------------------

func _tick_unit(u, dt: float) -> void:
	if u.rocket:
		_fly(u, dt)
		return
	if u.turned > 0.0 and time >= u.turned:
		_turn(u, 0.0, u.loyal)
	if time >= u.expires:
		_kill(u, null)
		return
	if u.winged > 0.0 and time >= u.winged:
		_land(u)
	if u.burn_left > 0.0 and time >= u.burn_tick:
		u.burn_tick = time + 1.0
		var burn := ceili(u.burn_left * 0.4)
		u.burn_left = maxf(0.0, u.burn_left - burn)
		_hurt(u.burn_by, u, burn, 0.0, "fire", true)
		if not u.alive:
			return
	if not u.build.is_empty() and u.level > 0:
		_tick_perks(u, dt)
	if u.stunned > time or u.asleep > time:
		return
	if u.feared > 0.0:
		if time < u.feared:
			_walk(u, dt)
			return
		u.feared = 0.0
		if u.order in ["move", "amove"]:
			_set_path(u, u.dest)
	if u.stats.has("regrows") and u.hp < u.max_hp and time - u.burned > 4.0:
		u.regrown += u.stats.regrows * dt / Data.ROUND
		if u.regrown >= 1.0:
			u.hp += 1
			u.regrown -= 1.0
	u.cooldown -= dt * (1.0 + Data.FRENZY if u.frenzied > time else 1.0)
	u.second_wind -= dt
	u.repath -= dt
	u.think -= dt
	# Those who can defend themselves do so without putting the gold down.
	if u.stats.has("bolt") and u.cooldown <= 0.0:
		var near = _find_target(u, u.stats.bolt.range)
		if near != null and not near.is_building:
			u.cooldown = u.stats.bolt.every
			_strike(u, near, u.stats.bolt, "shot", 0, "death")
	if u.gathers() and u.order == "harvest":
		_tick_wagon(u, dt)
		return
	if u.target != null and (not u.target.alive or (u.target.team == u.team and u.order != "force") or (not u.target.is_building and u.target.inside != null)):
		u.target = null
		if u.order in ["attack", "force"]:
			u.order = "idle"
		elif u.order == "amove":
			_set_path(u, u.dest)
	# What flew off is out of reach for a sword.
	if u.target != null and not can_hit(u, u.target):
		u.target = null
		if u.order in ["attack", "force"]:
			u.order = "idle"
		elif u.order == "amove":
			_set_path(u, u.dest)
	# Nobody can follow someone into the dark. Buildings stay put, so those can still be walked up to.
	if u.target != null and u.target.hidden_from(u.team) and u.order != "force" and not u.target.is_building:
		var last_seen: Vector2 = u.target.pos
		u.target = null
		if u.order == "attack":
			order_move([u], last_seen, true)
		elif u.order == "amove":
			_set_path(u, u.dest)

	if (u.kind in ["paladin", "shaman"] or (u.kind == "cleric" and u.build.is_empty()) or u.perk("mend") > 0.0) and u.mend_ready <= time and (u.id + ticks) % 8 == 0:
		_mend(u)
	# Finish the swing or spell before stepping off, unless told to move.
	if u.order != "move" and u.order != "train" and time - u.struck < 0.45:
		_separate(u, dt)
		return

	if u.order == "train":
		var b = u.goal_building
		if b == null or not can_train(u, b):
			_clear_orders(u)
		elif b.distance_to(u.pos) < 1.0:
			if b.trainees.size() < Data.TRAIN_SLOTS:
				_enter(u, b)
				return
		elif u.path_i >= u.path.size() and u.repath <= 0.0:
			u.repath = 1.0
			_set_path(u, beside(b, u.pos))
	elif u.order != "move" and u.stats.attacks > 0:
		if u.think <= 0.0:
			u.think = 0.4
			if u.target == null or (u.order == "amove" and u.target.is_building and time >= u.siege):
				var found = _find_target(u, maxf(SIGHT, u.stats.range))
				if found != null:
					u.target = found
			elif not rockets.is_empty() and u.order in ["idle", "amove"] and (u.target.is_building or not u.target.rocket):
				var near = _intercept(u, u.stats.range)
				if near != null:
					u.target = near
			# Guards do not chase forever.
			if u.guard and u.order == "idle" and u.pos.distance_to(u.home) > 14.0:
				order_move([u], u.home)
		if u.target != null:
			_fight(u, dt)
			return
	if _walk(u, dt) and u.order in ["move", "amove"]:
		u.order = "idle"


func _tick_perks(u, dt: float) -> void:
	if u.perk("regen") > 0.0 and u.hp < u.max_hp:
		u.regrown += u.max_hp * u.perk("regen") * dt / Data.ROUND
		var whole := floori(u.regrown)
		u.hp = mini(u.max_hp, u.hp + whole)
		u.regrown -= whole
	if (u.id + ticks) % 15 != 0:
		return
	var ward: float = u.perk("ward")
	var might: float = u.perk("might")
	if ward > 0.0 or might > 0.0:
		# Two of a kind do not add up.
		for o in _allies(u, u.pos, 4.0) + [u]:
			if ward > 0.0:
				o.ward = ward
				o.warded = time + 0.8
			if might > 0.0:
				o.might = might
				o.mighty = time + 0.8


func _fight(u, dt: float) -> void:
	# Nobody runs after a rocket, and big guns cannot hit what is too close. Told to, they step back first.
	var close: bool = gap(u, u.target) < u.stats.get("near", 0.0) and (u.target.is_building or not u.target.rocket)
	if (not u.target.is_building and u.target.rocket and gap(u, u.target) > u.stats.range) or (close and not u.order in ["attack", "force"]):
		u.target = null
		u.think = 0.0
		if u.order == "amove":
			_set_path(u, u.dest)
		elif u.order == "attack":
			u.order = "idle"
		return
	if close:
		if u.repath <= 0.0 or u.path_i >= u.path.size():
			u.repath = 0.6
			var away: Vector2 = (u.pos - u.target.pos).normalized() if u.pos != u.target.pos else Vector2.RIGHT
			_set_path(u, (u.target.pos + away * (u.stats.near + 1.0 + (u.target.size if u.target.is_building else 0))).clamp(Vector2.ONE, Vector2.ONE * (SIZE - 1)))
		_walk(u, dt)
		return
	if gap(u, u.target) <= (minf(_reach(u), Sight.BLIND) if u.target.hidden_from(u.team) and u.order != "force" else _reach(u)):
		u.path = PackedVector2Array()
		u.path_i = 0
		u.facing = (u.target.pos - u.pos).normalized()
		if u.cooldown <= 0.0:
			u.cooldown = u.stats.get("every", Data.ROUND) * rng.randf_range(0.95, 1.05) / (1.0 + u.perk("quick"))
			if u.order == "force":
				_force(u)
			else:
				_attack(u)
		_separate(u, dt)
		return
	if u.build.get("blink", 0.0) > 0.0 and u.blink_ready <= time and u.rooted <= time and (not u.target.hidden_from(u.team) or u.order == "force") and gap(u, u.target) <= u.build.blink:
		_blink(u, u.target)
		return
	if u.repath <= 0.0:
		u.repath = 0.6
		_set_path(u, beside(u.target, u.pos) if u.target.is_building else u.target.pos)
		_breach(u)
	_walk(u, dt)


## When a wall keeps someone from their target, the wall becomes the target for a while.
func _breach(u) -> void:
	if u.flies() or (u.target.is_building and u.target.def.has("wall")):
		return
	var end: Vector2 = u.path[-1] if u.path.size() > 0 else u.pos
	if gap({"pos": end}, u.target) <= maxf(_reach(u), 1.6):
		return
	var best = null
	var best_d := 3.0
	for b in buildings:
		if b.team != u.team and b.def.has("wall") and b.distance_to(end) < best_d:
			best_d = b.distance_to(end)
			best = b
	if best != null:
		u.target = best
		u.siege = time + 5.0
		_set_path(u, beside(best, u.pos))


## A monster with a power ready starts from as far away as the power carries.
func _reach(u) -> float:
	if u.stats.has("powers") and u.spell_ready <= time:
		return maxf(u.stats.range, Skills.BEASTS[u.stats.powers[0]][6])
	if u.cooldown <= 0.0 and _technique_ready(u):
		return maxf(u.stats.range, u.stats.technique.range)
	return u.stats.range


func _technique_ready(u) -> bool:
	var s: Dictionary = u.stats.get("technique", {})
	return not s.is_empty() and u.tech_ready <= time and not (s.leap and u.rooted > time) and u.target.hp > 8


## One round of attacks. Each swing or beam may pick a new target.
## An attack on a friend or on a spot. Whoever stands on the spot is hit, no matter whose they are.
func _force(u) -> void:
	var aim = u.target
	if aim.team >= 0:
		_attack(u)
		u.target = aim
		return
	aim.pos = aim.home
	aim.hp = aim.max_hp
	aim.alive = true
	var near := 0.7
	for o in units:
		if o != u and o.alive and not o.rocket and o.inside == null and o.pos.distance_to(aim.pos) < near and can_hit(u, o):
			near = o.pos.distance_to(aim.pos)
			u.target = o
	if u.target == aim:
		for b in buildings:
			if b.alive and Rect2(Vector2(b.cell), Vector2.ONE * b.size).has_point(aim.pos):
				u.target = b
	var bare: bool = u.target == aim
	var before := effects.size()
	_attack(u)
	if bare:  # nobody is hurt by hitting the ground
		for i in range(effects.size() - 1, before - 1, -1):
			if effects[i].type == "number" and effects[i].to == aim.pos:
				effects.remove_at(i)
	u.target = aim
	aim.pos = aim.home
	aim.hp = aim.max_hp
	aim.alive = true


func _attack(u) -> void:
	u.struck = time
	if u.stats.has("dives") or maxf(u.stats.range, gap(u, u.target)) >= Data.LONG:
		u.exposed = time + Data.EXPOSED
	u.rounds += 1
	if u.stats.has("rockets"):
		_launch(u)
		return
	if u.perk("raise") > 0.0 and u.raise_ready <= time and _raise(u, 6.0, int(u.perk("raise"))):
		u.raise_ready = time + 8.0
	if u.kind == "barbarian" and u.second_ready <= time:
		u.raging = time + 20.0
		u.second_ready = time + 35.0
	if _cast(u):
		return
	if _technique_ready(u):
		u.tech_ready = time + u.stats.technique.every
		if u.stats.technique.leap and gap(u, u.target) > 1.3:
			_leap(u, u.target)
		_use(u, u.stats.technique)
		return
	if not u.stats.get("skill", {}).is_empty():
		_use(u, u.stats.skill)
		return
	var style: String = Data.CLASSES[u.kind].style if Data.CLASSES.has(u.kind) else u.stats.get("style", "melee")
	if not u.build.is_empty():
		style = u.build.throws if u.build.get("throws", "") != "" else "arrow" if u.stats.range > 2.0 else "melee"
	var t = u.target
	if u.stats.has("dives") and not t.is_building and t.swims:
		style = "torpedo"
	for i in u.stats.attacks:
		if t == null or not t.alive:
			t = _find_target(u, u.stats.range)
			if t == null:
				return
			u.target = t
		_strike(u, t, u.stats, style, i, u.stats.get("col", ""))


## Sends a rocket to where the target is now. Some have more than one ready.
func _launch(u) -> void:
	u.salvo += 1
	if u.salvo < u.stats.rockets:
		u.cooldown = Data.ROCKET.again
	else:
		u.salvo = 0
	var r := Unit.new()
	r.id = next_id
	next_id += 1
	r.team = u.team
	r.mark = u.mark
	r.setup("skylance", 0)
	r.max_hp = roundi(r.max_hp * (1.0 + Data.MARKS.hp * (u.mark - 1)))
	r.hp = r.max_hp
	r.by = u
	r.blind = u.order == "force"
	r.from = u.pos + u.facing * 0.5
	r.pos = r.from
	# Three in a row do not all land on the same stone.
	r.dest = u.target.pos + (Vector2.from_angle(rng.randf() * TAU) * 0.7 if u.stats.rockets > 1 else Vector2.ZERO)
	r.facing = (r.dest - r.pos).normalized()
	r.exposed = INF
	for side in sides:
		r.hide_from(side, false)
	units.append(r)
	effects.append({"type": "launch", "kind": u.kind, "look": u.look, "from": u.pos, "to": u.pos, "facing": u.facing, "t": 0.0, "dur": 1.1})


## A rocket on its way. It goes to its spot, whoever has left it since.
func _fly(r, dt: float) -> void:
	var step: float = r.stats.speed * dt * (0.55 + 0.9 * smoothstep(0.0, 0.35, r.flown()))
	if r.pos.distance_to(r.dest) > step:
		r.pos = r.pos.move_toward(r.dest, step)
		return
	r.pos = r.dest
	r.alive = false
	var wide: float = Data.ROCKET.r
	effects.append({"type": "impact", "from": r.pos, "to": r.pos, "facing": r.facing, "r": wide * 2.0, "start": r.from, "t": 0.0, "dur": 1.0})
	var struck: Array = units.filter(func(o): return o.alive and not o.rocket and o.inside == null and (not o.flies() or o.stats.has("boss")) and (o.team != r.team or r.blind) and o.pos.distance_to(r.pos) <= wide * 2.0 + o.radius())
	struck += buildings.filter(func(b): return b.alive and (b.team != r.team or r.blind) and b.distance_to(r.pos) <= wide * 1.5)
	for o in struck:
		var full: bool = (o.distance_to(r.pos) if o.is_building else o.pos.distance_to(r.pos) - o.radius()) <= wide
		_hurt(r.by, o, ceili(r.by.stats.mod * (1.0 if full else 0.6)), 0.0, "crush")


## The nearest rocket of a foe that this one can shoot down from where it stands. A few at a time are enough for each.
func _intercept(who, reach: float):
	var best = null
	for r in rockets:
		if r.team != who.team and r.alive and r.claimed < 4 and can_hit(who, r) and who.pos.distance_to(r.pos) <= reach:
			reach = who.pos.distance_to(r.pos)
			best = r
	if best != null:
		best.claimed += 1
	return best


## Gone, and at once beside the target, whatever lies between.
func _blink(u, t) -> void:
	var from: Vector2 = u.pos
	u.blink_ready = time + Data.BLINK
	_leap(u, t)
	u.facing = (t.pos - u.pos).normalized()
	u.repath = 0.0
	u.cooldown = minf(u.cooldown, 0.2)
	effects[-1] = {"type": "blink", "from": from, "to": u.pos, "t": 0.0, "dur": 0.5}


## Lands next to the target.
func _leap(u, t) -> void:
	var from: Vector2 = u.pos
	var away: Vector2 = (u.pos - t.pos).normalized()
	u.pos = beside(t, u.pos) if t.is_building else Vector2(nearest_free(Vector2i((t.pos + away * 0.9).floor()), u.pos)) + Vector2(0.5, 0.5)
	u.path = PackedVector2Array()
	u.path_i = 0
	effects.append({"type": "leap", "kind": u.kind, "look": u.look, "from": from, "to": u.pos, "t": 0.0, "dur": 0.35})


func _strike(attacker, t, weapon: Dictionary, style: String, index: int = 0, col: String = "") -> void:
	var type: String = weapon.get("type", col)
	var more := 1.0
	if not attacker.is_building:
		if attacker.mocked:
			more *= 0.5
			attacker.mocked = false
		if attacker.inspired:
			more *= 1.3
			attacker.inspired = false
	if not t.is_building and t.marked:
		more *= 1.3
		t.marked = false
	effects.append({"type": style, "col": col, "kind": attacker.kind, "look": attacker.look, "from": attacker.pos, "to": t.pos, "tower": attacker.is_building,
		"facing": Vector2.ZERO if attacker.is_building else attacker.facing,
		"t": -0.12 * index, "dur": 0.5 if style in ["bomb", "shell", "torpedo"] else 0.3})
	if not t.is_building and t.rocket:
		effects[-1]["aloft"] = t
	var amount: int = Skills.average(weapon.dice) + weapon.mod
	if not attacker.is_building:
		amount += _extra_damage(attacker, t)
	amount = _worth(attacker, t, roundi(amount * more), type)
	effects.append({"type": "number", "from": t.pos, "to": t.pos, "text": str(amount),
		"t": -0.12 * index, "dur": 0.8})
	damage(t, amount, attacker, type)
	if attacker.is_building and weapon.has("splash"):
		for o in _foes(attacker, t.pos, weapon.splash):
			if o != t:
				_hurt(attacker, o, ceili((Skills.average(weapon.dice) + weapon.mod) * 0.6), 0.1, type)
	if not attacker.is_building:
		if not t.is_building and t.perk("thorns") > 0.0 and gap(attacker, t) < 2.0:
			_hurt(t, attacker, ceili(amount * t.perk("thorns")), 0.2, "", true)
		_after(attacker, t, amount)


## Damage after what both sides' specialties, races, backgrounds and helpers make of it,
## and after resistance. Without a type nothing resists it.
func _worth(by, t, amount: int, type: String = "") -> int:
	if amount <= 0:
		return amount
	var more := 1.0 + (Data.CRAFTS.blades.each * crafted("blades", by.team) if by != null and not by.is_building else 0.0)
	var hone := 0.0
	if by != null and not by.is_building:
		more *= by.force()
		if by.mighty > time:
			more += by.might
		if not by.build.is_empty():
			hone = by.perk("hone")
			more += by.perk("power")
			if by.hp * 2 < by.max_hp:
				more += by.perk("rage")
			if not t.is_building:
				if t.hp * 2 < t.max_hp:
					more += by.perk("finish")
				if t.hp == t.max_hp:
					more += by.perk("opener")
				if t.max_hp >= Perks.BIG:
					more += by.perk("giants")
				if by.perk("pack") > 0.0 and not _allies(by, t.pos, 1.9 + t.radius()).is_empty():
					more += by.perk("pack")
		if by.hexed > time:
			more *= 0.75
	if t.is_building:
		if by != null and not by.is_building:
			more += by.perk("siege")
		more *= Data.WALLS.get(type, 1.0)
	else:
		if by != null and not by.is_building and t.flies():
			more *= 1.0 + by.perk("air")
		if by != null and not by.is_building and t.swims:
			more *= 1.0 + by.perk("sea")
		more *= 1.0 - t.resist(type, hone)
		more *= 1.0 - Data.CRAFTS.armor.each * crafted("armor", t.team)
		more *= 1.0 - (Data.RALLY if t.rallied > time else 0.0)
		more *= 1.0 - t.perk("tough") - (t.ward if t.warded > time else 0.0)
	return maxi(1, roundi(amount * more))


## What a unit's specialty does once it has hurt someone.
func _after(by, t, amount: int) -> void:
	if by == null or by.is_building or (by.build.is_empty() and not by.stats.has("perks")) or amount <= 0:
		return
	if by.perk("drain") > 0.0 and by.alive:
		by.hp = mini(by.max_hp, by.hp + ceili(amount * by.perk("drain")))
	if by.perk("splash") > 0.0 and by.splashed != by.struck:
		by.splashed = by.struck
		for o in _foes(by, t.pos, 1.6 + t.radius()):
			if o != t:
				_hurt(by, o, ceili(amount * by.perk("splash")), 0.1, "storm", true)
	if t.is_building or not t.alive:
		return
	if by.perk("burn") > 0.0:
		if t.burn_left <= 0.0:
			t.burn_tick = time + 1.0
		t.burn_left += amount * by.perk("burn")
		t.burn_by = by
	if by.perk("shove") > 0.0:
		_afflict(by, t, "push", by.perk("shove"))
	if by.perk("chill") > 0.0:
		_afflict(by, t, "slow", by.perk("chill"))
	if by.trick_ready <= time and by.perk("weaken") + by.perk("root") + by.perk("mock") > 0.0:
		by.trick_ready = time + Perks.TRICK
		if by.perk("weaken") > 0.0:
			_afflict(by, t, "weak", by.perk("weaken"))
		if by.perk("root") > 0.0:
			_afflict(by, t, "root", by.perk("root"))
		if by.perk("mock") > 0.0:
			t.mocked = true


## What a class adds to a hit: extra damage, and conditions on the target.
func _extra_damage(u, t) -> int:
	var extra := 0
	if not u.build.is_empty() and u.kind in ["ranger", "bard", "wizard"]:
		return 0  # their chosen attack takes the place of these spells
	match u.kind:
		"barbarian":
			if u.raging > time:
				extra = 2
		"ranger":
			if u.level >= 2:
				extra = Skills.average([1, 6])
		"rogue":
			# Once a round, against someone an ally is already fighting hand to hand.
			if time - u.sneaked > 1.0 and _allies(u, t.pos, 1.9 + t.radius()).any(func(o): return not o.gathers()):
				u.sneaked = time
				extra = Skills.average([ceili(u.level / 2.0), 6])
		"paladin":
			if u.level >= 2 and u.spell_ready <= time:
				u.spell_ready = time + 8.0
				extra = Skills.average([3 if u.level >= 5 else 2, 8])
				effects.append({"type": "smite", "kind": u.kind, "look": u.look, "from": t.pos, "to": t.pos, "t": 0.0, "dur": 0.5})
		"monk":
			if u.level >= 5 and u.spell_ready <= time and not t.is_building:
				u.spell_ready = time + 8.0
				_afflict(u, t, "stun", 2.0)
		"bard":
			if not t.is_building:
				t.mocked = true
		"wizard":
			_afflict(u, t, "slow", 2.5)
	return extra


## Carries out an attack chosen in the Character Creator. See skills.gd for what the shapes mean.
func _use(u, s: Dictionary) -> void:
	var t = u.target
	# Attacks that do no harm themselves are cast when ready, with a simple cantrip in between.
	# Buildings cannot be held, cursed or frightened, so they get the cantrip as well.
	if s.shape != "weapon" and s.damage == 0 and s.kill == 0 or (t.is_building and s.shape == "curse"):
		if t.is_building or u.spell_ready > time:
			_strike(u, t, {"dice": [Data.growth(u.level), 8], "mod": 0}, "shot", 0, s.col)
			return
		u.spell_ready = time + s.every
	# Techniques strike with the weapon in hand; everything else is magic.
	var type: String = s.col if not s.martial else ("crush" if s.look == "slam" else u.stats.type)
	match s.shape:
		"weapon":
			var style := "arrow" if u.stats.range > 2.0 else "melee"
			for i in u.stats.attacks * (2 if s.twice else 1) + s.blows:
				if not t.alive:
					t = _find_target(u, u.stats.range)
					if t == null:
						return
					u.target = t
				_strike(u, t, u.stats, style, i, s.col)
				if i == 0 or s.each:
					if s.kill > 0 and not t.is_building and t.alive and t.hp <= s.kill:
						_hurt(u, t, t.hp, 0.15, s.col, true)
						continue
					effects.append({"type": "flash", "col": s.col, "from": t.pos, "to": t.pos, "r": maxf(s.r, 0.6), "t": 0.0, "dur": 0.4})
					var extra: int = s.damage
					for o in _around(u, t.pos, s.r) if s.r > 0.0 else [t]:
						if extra > 0:
							_hurt(u, o, extra if o == t else ceili(extra / 2.0), 0.15, type)
						if i == 0 or not s.martial:
							_afflict(u, o, s.does, s.secs)
		"bolts":
			for i in s.count:
				if not t.alive:
					t = _find_target(u, u.stats.range)
					if t == null:
						return
					u.target = t
				var style := "melee" if s.range < 2.0 else "shot"
				var before: int = t.hp
				if s.sure:
					effects.append({"type": "shot", "col": s.col, "kind": u.kind, "look": u.look, "from": u.pos, "to": t.pos, "facing": u.facing, "t": -0.07 * i, "dur": 0.3})
					_hurt(u, t, s.damage, 0.07 * i, "")
				else:
					_strike(u, t, {"dice": [0, 0], "mod": s.damage}, style, i, s.col)
				_afflict(u, t, s.does, s.secs)
				if s.drain:
					u.hp = mini(u.max_hp, u.hp + ceili((before - maxi(t.hp, 0)) / 2.0))
		"curse":
			var picked: Array = [t]
			if s.damage == 0 or s.count > 1:
				# Prefer foes who are not already held, and spread out.
				picked = _foes(u, u.pos, u.stats.range + 0.5).filter(func(o): return not o.hidden_from(u.team) and not _afflicted(o, s.does))
				picked.sort_custom(func(a, b): return a.pos.distance_squared_to(t.pos) < b.pos.distance_squared_to(t.pos))
				picked = picked.slice(0, s.count)
			for o in picked:
				effects.append({"type": "beam", "col": s.col, "kind": u.kind, "look": u.look, "from": u.pos, "to": o.pos, "facing": u.facing, "t": 0.0, "dur": 0.4})
				_catch(u, o, s, type)
		"chain":
			var hit: Array = [t]
			while hit.size() < s.count:
				var near := _foes(u, hit[-1].pos, s.r).filter(func(o): return not o in hit)
				if near.is_empty():
					break
				hit.append(near[0])
			for i in hit.size():
				var from: Vector2 = u.pos if i == 0 else hit[i - 1].pos
				effects.append({"type": "beam", "col": s.col, "kind": u.kind if i == 0 else "", "from": from, "to": hit[i].pos, "facing": u.facing, "t": -0.06 * i, "dur": 0.4})
				_catch(u, hit[i], s, type)
		"zone", "spirit":
			zones.append({"by": u, "team": u.team, "pos": t.pos, "skill": s, "from": time, "until": time + s.lasts, "next": time, "facing": u.facing})
		_:
			var at: Vector2 = u.pos if s.shape in ["burst", "cone", "line"] else t.pos
			var long: float = (s.range if u.stats.has("powers") or s.martial else u.stats.range) + 0.6
			effects.append({"type": s.look if s.look != "" else s.shape, "falls": s.falls, "col": s.col, "kind": u.kind, "look": u.look, "from": u.pos, "to": at if s.shape in ["blast", "burst"] else u.pos + u.facing * long,
				"facing": u.facing, "r": s.r, "t": 0.0, "dur": 0.7})
			var struck: Array = []
			if s.shape in ["blast", "burst"]:
				struck = _around(u, at, s.r)
			else:
				for o in _around(u, u.pos, long + 0.4):
					var to: Vector2 = o.pos - u.pos
					var side: float = absf(to.cross(u.facing))
					if to.dot(u.facing) > 0.0 and side < (0.7 if s.shape == "line" else maxf(0.7, to.dot(u.facing) * 0.6)) + o.radius():
						struck.append(o)
			if not t in struck and t.alive:
				struck.append(t)
			for o in struck:
				_catch(u, o, s, type)


## Enemy units and buildings of u that a circle touches.
func _around(u, at: Vector2, r: float) -> Array:
	return _foes(u, at, r + 0.3) + buildings.filter(func(b): return b.team != u.team and b.alive and b.distance_to(at) <= r)


## One foe caught by a spell: its damage, then its condition.
func _catch(u, o, s: Dictionary, type: String) -> void:
	if s.kill > 0 and not o.is_building and o.hp <= s.kill:
		_hurt(u, o, o.hp, 0.2, "", true)
		return
	if s.damage > 0:
		_hurt(u, o, s.damage, 0.2, "" if s.sure else type)
	_afflict(u, o, s.does, s.secs, s.sure)


func _afflicted(o, what: String) -> bool:
	match what:
		"stun": return o.stunned > time + 0.5
		"sleep": return o.asleep > time + 0.5 or o.stunned > time + 0.5
		"root": return o.rooted > time
		"slow": return o.slowed > time
		"hex": return o.hexed > time
		"weak": return o.weak > time
		"fear": return o.feared > time
	return false


## Everything that holds, slows or weakens lands, but tenacity shortens it, and a hold that is repeated
## within a few seconds lasts half as long each time.
func _afflict(u, o, what: String, secs: float, sure: bool = false) -> void:
	if what == "" or o.is_building or not o.alive or o.rocket:
		return
	if not sure and what not in ["mark", "push"]:
		secs *= 1.0 - o.tenacity()
	if o.stats.has("boss"):
		# It cannot be won over or shoved, and is never held for long.
		if what in ["turn", "push"]:
			return
		if what in ["stun", "sleep", "root", "fear"]:
			secs = minf(secs, 1.5)
	if what in ["stun", "sleep", "fear", "turn"]:
		o.grip = o.grip * 0.5 if o.gripped > time else 1.0
		secs *= o.grip
		o.gripped = time + secs + 5.0
	match what:
		"stun", "sleep":
			if what == "stun":
				o.stunned = maxf(o.stunned, time + secs)
			else:
				o.asleep = maxf(o.asleep, time + secs)
			effects.append({"type": "stun", "unit": o, "sleep": what == "sleep", "from": o.pos, "to": o.pos, "t": 0.0, "dur": secs})
		"root": o.rooted = maxf(o.rooted, time + secs)
		"slow": o.slowed = maxf(o.slowed, time + secs)
		"hex": o.hexed = maxf(o.hexed, time + secs)
		"weak": o.weak = maxf(o.weak, time + secs)
		"mark": o.marked = true
		"push":
			for i in 4:
				_try_move(o, (o.pos - u.pos).normalized() * secs * 0.25)
		"fear":
			o.feared = time + secs
			o.target = null
			_set_path(o, (o.pos + (o.pos - u.pos).normalized() * 7.0).clamp(Vector2.ONE, Vector2.ONE * (SIZE - 2)))
		"turn":
			if o.turned <= time:
				o.loyal = o.team
				_turn(o, time + secs, u.team)


## Changes sides until the given time, or back again.
func _turn(o, until: float, side: int) -> void:
	o.turned = until
	o.team = side
	o.target = null
	o.think = 0.0
	effects.append({"type": "flash", "col": "mind", "from": o.pos, "to": o.pos, "r": 0.8, "t": 0.0, "dur": 0.5})


func _tick_zones() -> void:
	for z in zones:
		var s: Dictionary = z.skill
		if s.follow:
			if not z.by.alive or z.by.inside != null:
				z.until = 0.0
				continue
			z.pos = z.by.pos
		if time < z.next:
			continue
		z.next = time + Data.ROUND
		var caught := _foes_of(z.team, z.pos, s.r)
		if s.shape == "spirit":
			if caught.is_empty():
				continue
			var o = caught[0]
			for c in caught:
				if c.pos.distance_squared_to(z.pos) < o.pos.distance_squared_to(z.pos):
					o = c
			z.pos = o.pos
			caught = [o]
		for o in caught:
			_catch(z.by, o, s, s.col)
	zones = zones.filter(func(z): return z.until > time)


## As _around, for a spell whose caster may have fallen or changed sides since.
func _foes_of(side: int, at: Vector2, r: float) -> Array:
	return units.filter(func(o): return o.team != side and o.alive and not o.rocket and o.inside == null and o.pos.distance_to(at) <= r + 0.3) \
		+ buildings.filter(func(b): return b.team != side and b.alive and b.distance_to(at) <= r)


## Living friends of u around a point, not counting u.
func _allies(u, at: Vector2, reach: float) -> Array:
	return units.filter(func(o): return o != u and o.team == u.team and o.alive and not o.rocket and o.inside == null and o.pos.distance_to(at) <= reach)


func _foes(u, at: Vector2, reach: float) -> Array:
	return units.filter(func(o): return o.team != u.team and o.alive and not o.rocket and o.inside == null and o.pos.distance_to(at) <= reach)


## Classes cast by themselves when a spell is ready and worth it. True if it took the place of the attack.
func _cast(u) -> bool:
	var t = u.target
	if u.stats.has("powers"):
		return _use_power(u)
	if not u.build.is_empty() and u.kind != "bard":
		return false
	match u.kind:
		"wizard":
			if u.level >= 5 and u.spell_ready <= time and (t.hp > 25 or _foes(u, t.pos, 2.0).size() >= 2):
				u.spell_ready = time + 16.0
				_blast(u, t, "fireball", [8, 6], 2.0)
				return true
			if u.second_ready <= time:
				u.second_ready = time + 8.0
				for i in 5 if u.level >= 5 else 3:
					effects.append({"type": "shot", "kind": u.kind, "look": u.look, "from": u.pos, "to": t.pos, "facing": u.facing, "t": -0.09 * i, "dur": 0.3})
					_hurt(u, t, Skills.average([1, 4]) + 1, 0.09 * i, "force")
				return true
		"sorcerer":
			if u.level >= 3 and u.spell_ready <= time:
				u.spell_ready = time + 10.0
				for i in 4 if u.level >= 7 else 3:
					if not t.alive:
						t = _find_target(u, u.stats.range)
						if t == null:
							return true
						u.target = t
					_strike(u, t, {"type": "fire", "dice": [2, 6], "mod": 0}, "shot", i)
				return true
		"druid":
			if u.level >= 5 and u.spell_ready <= time:
				u.spell_ready = time + 12.0
				_blast(u, t, "lightning", [3, 10], 1.3)
				return true
			var near := _foes(u, t.pos, 2.0)
			if u.second_ready <= time and near.size() >= 2:
				u.second_ready = time + 14.0
				for o in near:
					_afflict(u, o, "root", 4.0)
				effects.append({"type": "roots", "kind": u.kind, "look": u.look, "from": t.pos, "to": t.pos, "r": 2.0, "t": 0.0, "dur": 4.0})
				return true
		"bard":
			if u.spell_ready <= time:
				u.spell_ready = time + 5.0
				var left := 2 + floori(u.level / 3.0)
				for o in _allies(u, u.pos, 6.0):
					if left > 0 and o.target != null and not o.inspired:
						left -= 1
						o.inspired = true
						effects.append({"type": "inspire", "kind": u.kind, "look": u.look, "from": o.pos, "to": o.pos, "t": 0.0, "dur": 0.8})
	return false


## The first of a monster's powers that is ready and reaches. True if it used one.
func _use_power(u) -> bool:
	for i in u.stats.powers.size():
		var s := Skills.beast(u.stats.powers[i])
		if (u.second_ready if i == 1 else u.spell_ready) > time or gap(u, u.target) > s.range + 0.3:
			continue
		if s.shape == "raise":
			if not _raise(u, s.range):
				continue
		else:
			_use(u, s)
		if i == 1:
			u.second_ready = time + s.every
		else:
			u.spell_ready = time + s.every
		return true
	return false


## Some of those who fell nearby get up again as skeletons. The ones a saved unit calls do not last.
func _raise(u, reach: float, most: int = 4) -> bool:
	var near := fallen.filter(func(f): return f.pos.distance_to(u.pos) <= reach)
	if near.is_empty() or units.size() > 220:
		return false
	for f in near.slice(-most):
		fallen.erase(f)
		var o = add_unit("skeleton", 0, u.team, f.pos)
		o.stats.xp = 0
		if not u.build.is_empty():
			o.expires = time + 40.0
		o.guard = u.guard
		o.home = u.home
		if u.order == "amove":
			order_move([o], u.dest, true)
		effects.append({"type": "flash", "col": "death", "from": o.pos, "to": o.pos, "r": 0.8, "t": 0.0, "dur": 0.6})
	return true


## Hits everyone around a point.
func _blast(u, t, type: String, dice: Array, r: float) -> void:
	effects.append({"type": type, "kind": u.kind, "look": u.look, "from": u.pos, "to": t.pos, "facing": u.facing, "r": r, "t": 0.0, "dur": 0.7})
	var amount := Skills.average(dice)
	var struck: Array = _foes(u, t.pos, r)
	if t.is_building:
		struck.append(t)
	for o in struck:
		_hurt(u, o, amount, 0.2, "fire" if type == "fireball" else "storm")


## type: what the damage counts as. plain: the amount is final and sets off nothing else.
func _hurt(u, t, amount: int, delay: float, type: String = "", plain: bool = false) -> void:
	if t.alive:
		if not plain:
			amount = _worth(u, t, amount, type)
		effects.append({"type": "number", "from": t.pos, "to": t.pos, "text": str(amount), "t": -delay, "dur": 0.8})
		damage(t, amount, u, type)
		if not plain:
			_after(u, t, amount)


## Clerics keep healing whoever is worst hurt. Paladins save someone close to death now and then.
func _mend(u) -> void:
	var holy: bool = u.kind == "paladin"
	var worst = null
	var least := 0.5 if holy else 0.8
	for o in _allies(u, u.pos, 2.5 if holy else 6.5) + [u]:
		var f: float = float(o.hp) / o.max_hp
		if f < least:
			least = f
			worst = o
	if worst == null:
		return
	u.mend_ready = time + (40.0 if holy else 4.0)
	var amount: int = 5 * u.level if holy else Skills.average([2 if u.level >= 5 or u.level == 0 else 1, 8]) + Data.ability(u.level)
	if u.perk("mend") > 0.0:
		amount = maxi(amount if u.kind in ["cleric", "paladin"] else 0, 6 + u.level)
		if holy:
			u.mend_ready = time + 4.0
	if worst.stats.has("marks"):
		amount = roundi(amount * (1.0 + u.build.get("fixes", 0.0)))
	amount = mini(amount, worst.max_hp - worst.hp)
	worst.hp += amount
	effects.append({"type": "heal", "kind": u.kind, "look": u.look, "from": u.pos, "to": worst.pos, "text": "+%d" % amount, "t": 0.0, "dur": 0.9})
	if u.path_i >= u.path.size():
		u.struck = time


func damage(t, amount: int, attacker, type: String = "") -> void:
	if not t.alive:
		return
	if not t.is_building:
		t.asleep = 0.0
		if type in ["fire", "acid"]:
			t.burned = time
		if t.raging > time:
			amount = ceili(amount / 2.0)
	if attacker != null and not attacker.is_building and attacker.weak > time:
		amount = ceili(amount / 2.0)
	if attacker != null and not attacker.is_building and attacker.stats.has("marks") and attacker.team != t.team and t.team >= 0:
		_learn(attacker, float(mini(amount, t.hp)) / t.max_hp * (t.def.get("cost", 2000) * Data.MARKS.building if t.is_building else t.stats.xp))
	t.hp -= amount
	if not t.is_building and t.saved > time:
		t.hp = maxi(1, t.hp)
	if t.hp <= 0 and not t.is_building and t.perk("undying") > 0.0 and t.undying_ready <= time:
		t.undying_ready = time + 60.0
		t.hp = ceili(t.max_hp * t.perk("undying"))
		effects.append({"type": "heal", "kind": t.kind, "look": t.look, "from": t.pos, "to": t.pos, "text": "Stands!", "t": 0.0, "dur": 0.9})
		return
	if t.hp <= 0:
		_kill(t, attacker)
		return
	if t.is_building:
		return
	if t.kind == "fighter" and t.second_wind <= 0.0 and t.hp * 2 < t.max_hp:
		t.second_wind = 60.0
		t.hp = mini(t.max_hp, t.hp + Skills.average([1, 10]) + t.level)
	if t.target == null and t.order == "idle" and attacker != null and attacker.alive and attacker.team != t.team and t.team >= 0 and t.stats.attacks > 0:
		if attacker.hidden_from(t.team) and not attacker.is_building:
			order_move([t], attacker.pos, true)  # go and see who is there
		elif can_hit(t, attacker):
			t.target = attacker


func _kill(t, attacker) -> void:
	t.alive = false
	t.hp = 0
	if not t.is_building and t.rocket:
		effects.append({"type": "airburst", "from": t.pos, "to": t.pos, "up": t.flown(), "far": t.from.distance_to(t.dest), "start": t.from, "dest": t.dest, "t": 0.0, "dur": 0.8})
		return
	effects.append({"type": "boom" if t.is_building else "death", "from": t.pos, "to": t.pos, "t": 0.0, "dur": 0.7})
	if not t.is_building and t.build.get("fury", false) and time < t.expires:  # going home is not dying
		for u in units:
			if u != t and u.alive and u.team == t.team and u.build.get("fury", false) and u.inside == null and u.pos.distance_to(t.pos) <= Data.FURY.r:
				u.fury = mini(Data.FURY.most, (u.fury if u.furious > time else 0) + 1)
				u.furious = time + Data.FURY.lasts
	if t.is_building:
		for y in t.size:
			for x in t.size:
				_solid(t.cell + Vector2i(x, y), false)
		for u in t.trainees.duplicate():
			_leave(u, t)
			u.hp = maxi(1, floori(u.hp / 2.0))
		if t.team == Data.PLAYER:
			say("%s lost" % t.def.name)
		elif t.kind == "stronghold" and attacker != null and attacker.team != Data.ENEMY:
			var hoard: int = Data.HOARD + purse[Data.ENEMY]
			purse[Data.ENEMY] = 0
			purse[attacker.team] += hoard
			say("You take the warchief's hoard: %d gold!" % hoard if attacker.team == Data.PLAYER else "The warchief's hoard goes to %s" % title(attacker.team))
		return
	if t.stats.has("bursts"):
		effects.append({"type": "fireball", "kind": t.kind, "look": t.look, "from": t.pos, "to": t.pos, "facing": t.facing, "r": 1.8, "t": 0.0, "dur": 0.7})
		for o in _foes(t, t.pos, 1.8):
			_hurt(t, o, t.stats.bursts, 0.1, "fire")
	if not t.stats.has("boss") and not t.gathers() and t.kind != "skeleton":
		fallen = fallen.filter(func(f): return time - f.time < 20.0)
		fallen.append({"pos": t.pos, "time": time})
	if attacker != null and not attacker.is_building and attacker.team != t.team:  # nothing to be learned from killing friends
		if attacker.team == Data.PLAYER and attacker.turned <= 0.0:
			gold += roundi(attacker.perk("gold"))
		_gain_xp(attacker, t.stats.xp)


## A machine gets better with what it goes through.
func _learn(u, amount: float) -> void:
	if u.next_mark() <= 0.0:
		return
	u.earned += amount
	while u.next_mark() > 0.0 and u.earned >= u.next_mark():
		u.earned -= u.next_mark()
		_promote(u, u.mark + 1)
		if u.team == Data.PLAYER:
			say("%s: now %s" % [u.stats.get("one", u.stats.name), Data.MARKS.names[u.mark - 1]])


func _promote(u, to: int) -> void:
	u.mark = to
	u.refresh(false)
	effects.append({"type": "levelup", "text": Data.MARKS.names[to - 1].to_upper(), "from": u.pos, "to": u.pos, "t": 0.0, "dur": 1.6})


func _gain_xp(u, amount: int) -> void:
	if not Data.CLASSES.has(u.kind):
		return
	u.xp += amount
	while u.level < u.cap() and u.xp >= Data.xp_needed(u.level):
		u.xp -= Data.xp_needed(u.level)
		u.level += 1
		u.refresh(false)
		effects.append({"type": "levelup", "from": u.pos, "to": u.pos, "t": 0.0, "dur": 1.2})


## Whatever flies is out of reach for those who fight hand to hand, except while it swoops down to do the same.
## Dragons and the like fight on the ground.
func can_hit(who, t) -> bool:
	if not who.is_building and who.stats.has("no_air") and not t.is_building and t.flies() and not t.stats.has("boss"):
		return false
	# Nobody wades out to what swims.
	if not t.is_building and t.swims and not who.is_building and not who.swims and not who.flies() and who.stats.range <= 2.0 and who.pos.distance_to(t.pos) > 2.2:
		return false
	if t.is_building or not t.flies() or t.stats.has("boss") or who.is_building or who.flies() or who.stats.range > 2.0:
		return true
	return t.stats.range <= 2.0 and time - t.struck < 3.0


# --- abilities and superpowers ---------------------------------------------

func _tick_powers(dt: float, rates: Array) -> void:
	for team in sides:
		if team in gone:
			continue
		for id in realms[team].get("powers", []):
			var p: Dictionary = Data.POWERS[id]
			if not missing(id, team).is_empty():
				if p.has("super"):
					charge[team].erase(id)
				continue
			if not charge[team].has(id):
				charge[team][id] = 0.0 if p.has("super") else 1.0
				if p.has("super"):
					say("%s: %s in %d minutes" % ["Your " + Data.BUILDINGS[p.needs[0]].name if team == Data.PLAYER else "%s, new: %s" % [title(team), Data.BUILDINGS[p.needs[0]].name], p.name, roundi(p.every / 60.0)])
				elif team == Data.PLAYER:
					say("%s is ready to use" % p.name)
			var before: float = charge[team][id]
			charge[team][id] = minf(1.0, before + dt * rates[team] / p.every)
			var soon: float = 1.0 - 30.0 / p.every
			if before < 1.0 and charge[team][id] >= 1.0 and team == Data.PLAYER:
				say("%s is ready" % p.name)
			elif p.has("super") and team != Data.PLAYER and before < soon and charge[team][id] >= soon:
				say("%s, in 30 seconds: %s!" % [title(team), p.name])


func power_ready(id: String, team: int = Data.PLAYER) -> bool:
	return charge[team].get(id, 0.0) >= 1.0 and missing(id, team).is_empty()


## Whom an ability would help around this spot.
func power_catch(id: String, at: Vector2, team: int = Data.PLAYER) -> Array:
	return units.filter(func(u): return u.team == team and u.alive and not u.rocket and u.inside == null and not u.gathers() and u.pos.distance_to(at) <= Data.POWERS[id].r + 0.3 \
		and (id != "wings" or (u.level > 0 and not u.flies() and not u.swims)))


## Uses an ability or superpower on a spot. Returns why it cannot, or nothing.
func use_power(id: String, at: Vector2, team: int = Data.PLAYER) -> String:
	var p: Dictionary = Data.POWERS[id]
	if not power_ready(id, team):
		return "%s is not ready" % p.name
	if not Rect2(1, 1, SIZE - 2, SIZE - 2).has_point(at):
		return "That is outside the map"
	if id == "avatar":
		if not sights[team].lit(Vector2i(at.floor())):
			return "You can only call it to where you can see"
		at = Vector2(nearest_free(Vector2i(at.floor()))) + Vector2(0.5, 0.5)
		var god = add_unit("avatar", 0, team, at)
		god.expires = time + p.lasts
		effects.append({"type": "blast", "falls": "meteors", "col": "fire", "kind": "", "from": at, "to": at, "facing": Vector2.RIGHT, "r": p.r, "t": 0.0, "dur": 1.0})
		for o in _around(god, at, p.r):
			_hurt(god, o, 40, 0.3, "fire")
	elif id == "swarm":
		if not sights[team].lit(Vector2i(at.floor())):
			return "The tunnels can only open where you can see"
		at = Vector2(nearest_free(Vector2i(at.floor()))) + Vector2(0.5, 0.5)
		for i in Data.SWARM[0]:
			var spot: Vector2 = at + Vector2.from_angle(i * 2.4) * p.r * sqrt((i + 0.5) / Data.SWARM[0])
			var u = add_unit("commoner", 0, team, Vector2(nearest_free(Vector2i(spot.floor()), spot)) + Vector2(0.5, 0.5))
			_enlist(u, peoples[team].skirmisher, Data.SWARM[1])
			u.stats.xp = 0
			u.expires = time + p.lasts + rng.randf()
			u.home = u.pos
		effects.append({"type": "tunnels", "from": at, "to": at, "facing": Vector2.RIGHT, "r": p.r, "t": 0.0, "dur": 3.0})
	elif id == "repulse":
		if not sights[team].lit(Vector2i(at.floor())):
			return "You can only use it where you can see"
		var thrown := units.filter(func(u): return u.team != team and u.alive and not u.rocket and u.inside == null and not u.hidden_from(team) and u.pos.distance_to(at) <= p.r + 0.3)
		if thrown.is_empty():
			return "None of your foes are there"
		for u in thrown:
			var away: Vector2 = (u.pos - at).normalized() if u.pos != at else Vector2.from_angle(u.id)
			for i in 24 if not u.stats.has("boss") else 0:
				_try_move(u, away * 0.25 * (1.0 - u.pos.distance_to(at) / (p.r * 3.0)))
			_afflict({"pos": at, "team": team}, u, "slow", p.lasts, true)
			u.path = PackedVector2Array()
			u.path_i = 0
			u.repath = 0.0
			if u.order in ["move", "amove"]:
				_set_path(u, u.dest)
		effects.append({"type": "repulse", "from": at, "to": at, "facing": Vector2.RIGHT, "r": p.r, "t": 0.0, "dur": 0.9})
	elif id == "armada":
		if not sights[team].lit(Vector2i(at.floor())):
			return "They can only come to where you can see"
		var n := 0
		for kind in Data.ARMADA:
			for i in Data.ARMADA[kind]:
				var u = add_unit(kind, 0, team, at)
				u.pos = (at + Vector2.from_angle(n * TAU / 6.0) * p.r * 0.8).clamp(Vector2.ONE, Vector2.ONE * (SIZE - 1))
				u.home = u.pos
				_promote(u, 2)
				u.expires = time + p.lasts + rng.randf()
				u.wings_from = time   # they come down out of the clouds
				effects.append({"type": "arrival", "from": u.pos, "to": u.pos, "t": 0.0, "dur": 0.9})
				n += 1
	else:
		var group := power_catch(id, at, team)
		if group.is_empty():
			return "None of your %s are there" % ("people on foot" if id == "wings" else "troops")
		for u in group:
			match id:
				"rally": u.rallied = time + p.lasts
				"frenzy": u.frenzied = time + p.lasts
				"mercy":
					u.saved = time + p.lasts
					u.burn_left = 0.0
					if u.hp < u.max_hp:
						effects.append({"type": "heal", "kind": u.kind, "look": u.look, "from": u.pos, "to": u.pos, "text": "+%d" % (u.max_hp - u.hp), "t": 0.0, "dur": 0.9})
					u.hp = u.max_hp
				"wings":
					u.winged = time + p.lasts
					u.wings_from = time
					u.flying = true
					if u.path.size() > 0:
						_set_path(u, u.dest if u.order in ["move", "amove"] else u.path[-1])
		effects.append({"type": "dawn" if id == "mercy" else "burst", "col": "fire" if id in ["wings", "frenzy"] else "holy", "kind": "", "from": at, "to": at, "facing": Vector2.RIGHT, "r": p.r, "t": 0.0, "dur": 1.6 if id == "mercy" else 0.9})
	charge[team][id] = 0.0
	if team != Data.PLAYER and (p.has("super") or sights[Data.PLAYER].lit(Vector2i(at.floor()))):
		say("%s: %s!" % [title(team), p.name])
	return ""


## Borrowed wings burn up: back to the ground, on the nearest spot where one can stand.
func _land(u) -> void:
	u.winged = 0.0
	u.flying = u.stats.has("flies")
	if not is_free(Vector2i(u.pos.floor())):
		u.pos = Vector2(nearest_free(Vector2i(u.pos.floor()), u.pos)) + Vector2(0.5, 0.5)
	if u.order in ["move", "amove"] and u.path_i < u.path.size():
		_set_path(u, u.dest)
	u.repath = 0.0


## Nearest enemy, preferring units over buildings.
func _find_target(who, reach: float):
	var gun: Dictionary = who.def.weapon if who.is_building else who.stats
	if not rockets.is_empty():
		var near = _intercept(who, minf(reach, gun.range) if gun.range > 0.0 else reach)
		if near != null:
			return near
	var blunt: float = gun.get("near", 0.0)
	var best = null
	var best_d := reach
	for o in units:
		if o.team != who.team and o.alive and not o.rocket and o.inside == null and not o.hidden_from(who.team) and can_hit(who, o):
			var d: float = who.pos.distance_to(o.pos)
			if d <= best_d and d >= blunt:
				best_d = d
				best = o
	if best != null:
		return best
	var wall = null
	var wall_d := reach
	for b in buildings:
		if b.team != who.team and b.alive and not b.hidden_from(who.team):
			var d: float = b.distance_to(who.pos)
			if d < blunt:
				continue
			if b.def.has("wall"):
				if d <= wall_d:
					wall_d = d
					wall = b
			elif d <= best_d:
				best_d = d
				best = b
	return best if best != null else wall


func _tick_wagon(u, dt: float) -> void:
	if u.cargo > 0 and u.ore_cell.x < 0:
		var home = null
		var best := INF
		for b in buildings:
			if b.team == u.team and (b.def.get("gathers") == u.kind or b.kind in u.stats.get("home", [])) and b.distance_to(u.pos) < best:
				best = b.distance_to(u.pos)
				home = b
		if home == null:
			return
		if best < 1.1:
			purse[u.team] += u.cargo
			effects.append({"type": "gold", "from": home.pos, "to": home.pos, "text": "+%d" % u.cargo, "t": 0.0, "dur": 1.2})
			u.cargo = 0
			u.path = PackedVector2Array()
			u.path_i = 0
		elif _walk(u, dt) and u.repath <= 0.0:
			u.repath = 1.0
			_set_path(u, beside(home, u.pos))
		return
	if u.ore_cell.x < 0 or not ore.has(u.ore_cell):
		u.ore_cell = _pick_ore(u)
		u.gather = 0.0
		if u.ore_cell.x < 0:
			return
		_set_path(u, Vector2(u.ore_cell) + Vector2(0.5, 0.5))
	if u.pos.distance_to(Vector2(u.ore_cell) + Vector2(0.5, 0.5)) < 0.8:
		u.gather += dt
		if u.gather >= u.stats.get("digs", 4.0):
			var take := mini(u.stats.load, ore[u.ore_cell])
			ore[u.ore_cell] -= take
			if ore[u.ore_cell] <= 0:
				ore.erase(u.ore_cell)
			u.cargo = take
			u.ore_cell = Vector2i(-1, -1)
			u.path = PackedVector2Array()
			u.path_i = 0
	elif _walk(u, dt) and u.repath <= 0.0:
		u.repath = 1.0
		_set_path(u, Vector2(u.ore_cell) + Vector2(0.5, 0.5))


func _pick_ore(u) -> Vector2i:
	var claimed := {}
	for o in units:
		if o != u and o.gathers():
			claimed[o.ore_cell] = true
	var best := Vector2i(-1, -1)
	var best_d := INF
	for c in ore:
		if claimed.has(c) or not is_free(c):
			continue
		var d: float = u.pos.distance_squared_to(Vector2(c))
		if not sights[u.team].knows(c):
			d += 1000000.0  # only once all the gold they have found is gone
		if d < best_d:
			best_d = d
			best = c
	return best


func _set_path(u, to: Vector2) -> void:
	if u.flies():
		u.path = PackedVector2Array([to.clamp(Vector2.ONE, Vector2.ONE * (SIZE - 1))])
		u.path_i = 0
		u.stuck = 0.0
		return
	var from := Vector2i(u.pos.floor())
	if not _fits(u, from):
		from = nearest_fit(u, from, u.pos)
	var goal := Vector2i(to.floor()).clamp(Vector2i.ZERO, Vector2i.ONE * (SIZE - 1))
	if not _fits(u, goal):
		goal = nearest_fit(u, goal, u.pos)
	var cells := (swim if u.swims else climb if u.climbs else astar).get_id_path(from, goal, true)
	var points := PackedVector2Array()
	for i in range(1, cells.size()):
		points.append(Vector2(cells[i]) + Vector2(0.5, 0.5))
	if points.is_empty() and _fits(u, goal) and from == goal:
		points.append(Vector2(goal) + Vector2(0.5, 0.5))
	u.path = points
	u.path_i = 0
	u.stuck = 0.0


## Follow the path. Returns true once there is nowhere left to go.
func _walk(u, dt: float) -> bool:
	if u.path_i >= u.path.size():
		_separate(u, dt)
		return true
	if u.rooted > time:
		return false
	var before: Vector2 = u.pos
	var goal: Vector2 = u.path[u.path_i]
	var to: Vector2 = goal - u.pos
	var step: float = (minf(u.stats.speed, u.pace) if u.target == null and u.order == "amove" else u.stats.speed) * dt * (0.5 if u.slowed > time else 1.0) * (1.0 + Data.FRENZY if u.frenzied > time else 1.0) \
		* (1.0 + Data.FURY.each * u.fury if u.furious > time else 1.0)
	u.facing = to.normalized() if to.length() > 0.01 else u.facing
	_try_move(u, to.limit_length(step))
	_separate(u, dt)
	var last: bool = u.path_i == u.path.size() - 1
	if u.pos.distance_to(goal) < (0.12 if last else 0.4):
		u.path_i += 1
		u.stuck = 0.0
	elif u.pos.distance_to(before) < step * 0.3:
		u.stuck += dt
		if u.stuck > 0.8:
			if last or u.pos.distance_to(u.path[-1]) < 1.6:
				u.path_i = u.path.size()  # close enough: someone is standing there
			else:
				_set_path(u, u.path[-1])
	return u.path_i >= u.path.size()


## Runs every third tick per unit (staggered) to stay cheap on phones.
func _separate(u, dt: float) -> void:
	if (u.id + ticks) % 3 != 0:
		return
	dt *= 3.0
	var push := Vector2.ZERO
	var c := Vector2i(u.pos.floor())
	for y in range(-1, 2):
		for x in range(-1, 2):
			for o in buckets.get(c + Vector2i(x, y), []):
				if o == u or not o.alive or o.inside != null or o.flying != u.flying or o.swims != u.swims:
					continue
				var away: Vector2 = u.pos - o.pos
				var room: float = u.size + o.size
				var d := away.length()
				if d < room:
					if d < 0.01:
						away = Vector2.from_angle(u.id * 2.4)
						d = 1.0
					push += away / d * (room - minf(d, room) + 0.05)
	if push != Vector2.ZERO:
		_try_move(u, (push * 5.0).limit_length(1.6) * dt)


func _try_move(u, delta: Vector2) -> void:
	var here := Vector2i(u.pos.floor())
	for d in [delta, Vector2(delta.x, 0), Vector2(0, delta.y)]:
		var c := Vector2i((u.pos + d).floor())
		if u.flying or c == here or _fits(u, c):
			u.pos += d
			return
