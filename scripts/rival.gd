extends RefCounted
## How the warchief plays. He has a realm like you, with the same tree and the same prices, and pays with gold his own
## gatherers bring. He keeps to himself: he builds, his army grows for as long as the match lasts, and it fights whoever
## comes near his base. He knows only what his side has seen.
## Left alone for too long he becomes a danger to everyone: once his army is overwhelming he looks for bases and marches
## on the nearest with nearly all of it. Any side but his own will do.
## With hostile set he also scouts, hunts and attacks from early on. That is how the rival players play, who have the
## same rules, a hall like yours and their own idea of whom to go for: you, each other, or the warchief and his hoard.

const Data = preload("res://scripts/data.gd")
const Realms = preload("res://scripts/realms.gd")
# How well he plays. Nobody gets gold, sight or prices that you do not have; he only makes more or less of them.
# people, beasts: how many at most, a few at first and one more every so many seconds.
# fetchers: how many gather gold for each of his mines, and from when on. sooner: how early he improves his schools.
# first: fighters he wants before he spends a lot on one building. picks: how much he goes by what he has seen of your army when he trains, 0 to 1.
# Only for the rivals, or a hostile warchief:
# waits: when he attacks at the earliest, how long he rests after an attack, and how long he then holds back from an army that looks stronger.
# least: how many fighters he wants at home before he attacks. sends: the share of them that marches.
# saves: attackers with less of their health than this turn back. yields: an attack turns back when what it meets is this many times as strong, 0 for never.
# hunts: seconds between hunts for your gatherers, 0 for none.
const LEVELS := {
	"easy": {"name": "Easy", "about": "Armies grow slowly and train at random.",
		"fleet": 2, "people": [40, 80.0], "beasts": [15, 170.0], "fetchers": [1, INF], "sooner": 1.0, "first": 0, "picks": 0.0,
		"waits": [330.0, 180.0, 240.0], "least": 4, "sends": 0.4, "saves": 0.0, "yields": 0.0, "hunts": 0.0},
	"normal": {"name": "Normal", "about": "Armies grow steadily and learn a little from yours.",
		"fleet": 4, "people": [60, 45.0], "beasts": [25, 100.0], "fetchers": [2, 240.0], "sooner": 0.85, "first": 6, "picks": 0.5,
		"waits": [240.0, 110.0, 200.0], "least": 6, "sends": 0.5, "saves": 0.25, "yields": 0.0, "hunts": 0.0},
	"hard": {"name": "Hard", "about": "Armies grow fast and train what beats yours.",
		"fleet": 6, "people": [80, 25.0], "beasts": [35, 55.0], "fetchers": [2, 100.0], "sooner": 0.7, "first": 9, "picks": 1.0,
		"waits": [180.0, 60.0, 150.0], "least": 9, "sends": 0.9, "saves": 0.35, "yields": 1.8, "hunts": 110.0},
}
const OVERWHELMING := 500.0   # how strong the army at his base must be before he goes to war: about fifty people and twenty beasts
const STIRS := 0.7            # at this share of it he sends scouts to find bases
const LARGER := 1.3           # after a war he lost he wants this many times as much
const OUTNUMBERS := 1.5       # and always this many times what he has seen of the others lately
const MARCHES := 0.9          # the share that goes; the rest guards his base
const MOST := 90          # people at the same time, whatever the realm, so that a phone keeps up
const COSTLY := 2400      # what counts as a lot for one building
const FAST := 3.2         # how quick a beast has to be to hunt gatherers
const REMEMBERS := 300.0  # seconds for which he goes by an army he has seen
const TIER_FROM := [0, 0, 330, 660, 1050, 1500]   # the game time from which he improves a school to each tier
const LEVEL_WORTH := 1.6  # what a level counts for in an army, on the scale of the monsters
const BEAST_WORTH := 75.0 # and how much gold of beast counts as one point
const TOWER_WORTH := 10.0 # and what one of your towers counts for
const FIRST_SCOUT := 25.0
const DREADED := [40.0, 0.15]  # what a rival takes the warchief for at least, whatever he has seen: at the start, and more each second
const BOLD := 1.1         # he goes for him only when he is this many times as strong
const PRIZE := 150.0      # how much weaker another side has to be to look better than the hoard
const WHIM := 60.0        # chance plays a part in whom he picks, too
const FAR := 0.5          # and what each cell of the way counts for
const SCOUT_PAUSE := 30.0

