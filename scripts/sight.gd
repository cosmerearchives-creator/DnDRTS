extends RefCounted
## What one side has found of the map, and what it sees of it now. Every side has one of these.
##
## By day, found ground stays uncovered for good. At night only what is near its own people, its buildings or a light
## it has found is seen; the rest is remembered as it was. Inside the darkness of the other side's gloom tower
## it only sees what is right beside its own people, day and night. Whoever attacks from far away gives itself away.

const Data = preload("res://scripts/data.gd")
const FAR := 9.0      # how far people see by day, in cells
const BLIND := 2.5    # how far they see inside a foe's darkness
# How far they see at night, by what helps them: see sense() in unit.gd. Sonar itself only hears, see _call().
const NIGHT := {"": 5.0, "lantern": 7.5, "night": 15.0, "sonar": 5.0}
const SONAR := 15.0   # how far sonar hears
const PULSE := 3.0    # seconds between two of its calls

var found: Image      # white and solid where they have been, empty elsewhere, so all three can serve as masks
var known: Image      # the same, without what a foe's darkness covers now
var shown: Image      # what they see at this moment: by day all that is known
var version := 0      # goes up whenever the pictures change
var glooms: Array = []  # every working gloom tower and whoever carries darkness along: [team, centre, reach, what it is]
var echoes: Array = []  # hidden foes that sonar has just heard: {pos, time}
var calls: Array = []   # where it called from: {pos, time}
var next_call := 0.0
var warned := false

var team := 0
var nothing: Image
var looked := {}      # id -> the cell it last looked around from
var rounds := {}      # reach -> a round mask
var night := false    # whether it was night the last time
var flares := 0       # how many foes gave themselves away by shooting from afar, the last time
var watchers := 0     # how many looked around then


func _init(size: int, side: int) -> void:
	team = side
	found = Image.create(size, size, false, Image.FORMAT_LA8)
	known = found.duplicate()
	shown = found.duplicate()
	nothing = found.duplicate()


## Seen right now.
func lit(c: Vector2i) -> bool:
	return _has(shown, c)


## Found, and not covered by a foe's darkness. At night there may be someone there all the same.
func knows(c: Vector2i) -> bool:
	return _has(known, c)


