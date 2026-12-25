extends Node2D
## Light: torches, magic and explosions, added on top of the scene.

const Art = preload("res://scripts/art.gd")
const Data = preload("res://scripts/data.gd")
const FIRE := Color("ff9238")
const ELDRITCH := Color("6dff3a")
const MANA := Color("3aa8ff")
const KINDS := {"fire": FIRE, "eld": ELDRITCH, "mana": MANA, "gloom": Color("9a4cff"), "holy": Color("ffcf6a"), "leaf": Color("b8ff3a")}
const SPELLS := {"bard": Color("d65cff"), "cleric": Color("ffcf6a"), "druid": Color("ff8a2a"), "sorcerer": Color("ff6a1c"), "wizard": Color("5ab4ff")}
# Classes that carry a light: its colour, size and strength.
const CARRIED := {"warlock": [ELDRITCH, 13, 0.6], "wizard": [MANA, 13, 0.6], "druid": [Color("a8ff3a"), 9, 0.4], "cleric": [Color("ffcf6a"), 11, 0.5], "sorcerer": [FIRE, 15, 0.55],
	"shaman": [Color("a8c8ff"), 12, 0.6], "lich": [ELDRITCH, 18, 0.7],
	"cultist": [FIRE, 12, 0.55], "demonlock": [ELDRITCH, 15, 0.55], "prophet": [FIRE, 16, 0.65], "imp": [FIRE, 11, 0.5], "soulblade": [ELDRITCH, 13, 0.4], "scribe": [MANA, 13, 0.55], "tinker": [MANA, 9, 0.4], "artificer": [MANA, 16, 0.45], "raven": [Color("9a4cff"), 15, 0.6], "leira": [Color("ffcf6a"), 11, 0.35]}

var view


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func light(p: Vector2, r: float, col: Color, strength: float) -> void:
	draw_texture_rect_region(Art.sheet(0), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), Art.SPRITES.glow[0], Color(col, strength))


## What shines on the map, once you have found it.
func _lamps(time: float) -> void:
	var sim = view.main.sim
	var dark: float = sim.darkness()
	var screen: Rect2 = (get_viewport().get_canvas_transform().affine_inverse() * Rect2(Vector2.ZERO, get_viewport_rect().size)).grow(300)
	for l in sim.lights:
		var p: Vector2 = view.to_screen(l.pos)
		if not l.seen[0] or not screen.has_point(p) or not sim.sight.knows(Vector2i(l.pos.floor())):
			continue
		var col: Color = view.Maps.LIGHTS[l.kind].colour
		var flicker := 1.0 + 0.08 * sin(time * 8.0 + l.pos.x) * sin(time * 5.1 + l.pos.y)
		var wide: float = l.r * 45.0
		draw_texture_rect_region(Art.sheet(0), Rect2(p - Vector2(wide, wide * 0.5), Vector2(wide, wide * 0.5) * 2.0), Art.SPRITES.glow[0], Color(col, (0.08 + 0.22 * dark) * flicker))
		match l.kind:
			"torch":
				light(p - Vector2(0, 54), 34, col, (0.4 + 0.3 * dark) * flicker)
			"crystals":
				light(p - Vector2(0, 22), 56, col, 0.15 + 0.12 * dark)
			"lava":
				light(p, 100, col, (0.25 + 0.15 * dark) * flicker)
			"fireflies":
				_flies(l.pos, 16, 1.0, col, time, dark)


func _flies(around: Vector2, many: int, spread: float, col: Color, time: float, dark: float) -> void:
	for i in many:
		var a := i * 2.4 + time * (0.12 + 0.02 * (i % 5))
		var at: Vector2 = view.to_screen(around + Vector2.from_angle(a) * (0.8 + (i % 7) * 0.6) * spread) - Vector2(0, 18 + 12 * sin(time * 0.9 + i * 1.7))
		var blink := maxf(0.0, sin(time * (1.1 + 0.13 * (i % 4)) + i * 2.1))
		light(at, 11, col, blink * (0.35 + 0.5 * dark))
		light(at, 3, Color.WHITE, blink * (0.4 + 0.6 * dark))