var me := Data.ENEMY      # the side he plays: the warchief's, a rival's, or yours in tests
var aim := -1             # the side his attack is after, -1 for whoever is nearest
var told := false         # you know that he has found you
var level: Dictionary = LEVELS.normal
var hostile := false      # whether he comes for you from early on, see above
var needs := OVERWHELMING # how strong he wants to be before he goes to war
var stirred := false      # his scouts are out for it
var war: Array = []       # everyone he sent, while it lasts
var war_strength := 0.0   # and what they were worth
var realm := {}
var mine := ""            # his building for gold, and who fetches it
var schools: Array = []   # the kinds of buildings his people learn in
var build := {}           # {kind, progress, spent}
var orders := [{}, {}]    # people and beasts: {kind, progress, spent}
var known := {}           # buildings of any other side that his has seen: id -> building
var scouts: Array = []
var next_scout := FIRST_SCOUT
var found_at := -1.0      # when he first saw your base
var met := {}             # your fighters his side has seen lately: id -> {time, flies, shoots, worth}
var prey := {}            # your gatherers: id -> where and when he last saw them
var next_attack := 0.0    # when he may attack again; INF for never
var attacks := 0
var hunters: Array = []
var next_hunt := 240.0


func _init(side: int = Data.ENEMY) -> void:
	me = side
	hostile = side != Data.ENEMY


## Takes up a realm, before the match begins.
func play(sim, id: String, how: String = "normal") -> void:
	level = LEVELS[how]
	next_attack = level.waits[0]
	realm = Realms.ALL[id]
	sim.join(realm, Realms.people(realm), me)
	schools = []
	for who in realm.people.values():
		if not who.needs[0] in schools:
			schools.append(who.needs[0])
	for kind in realm.menu.operational:
		if Data.BUILDINGS[kind].has("gathers"):
			mine = kind


## Once a second.
func tick(sim) -> void:
	if realm.is_empty():
		return
	for id in known.keys():
		if not known[id].alive:
			known.erase(id)
	for b in sim.buildings:
		if b.team != me and b.alive and not b.hidden_from(me) and not b.def.has("wall") and not b.def.has("roams"):
			if known.is_empty() and found_at < 0.0:
				found_at = sim.time
			if b.team == Data.PLAYER and not told:
				told = true
				if me == Data.ENEMY and (hostile or stirred):
					sim.say("The warchief's scouts have found you!")
			known[b.id] = b
	_watch(sim)
	if hostile:
		_scout(sim)
		_withdraw(sim)
		_hunt(sim)
		_attack(sim)
	else:
		_brood(sim)
	_command(sim)
	if hall(sim) != null:
		_build(sim, sim.work_rate(me))
		_recruit(sim, sim.work_rate(me))
		_forge(sim)
		_call(sim)
		_teach(sim)


## His hall, or nothing once it has fallen.
func hall(sim):
	for b in sim.buildings:
		if b.team == me and b.alive and b.kind in ["stronghold", "hall"]:
			return b
	return null


## Remembers what his side sees of your army and your gatherers.
func _watch(sim) -> void:
	for u in sim.units:
		if u.team == me or not u.alive or u.hidden_from(me) or u.inside != null:
			continue
		if u.gathers():
			prey[u.id] = {"pos": u.pos, "time": sim.time}
		elif u.stats.attacks > 0:
			met[u.id] = {"time": sim.time, "flies": u.flies(), "shoots": u.stats.range > 2.0, "worth": worth(u), "team": u.team}
	for book in [met, prey]:
		for id in book.keys():
			if sim.time - book[id].time > REMEMBERS:
				book.erase(id)