func _has(picture: Image, c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < picture.get_width() and c.y < picture.get_height() and picture.get_pixelv(c).a > 0.5


## Whether any part of a unit or building shows in this picture.
func _shows(picture: Image, t) -> bool:
	if not t.is_building:
		return _has(picture, Vector2i(t.pos.floor()))
	for y in t.size:
		for x in t.size:
			if _has(picture, t.cell + Vector2i(x, y)):
				return true
	return false


func _light(picture: Image, at: Vector2, reach: float) -> void:
	for y in range(ceili(at.y - reach - 0.5), floori(at.y + reach - 0.5) + 1):
		var half := sqrt(maxf(0.0, reach * reach - (y + 0.5 - at.y) * (y + 0.5 - at.y)))
		var from := ceili(at.x - half - 0.5)
		picture.fill_rect(Rect2i(from, y, floori(at.x + half - 0.5) - from + 1, 1), Color.WHITE)


## Copies the round area of a gloom tower from one picture to another.
func _copy_round(from: Image, to: Image, g: Array) -> void:
	var wide := ceili(g[2]) * 2 + 1
	if not rounds.has(g[2]):
		var mask := Image.create(wide, wide, false, Image.FORMAT_LA8)
		_light(mask, Vector2.ONE * wide * 0.5, g[2])
		rounds[g[2]] = mask
	var corner := Vector2i(g[1].floor()) - Vector2i.ONE * ceili(g[2])
	var part := Rect2i(corner, Vector2i.ONE * wide).intersection(Rect2i(Vector2i.ZERO, to.get_size()))
	to.blit_rect_mask(from.get_region(part), rounds[g[2]].get_region(Rect2i(part.position - corner, part.size)), Rect2i(Vector2i.ZERO, part.size), part.position)


static func _within(t, area: Array, more: float = 0.0) -> bool:
	for g in area:
		if t.pos.distance_to(g[1]) <= g[2] + more:
			return true
	return false


## How far a unit or building sees.
func _reach(t) -> float:
	if t.is_building:
		return maxf((6.0 if night else 10.0) + t.size, t.def.light[0] if t.def.has("light") else 0.0)
	return NIGHT[t.sense()] if night else maxf(FAR if not t.stats.has("sees") else 0.0, t.stats.get("sees", t.stats.range + 1.0))


## How far it sees inside a foe's darkness.
static func _gropes(t) -> float:
	return t.def.pierces if t.is_building and t.def.has("pierces") else BLIND + t.radius()


## Sonar calls every few seconds. At night it also learns the lie of the land; who is out there, see refresh(). Returns who called.
func _call(sim, mine: Array) -> Array:
	echoes = echoes.filter(func(e): return sim.time - e.time < PULSE)
	calls = calls.filter(func(c): return sim.time - c.time < PULSE)
	if sim.time < next_call:
		return []
	var bats := mine.filter(func(t): return not t.is_building and t.sense() == "sonar")
	if not bats.is_empty():
		next_call = sim.time + PULSE
	for t in bats:
		calls.append({"pos": t.pos, "time": sim.time})
		if night:
			_light(found, t.pos, SONAR)
	return bats


## Looks around for everyone. By day only those who moved cost anything, unless there is a foe's darkness about.
func refresh(sim) -> void:
	var now: Array = []
	for b in sim.buildings:
		if b.alive and b.def.has("gloom") and sim.work_rate(b.team) >= 1.0:
			now.append([b.team, b.pos, b.def.gloom, b])
	for u in sim.units:
		if u.alive and u.inside == null and u.build.get("gloom", 0.0) > 0.0:
			now.append([u.team, u.pos.floor() + Vector2(0.5, 0.5), u.build.gloom, u])
	var foreign := func(g): return g[0] != team
	var turned: bool = night != sim.is_night()
	night = sim.is_night()
	if turned or now.filter(foreign) != glooms.filter(foreign):
		looked.clear()
	glooms = now
	var mine: Array = []
	var foes: Array = []
	for t in sim.units + sim.buildings:
		if t.alive and (t.is_building or t.inside == null):
			if t.team != team:
				foes.append(t)
			elif t.is_building or not t.rocket:   # a rocket does not look around
				mine.append(t)
	var moved: Array = []
	for t in mine:
		var c := Vector2i(t.pos.floor())
		if looked.get(t.id) != c:
			looked[t.id] = c
			moved.append(t)

	var firing := foes.filter(func(t): return t.exposed > sim.time)
	var theirs := glooms.filter(foreign)
	var before: Image = found.duplicate() if not theirs.is_empty() else null
	var bats := _call(sim, mine)
	# At night it also counts when somebody is gone.
	if (night and not bats.is_empty()) or turned or not moved.is_empty() or not theirs.is_empty() or not firing.is_empty() or flares > 0 or (night and watchers != mine.size()):
		version += 1
		for t in moved:
			_light(found, t.pos, _reach(t))
		for g in theirs:
			_copy_round(before, found, g)
		var groping := mine.filter(func(t): return _within(t, theirs, _gropes(t)))
		for t in groping:
			_light(found, t.pos, _gropes(t))
		for l in sim.lights:
			if not l.seen[team] and _has(found, Vector2i(l.pos.floor())):
				l.seen[team] = true
				_light(found, l.pos, l.r)
		known.copy_from(found)
		if night:
			shown.copy_from(nothing)
			for t in mine:
				_light(shown, t.pos, _reach(t))
			for l in sim.lights:
				if l.seen[team]:
					_light(shown, l.pos, l.r)
		for g in theirs:
			_copy_round(nothing, known, g)
			_copy_round(nothing, shown, g)
		for t in groping:
			_light(known, t.pos, _gropes(t))
			_light(shown, t.pos, _gropes(t))
			if team == Data.PLAYER and not warned and _within(t, theirs):
				warned = true
				var tower: bool = theirs.any(func(g): return g[3].is_building and _within(t, [g]))
				sim.say("A gloom tower swallows the light here. Find it and tear it down!" if tower else "Night walks with the Nightmother. Get close to see who is there!")
		# Only for the moment, so not on the picture of what was found.
		for t in firing:
			_light(known, t.pos, 1.5 + t.radius())
			_light(shown, t.pos, 1.5 + t.radius())
		if not night:
			shown.copy_from(known)
	flares = firing.size()
	watchers = mine.size()
	for t in foes:
		var veiled := not _shows(shown, t)
		# Under the water nobody is seen, until they fire or something that hunts them comes near.
		if not t.is_building and t.stats.has("dives") and t.exposed <= sim.time and not mine.any(func(m): return not m.is_building and m.stats.has("detects") and m.pos.distance_to(t.pos) <= m.stats.detects):
			veiled = true
		t.hide_from(team, veiled)
		if t.is_building and team == Data.PLAYER:
			t.noticed = t.noticed or not veiled
			t.recalled = veiled and t.noticed and _shows(known, t)
		# Sonar hears whoever it cannot see, even in a foe's darkness.
		if veiled and (t.is_building or not t.stats.has("dives")) and bats.any(func(b): return b.pos.distance_to(t.pos) <= SONAR):
			echoes.append({"pos": t.pos, "time": sim.time})