## Whether you see a building's fires: always your own, the other side's only while you see it and not from memory.
static func shines(b) -> bool:
	return b.team == Data.PLAYER or not b.hidden


## After dark every building lights the ground around it. Close together they share, so that a full base is not glaring.
func _hearths(time: float, dusk: float) -> void:
	var lit: Array = view.shown.filter(func(t): return not t is Dictionary and t.is_building and shines(t) and Art.LIGHTS.has(t.look) and not t.def.has("gloom"))
	for b in lit:
		if b.def.has("light"):  # a light tower, bright on its own and as wide as it shows
			var far: float = b.def.light[0] * 45.0
			draw_texture_rect_region(Art.sheet(0), Rect2(view.to_screen(b.pos) - Vector2(far, far * 0.5), Vector2(far, far * 0.5) * 2.0), Art.SPRITES.glow[0],
				Color(b.def.light[1], 0.34 * dusk * (1.0 + 0.05 * sin(time * 6.0 + b.id))))
			continue
		var near := 0.0
		for o in lit:
			near += maxf(0.0, 1.0 - b.pos.distance_to(o.pos) / 7.0) if not o.def.has("light") else 0.0
		var wide: float = (3.0 + b.size) * 45.0
		var flicker := 1.0 + 0.04 * sin(time * 5.0 + b.id) * sin(time * 3.1 + b.id * 2.0)
		draw_texture_rect_region(Art.sheet(0), Rect2(view.to_screen(b.pos) - Vector2(wide, wide * 0.5), Vector2(wide, wide * 0.5) * 2.0), Art.SPRITES.glow[0],
			Color(KINDS[Art.LIGHTS[b.look][0][2]], 0.4 * dusk * flicker / near))