## What a fighter counts for in an army.
func worth(u) -> float:
	if u.level > 0:
		return u.level * LEVEL_WORTH * realm.get("worth", 1.0)
	if Data.BEASTS.has(u.kind):
		return Data.BEASTS[u.kind].cost / BEAST_WORTH / Data.BEASTS[u.kind].get("count", 1)
	return Data.MONSTERS[u.kind].cost if Data.MONSTERS.has(u.kind) else 0.0


func has_all_schools(sim) -> bool:
	return schools.all(func(k): return sim.has_building(k, me))


## His trained people, wherever they are.
func band(sim) -> Array:
	return sim.units.filter(func(u): return u.team == me and u.alive and (u.kind == "commoner" or Data.CLASSES.has(u.kind)))


## The beasts he has bought. The monsters of the huts are not among them.
func pack(sim) -> Array:
	return sim.units.filter(func(u): return u.team == me and u.alive and Data.BEASTS.has(u.kind) and not u.gathers())


# --- base ----------------------------------------------------------------

func _build(sim, rate: float) -> void:
	if build.is_empty():
		var kind := _wanted(sim)
		if kind == "":
			return
		build = {"kind": kind, "progress": 0.0, "spent": 0}
	var def: Dictionary = Data.BUILDINGS[build.kind]
	var r: Array = sim._advance(build.progress, build.spent, def.cost, rate / def.time, me)
	build.progress = r[0]
	build.spent = r[1]
	if build.progress < 1.0:
		return
	var at := _site(sim, build.kind)
	if at.x < 0:
		sim.purse[me] += build.spent
		build = {}
		return
	var b = sim.add_building(build.kind, me, at)
	if b.def.has("gathers"):
		sim.add_unit(b.def.gathers, 0, me, sim.beside(b, b.pos + Vector2(0, 3)))
	build = {}


func _wanted(sim) -> String:
	var have := {}
	for b in sim.buildings:
		if b.team == me:
			have[b.kind] = have.get(b.kind, 0) + 1
	var home: String = realm.homes[1] if sim.missing(realm.homes[1], me).is_empty() else realm.homes[0]
	if not have.has(home) and not realm.homes.any(func(h): return have.has(h)):
		return home
	var rooms: Vector2i = sim.housing(me)
	for kind in realm.plan:
		if sim.dry(kind):
			continue
		if have.get(kind, 0) > 0:
			have[kind] -= 1
		elif sim.missing(kind, me).is_empty():
			if Data.BUILDINGS[kind].cost >= COSTLY and band(sim).size() + pack(sim).size() < level.first and sim.purse[me] < Data.BUILDINGS[kind].cost * 2:
				return ""  # an army first
			return kind if rooms.y - Data.BUILDINGS[kind].housing <= rooms.x else home
	return home if rooms.y > rooms.x else ""


## A spot near his hall with a way around it on every side. Towers go toward the middle of the map.
func _site(sim, kind: String) -> Vector2i:
	var home = hall(sim)
	var size: int = Data.BUILDINGS[kind].size
	var best := Vector2i(-1, -1)
	var least := INF
	var shore: bool = Data.BUILDINGS[kind].has("shore")
	for i in 900 if shore else 120:
		var far := 24 if shore else 13
		var at: Vector2i = home.cell + Vector2i(sim.rng.randi_range(-far, far), sim.rng.randi_range(-far, far))
		if not sim.can_place(kind, at, me):
			continue
		var room := true
		for y in range(-1, size + 1):
			for x in range(-1, size + 1):
				room = room and (sim.is_free(at + Vector2i(x, y)) or (shore and sim.is_water(at + Vector2i(x, y))))
		if not room:
			continue
		var d: float = Vector2(at).distance_to(Vector2(sim.SIZE, sim.SIZE) * 0.5 if Data.BUILDINGS[kind].has("weapon") else home.pos)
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
		var def: Dictionary = sim.recruit_def(o.kind, me)
		var from: Array = sim.buildings.filter(func(b): return b.team == me and b.alive and b.kind == def.needs[0])
		if from.is_empty():
			sim.purse[me] += o.spent
			orders[i] = {}
			continue
		var r: Array = sim._advance(o.progress, o.spent, def.cost, rate / def.time, me)
		o.progress = r[0]
		o.spent = r[1]
		if o.progress >= 1.0:
			sim._arrive(o.kind, from[sim.rng.randi() % from.size()], me)
			orders[i] = {}


