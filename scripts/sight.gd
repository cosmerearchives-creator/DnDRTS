extends RefCounted
## What one side has found of the map, and the darkness that gloom towers and the Nightmother spread.
## Found ground stays uncovered for good. Inside the darkness of the other side's gloom tower
## it only sees what is right beside its own people. Both sides have one of these.

const Data = preload("res://scripts/data.gd")
const FAR := 9.0      # how far people see, in cells
const BLIND := 2.5    # how far they see inside a foe's darkness

var found: Image      # white and solid where they have been, empty elsewhere, so both can serve as masks
var shown: Image      # the same, without what a foe's darkness covers now
var version := 0      # goes up whenever the pictures change
var glooms: Array = []  # every working gloom tower and whoever carries darkness along: [team, centre, reach, what it is]
var warned := false

var team := 0
var night: Image
var looked := {}      # id -> the cell it last looked around from
var rounds := {}      # reach -> a round mask


func _init(size: int, side: int) -> void:
	team = side
	found = Image.create(size, size, false, Image.FORMAT_LA8)
	shown = found.duplicate()
	night = found.duplicate()


func lit(c: Vector2i) -> bool:
	return _has(shown, c)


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


## Looks around for everyone. Only those who moved cost anything, unless there is a foe's darkness about.
func refresh(sim) -> void:
	var now: Array = []
	for b in sim.buildings:
		if b.alive and b.def.has("gloom") and sim.work_rate(b.team) >= 1.0:
			now.append([b.team, b.pos, b.def.gloom, b])
	for u in sim.units:
		if u.alive and u.inside == null and u.build.get("gloom", 0.0) > 0.0:
			now.append([u.team, u.pos.floor() + Vector2(0.5, 0.5), u.build.gloom, u])
	var foreign := func(g): return g[0] != team
	if now.filter(foreign) != glooms.filter(foreign):
		looked.clear()
	glooms = now
	var mine: Array = []
	var foes: Array = []
	for t in sim.units + sim.buildings:
		if t.alive and (t.is_building or t.inside == null):
			(mine if t.team == team else foes).append(t)
	var moved: Array = []
	for t in mine:
		var c := Vector2i(t.pos.floor())
		if looked.get(t.id) != c:
			looked[t.id] = c
			moved.append(t)

	var theirs := glooms.filter(foreign)
	if not moved.is_empty() or not theirs.is_empty():
		version += 1
		var before: Image = found.duplicate() if not theirs.is_empty() else null
		for t in moved:
			_light(found, t.pos, 10.0 + t.size if t.is_building else maxf(FAR, t.stats.range + 1.0))
		for g in theirs:
			_copy_round(before, found, g)
		var groping := mine.filter(func(t): return _within(t, theirs, BLIND + t.radius()))
		for t in groping:
			_light(found, t.pos, BLIND + t.radius())
		shown.copy_from(found)
		for g in theirs:
			_copy_round(night, shown, g)
		for t in groping:
			_light(shown, t.pos, BLIND + t.radius())
			if team == Data.PLAYER and not warned and _within(t, theirs):
				warned = true
				var tower: bool = theirs.any(func(g): return g[3].is_building and _within(t, [g]))
				sim.say("A gloom tower swallows the light here. Find it and tear it down!" if tower else "Night walks with the Nightmother. Get close to see who is there!")
	for t in foes:
		t.hidden = not _shows(shown, t)