func _draw() -> void:
	var time: float = view.main.sim.time
	_lamps(time)
	var dusk: float = view.main.sim.darkness()
	if dusk > 0.0:
		_hearths(time, dusk)
	for t in view.shown:
		if t is Dictionary:
			continue
		var p: Vector2 = view.to_screen(t.pos)
		if t.is_building:
			if not shines(t):
				continue
			var flicker := 0.9 + 0.1 * sin(time * 7.0 + t.id) * sin(time * 4.3 + t.id * 2.0)
			for l in Art.LIGHTS.get(t.look, []):
				light(p + l[0], l[1] * (1.0 + 0.3 * dusk), KINDS[l[2]], l[3] * flicker * (1.0 + 0.1 * dusk))
			if t.def.has("roams"):
				_flies(t.pos, 7, 0.5, t.def.light[1], time, dusk)
			continue
		if t.rocket:   # its own fire, and what falls of it on the ground below
			var burn: Array = view.nozzle(t)
			var flicker := 0.85 + 0.15 * sin(time * 61.0 + t.id)
			light(burn[0] - burn[1] * 7.0, 34, FIRE, 0.85 * flicker)
			light(burn[0], 13, Color("ffe6b0"), 0.9)
			var wide := 120.0
			draw_texture_rect_region(Art.sheet(0), Rect2(p - Vector2(wide, wide * 0.5), Vector2(wide, wide * 0.5) * 2.0), Art.SPRITES.glow[0], Color(FIRE, (0.12 + 0.3 * dusk) * flicker))
			continue
		p.y -= view.lift(t)
		if t.mark == 3:
			light(p - Vector2(0, view.TALL.get(t.kind, 40.0) * 0.5), 20.0 + 40.0 * t.size, MANA, 0.22 + 0.05 * sin(time * 3.0 + t.id))
		if t.look == "scarab" or t.kind == "skyeye":
			light(p - Vector2(0, 14.0 if t.kind == "scarab" else 36.0), 14, MANA, 0.4)
		if t.saved > time:
			light(p - Vector2(0, 14), 32, Color("ffcf6a"), 0.3)
		elif t.rallied > time:
			light(p - Vector2(0, 12), 26, Color("ffcf6a"), 0.2)
		if t.furious > time:
			light(p - Vector2(0, 14), 18.0 + 2.0 * t.fury, Color(1, 0.12, 0.05), 0.12 * t.fury)
		if t.frenzied > time:
			light(p - Vector2(0, 12), 26, FIRE, 0.25)
		if t.look == "witch":
			light(p, 26, KINDS.gloom, 0.5)
		if t.look == "avatar":
			light(p - Vector2(0, 60), 120, FIRE, 0.45 + 0.05 * sin(time * 9.0))
		elif t.winged > time:
			light(p - Vector2(0, 22), 24, FIRE, 0.3)
		if CARRIED.has(t.look):
			var c: Array = CARRIED[t.look]
			light(p + Art.TIPS[t.look][view.direction(t.facing) * 11 + view.frame(t)], c[1], c[0], c[2])
	for z in view.main.sim.zones:
		var left: float = minf(1.0, (z.until - time) * 2.0)
		light(view.to_screen(z.pos) - Vector2(0, 8), 30.0 + z.skill.r * 42.0, view.Skills.COLORS[z.skill.col], 0.35 * left)
	for e in view.main.sim.effects:
		if e.t < 0.0:
			continue
		var f: float = 1.0 - e.t / e.dur
		var to: Vector2 = view.goal(e)
		match e.type:
			"bullet":
				if f > 0.75:
					light(view.to_screen(e.from) + view.tip(e), 22, Color("ffd080"), 0.7)
			"shell" when f < 0.45:
				light(to, 44, FIRE, 1.6 * f)
			"launch":
				light(view.to_screen(e.from) - Vector2(0, 22), 90, FIRE, maxf(0.0, f - 0.6) * 2.4)
			"impact":
				light(to, 130, FIRE, f * f)
				light(to, 55, Color("ffe6b0"), maxf(0.0, f - 0.5) * 2.0)
			"airburst":
				light(view.to_screen(e.to) - Vector2(0, view.height(e.up, e.far)), 80, FIRE, f * f)
			"repulse":
				light(to, 60 + e.r * 50, MANA, 0.8 * f)
			"arrival":
				light(to, 60, MANA, 0.6 * f)
			"eldritch":
				var pts: PackedVector2Array = view.beam_points(e)
				draw_polyline(pts, Color(ELDRITCH, 0.16 * f), 16)
				draw_polyline(pts, Color(ELDRITCH, 0.4 * f), 7)
				light(to, 34, ELDRITCH, 0.5 * f)
			"shot":
				light((view.to_screen(e.from) + view.tip(e)).lerp(to, 1.0 - f), 20, view.tint(e), 0.8)
			"cone" when e.kind == "dragon":
				var mouth: Vector2 = view.to_screen(e.from) + view.tip(e)
				for i in 8:
					var k := (i + 1) / 8.0 * minf(1.0, (1.0 - f) * 2.5)
					light(mouth.lerp(view.to_screen(e.to), k), 26 + 85 * k, FIRE, 0.8 * f)
			"beam", "line", "cone", "flash":
				light(to, 44, view.tint(e), 0.6 * f)
			"slam", "spin", "sweep":
				light(to, 30 + e.r * 30, view.tint(e), 0.45 * f)
			"dawn":
				light(to, 90 + e.r * 60, Color("ffcf6a"), 0.6 * f * f)
			"blast", "burst":
				light(to, 40 + e.r * 45, view.tint(e), 0.9 * f)
			"fireball":
				light(to, 60 + e.r * 45, FIRE, f)
				light(to, 25 + e.r * 25, Color("ffe08a"), f)
			"lightning":
				light(to, 90, Color("9cc4ff"), 0.9 * f)
			"bomb" when f < 0.4:
				light(to, 46, FIRE, 0.9 * f * 2.5)
			"blink":
				light(to, 40, KINDS.gloom, 0.8 * f)
				light(view.to_screen(e.from) - Vector2(0, 14), 40, KINDS.gloom, 0.8 * f)
			"smite":
				light(to, 48, Color("ffcf6a"), 0.9 * f)
			"heal":
				light(to, 34, Color("6dff8a"), 0.7 * f)
			"levelup":
				light(to, 46, Color.GOLD, 0.6 * f)
			"boom":
				light(to, 190, FIRE, 0.9 * f)