## Schools first; while there is one, everyone but the first few waits for the others.
func _next_person(sim) -> String:
	var have := band(sim).size()
	if have >= minf(MOST, mini(level.people[0], 4 + floori(sim.time / level.people[1])) * realm.get("crowd", 1.0)) or (not has_all_schools(sim) and have >= 4):
		return ""
	var open: Array = realm.people.keys().filter(func(k): return sim.can_recruit(k, me) and realm.people[k].cost <= maxi(300, sim.purse[me]) \
		and sim.buildings.any(func(b): return b.team == me and b.kind == realm.people[k].needs[0] and b.trainees.size() < Data.TRAIN_SLOTS))
	return _pick(sim, open)


## One of these kinds. The more he has seen of your army, the rather one that is good against it.
func _pick(sim, open: Array) -> String:
	var best := ""
	var most := -INF
	var flyers := 0.0
	var shooters := 0.0
	for m in met.values():
		flyers += 1.0 / met.size() if m.flies else 0.0
		shooters += 1.0 / met.size() if m.shoots else 0.0
	for kind in open:
		var beast: bool = Data.BEASTS.has(kind)
		var stats: Dictionary = Data.BEASTS[kind] if beast else Data.CLASSES[realm.people[kind].class]
		var flies: bool = stats.get("flies", false)
		var shoots: bool = stats.range > 2.0
		var likes := 0.0
		if not met.is_empty():
			likes += (2.0 if shoots or flies else -1.0) * flyers       # someone has to reach them
			likes += (1.0 if stats.speed >= 3.0 else 0.0) * shooters   # be upon the archers before they have shot twice
			likes += (0.6 if flies else 0.0) * (1.0 - shooters)        # swords cannot reach the sky
		likes = likes * level.picks + sim.rng.randf()
		if likes > most:
			most = likes
			best = kind
	return best


func _next_beast(sim) -> String:
	var fetchers: int = sim.units.filter(func(u): return u.team == me and u.gathers()).size()
	var mines: int = sim.buildings.filter(func(b): return b.team == me and b.kind == mine).size()
	if mines > 0 and fetchers < maxi(mines + (1 if sim.time > 240.0 else 0), mines * level.fetchers[0] if sim.time > level.fetchers[1] else 0):
		var kinds: Array = realm.menu.monstrous.filter(func(k): return Data.GATHERERS.has(k))
		return kinds[sim.rng.randi() % kinds.size()]
	# A few of them go to sea, as soon as there is a yard.
	var sailors: Array = realm.menu.monstrous.filter(func(k): return Data.BEASTS.get(k, {}).has("swims"))
	if sim.sea and not sailors.is_empty() and sim.can_recruit(sailors[0], me) and pack(sim).filter(func(u): return u.swims).size() < mini(level.fleet, 1 + floori(sim.time / 240.0)) \
			and Data.BEASTS[sailors[0]].cost <= sim.purse[me]:
		return sailors[0]
	if not has_all_schools(sim) or pack(sim).size() >= mini(level.beasts[0], 1 + floori(sim.time / level.beasts[1])):
		return ""
	var open: Array = realm.menu.monstrous.filter(func(k): return not Data.GATHERERS.has(k) and not Data.BEASTS[k].has("swims") and sim.can_recruit(k, me) and Data.BEASTS[k].cost <= sim.purse[me])
	return _pick(sim, open)


## Sends everyone who can still learn something to school, and improves the schools with what is left.
func _teach(sim) -> void:
	for b in sim.buildings:
		if b.team != me or not b.kind in schools:
			continue
		b.target_level = b.cap()
		var room: int = Data.TRAIN_SLOTS - b.trainees.size() - sim.units.filter(func(u): return u.goal_building == b).size()
		for u in band(sim):
			if room <= 0 or sim.purse[me] < 200:
				break
			if u.guard and u.inside == null and u.order == "idle" and u.target == null and sim.can_train(u, b):
				sim.order_train([u], b)
				room -= 1
		if has_all_schools(sim) and b.tier < Data.TIER_CAP.size() - 1 and sim.time > TIER_FROM[b.tier + 1] * level.sooner and sim.purse[me] > Data.UPGRADE_COST[b.tier] + 400:
			sim.upgrade(b)


func _forge(sim) -> void:
	for b in sim.buildings:
		if b.team == me and b.def.has("crafts"):
			for id in Data.CRAFTS:
				if sim.purse[me] > 1200:
					sim.start_craft(b, id)


## Abilities where they do the most: in the thick of a fight, or over your walls.
func _call(sim) -> void:
	for id in realm.powers:
		if not sim.power_ready(id, me):
			continue
		var best = null
		var most := 0
		for u in sim.units:
			if u.team != me or not u.alive or u.inside != null or u.gathers():
				continue
			var fights: bool = u.target != null and sim.time - u.struck < 3.0
			var near: Array = []
			match id:
				"rally", "frenzy":
					if fights:
						near = sim.power_catch(id, u.pos, me)
				"mercy":
					if fights and u.hp * 4 < u.max_hp * 3:
						near = sim.power_catch(id, u.pos, me).filter(func(o): return o.hp * 5 < o.max_hp * 4)
				"wings":
					var to := goal(u.pos)
					if not u.guard and to.x >= 0.0 and to.distance_to(u.pos) < 22.0 and to.distance_to(u.pos) > 3.0:
						near = sim.power_catch(id, u.pos, me)
				"repulse":
					# Foes who have come close to his guns.
					if fights:
						near = sim.units.filter(func(o): return o.team != me and o.alive and not o.rocket and o.inside == null and not o.hidden_from(me) and o.pos.distance_to(u.pos) <= 3.5)
				"avatar", "swarm", "armada":
					# With an attack that has arrived, or when his own base is under attack.
					if fights and (u.guard or goal(u.pos).distance_to(u.pos) < 12.0):
						near = [u, u, u]
			if near.size() > most:
				most = near.size()
				best = u
		if most >= (2 if id == "wings" else 3):
			sim.use_power(id, best.pos, me)


# --- scouting and war ----------------------------------------------------

func _scout(sim) -> void:
	scouts = scouts.filter(func(u): return u.alive)
	# Two while there is somebody he has not found.
	var lost := range(sim.sides).any(func(side): return side != me and not side in sim.gone and not known.values().any(func(b): return b.team == side))
	if scouts.size() < (2 if lost else 1) and sim.time >= next_scout:
		var free: Array = sim.units.filter(func(u): return u.team == me and not u.swims and (u.kind == "goblin" or (me != Data.ENEMY and not u.gathers() and u.stats.attacks > 0)) and u.guard and u.inside == null and u.target == null)
		if not free.is_empty():
			var u = free[sim.rng.randi() % free.size()] if me == Data.ENEMY else free.reduce(func(a, b): return a if worth(a) <= worth(b) else b)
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
			if not sim.sights[me].knows(Vector2i(x, y)):
				var d: float = from.distance_to(Vector2(x, y)) + sim.rng.randf() * 40.0
				if d < least:
					least = d
					best = Vector2(x, y)
	return best


## The nearest building that he knows of, of the side he is after or of any other.
func goal(from: Vector2) -> Vector2:
	var best := Vector2(-1, -1)
	for b in known.values():
		if aim >= 0 and b.team != aim:
			continue
		if best.x < 0.0 or b.pos.distance_to(from) < best.distance_to(from):
			best = b.pos
	return best


## His trained people and beasts who are at home, healthy and have nothing to do.
func _free(sim) -> Array:
	return (band(sim).filter(func(u): return u.level >= 2) + pack(sim)).filter(func(u): return u.guard and u.inside == null and u.order in ["idle", "amove"] and u.target == null and u.hp >= u.max_hp * level.saves * 1.5)


## Attacks once he knows where you are and thinks he is strong enough. When you look stronger he waits for more people,
## but not forever. There is no clock: whoever keeps his army small gets fewer and weaker attacks.
func _attack(sim) -> void:
	if sim.time < next_attack or known.is_empty():
		return
	var free := _free(sim)
	if free.size() < level.least * realm.get("crowd", 1.0):
		return
	var total: float = free.reduce(func(a, u): return a + worth(u), 0.0)
	var home: Vector2 = hall(sim).pos if hall(sim) != null else free[0].pos
	var best := -1
	var least := INF
	for side in sim.sides:
		var theirs: Array = known.values().filter(func(b): return b.team == side)
		if theirs.is_empty():
			continue
		var looks: float = theirs.filter(func(b): return b.def.has("weapon")).size() * TOWER_WORTH
		for m in met.values():
			looks += m.worth if m.get("team", Data.PLAYER) == side else 0.0
		var way: float = theirs.map(func(b): return b.pos.distance_to(home)).min() * FAR
		if side == Data.ENEMY:
			# Everyone knows that he grows, seen or not. Nobody goes for him because they are tired of waiting.
			looks = maxf(looks, DREADED[0] + DREADED[1] * sim.time)
			if total * MARCHES < looks * BOLD:
				continue
			way -= PRIZE
		elif total * level.sends < looks * (1.0 - (sim.time - next_attack) / level.waits[2]):
			continue
		# Now and then someone else looks better, or two rivals would always pick on the same one.
		var price: float = looks * sim.rng.randf_range(0.7, 1.3) + way + (sim.rng.randf() * WHIM if sim.sides > 2 else 0.0)
		if price < least:
			least = price
			best = side
	if best < 0:
		return
	aim = best
	next_attack = sim.time + level.waits[1]
	attacks += 1
	# For the hoard he risks everything, and leaves his own base almost empty.
	sim.march(muster(sim, MARCHES if aim == Data.ENEMY else level.sends), goal(home))
	if aim == Data.PLAYER:
		sim.say("An army is coming for you: %s!" % sim.title(me))


## Waits until his army is overwhelming, and then tries to wipe out whoever he finds.
func _brood(sim) -> void:
	var total := func(who: Array) -> float: return who.reduce(func(a, u): return a + worth(u), 0.0)
	if not war.is_empty():
		war = war.filter(func(u): return u.alive)
		if total.call(war) >= war_strength * 0.25:
			return
		# Beaten. The rest go home, and next time he comes with more.
		for u in war:
			_recall(sim, u)
		war = []
		needs *= LARGER
		stirred = false
		return
	var strength: float = total.call(_free(sim))
	if stirred:
		_scout(sim)
	elif strength >= needs * STIRS:
		stirred = true
		next_scout = sim.time
		if me == Data.ENEMY:
			sim.say("The warchief's army is almost ready for war. His scouts are looking for bases!")
	var seen: float = met.values().reduce(func(a, m): return a + m.worth, 0.0)
	if strength < maxf(needs, seen * OUTNUMBERS) or known.is_empty():
		return
	war = muster(sim, MARCHES)
	war_strength = total.call(war)
	attacks += 1
	sim.march(war, goal(hall(sim).pos if hall(sim) != null else war[0].pos))
	if me == Data.ENEMY:
		sim.say("The warchief marches to war with his whole army!")


## Picks who marches: this share of all who are free, or else his usual one.
func muster(sim, share: float = level.sends) -> Array:
	var free := _free(sim)
	var strength: float = free.reduce(func(a, u): return a + worth(u), 0.0) * share + 0.01
	var out: Array = []
	for u in free:
		if out.is_empty() or strength >= worth(u):
			strength -= worth(u)
			u.guard = false
			out.append(u)
	return out


## Sends one of them home, to stay there as a guard.
func _recall(sim, u) -> void:
	u.guard = true
	u.pace = INF
	u.target = null
	sim.order_move([u], u.home)


## Turns back whoever is badly hurt, heroes above all, and a whole attack that has met too much.
func _withdraw(sim) -> void:
	if level.saves <= 0.0:
		return
	var out := (band(sim) + pack(sim)).filter(func(u): return not u.guard and u.inside == null and u.turned <= 0.0 and u.expires == INF)
	var foes: Array = sim.units.filter(func(u): return u.team != me and u.alive and not u.hidden_from(me) and u.inside == null and u.stats.attacks > 0) if level.yields > 0.0 and not out.is_empty() else []
	for u in out:
		var hero: bool = u.build.get("most", 0) == 1
		if (hero or level.yields > 0.0) and u.hp < u.max_hp * level.saves * (1.3 if hero else 1.0):
			_recall(sim, u)
		elif level.yields > 0.0 and u.target != null:
			var with: float = 0.0
			for o in sim.units:
				if o.team == me and o.alive and o.inside == null and o.pos.distance_to(u.pos) < 10.0:
					with += worth(o) * o.hp / o.max_hp
			var against := 0.0
			for o in foes:
				if o.pos.distance_to(u.pos) < 10.0:
					against += worth(o) * o.hp / o.max_hp
			if against > with * level.yields:
				_recall(sim, u)


## A few quick beasts go for your gatherers where he saw them last.
func _hunt(sim) -> void:
	hunters = hunters.filter(func(u): return u.alive and not u.guard)
	if level.hunts <= 0.0 or sim.time < next_hunt or prey.is_empty() or not hunters.is_empty():
		return
	var quick := pack(sim).filter(func(u): return u.guard and u.order == "idle" and u.target == null and u.stats.speed >= FAST and u.hp >= u.max_hp * 0.7)
	if quick.size() < 2:
		return
	next_hunt = sim.time + level.hunts
	hunters = quick.slice(0, 4)
	var last: Dictionary = prey.values().reduce(func(a, b): return a if a.time >= b.time else b)
	for u in hunters:
		u.guard = false
	sim.order_move(hunters, last.pos, true)


func _command(sim) -> void:
	# Hunters who find nobody there come home again.
	for u in hunters:
		if u.order == "idle" and u.target == null:
			_recall(sim, u)
	# Attackers who are done go for the next thing they know of, or look for one.
	for u in sim.units:
		if u.team == me and not u.guard and u.alive and u.order == "idle" and u.target == null and u.turned <= 0.0 and u.stats.attacks > 0 and u.inside == null and not u in scouts:
			if not hostile and war.is_empty() or aim in sim.gone:
				_recall(sim, u)  # called up to defend him; the fight is over
				continue
			var to := goal(u.pos)
			if to.x >= 0.0 and to.distance_to(u.pos) < 3.0:
				continue
			if to.x < 0.0:
				to = _unseen(sim, u.pos)
			if to.x >= 0.0:
				sim.order_move([u], to, true)
	# Whoever comes near his base meets the whole band.
	for foe in sim.units:
		if foe.team != me and not foe.rocket and not foe.hidden_from(me) and foe.inside == null and sim.buildings.any(func(b): return b.team == me and b.pos.distance_to(foe.pos) < 11.0):
			var ready := (band(sim).filter(func(u): return u.level > 0) + pack(sim)).filter(func(u): return u.guard and u.inside == null and u.order == "idle" and u.target == null and u.pos.distance_to(foe.pos) < 40.0 and u.home.distance_to(foe.pos) < 40.0)
			if not ready.is_empty():
				sim.order_move(ready, foe.pos, true)
			return
