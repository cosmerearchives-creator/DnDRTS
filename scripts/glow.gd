extends Node2D
## Light: torches, magic and explosions, added on top of the scene.

const Art = preload("res://scripts/art.gd")
const FIRE := Color("ff9238")
const ELDRITCH := Color("6dff3a")
const MANA := Color("3aa8ff")
const KINDS := {"fire": FIRE, "eld": ELDRITCH, "mana": MANA, "gloom": Color("9a4cff"), "holy": Color("ffcf6a")}
const SPELLS := {"bard": Color("d65cff"), "cleric": Color("ffcf6a"), "druid": Color("ff8a2a"), "sorcerer": Color("ff6a1c"), "wizard": Color("5ab4ff")}
# Classes that carry a light: its colour, size and strength.
const CARRIED := {"warlock": [ELDRITCH, 13, 0.6], "wizard": [MANA, 13, 0.6], "druid": [Color("a8ff3a"), 9, 0.4], "cleric": [Color("ffcf6a"), 11, 0.5], "sorcerer": [FIRE, 15, 0.55],
	"shaman": [Color("a8c8ff"), 12, 0.6], "lich": [ELDRITCH, 18, 0.7],
	"cultist": [FIRE, 12, 0.55], "demonlock": [ELDRITCH, 15, 0.55], "prophet": [FIRE, 16, 0.65], "imp": [FIRE, 11, 0.5], "soulblade": [ELDRITCH, 13, 0.4], "raven": [Color("9a4cff"), 15, 0.6], "leira": [Color("ffcf6a"), 11, 0.35]}

var view


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func light(p: Vector2, r: float, col: Color, strength: float) -> void:
	draw_texture_rect_region(Art.SHEETS[0], Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), Art.SPRITES.glow[0], Color(col, strength))


func _draw() -> void:
	var time: float = view.main.sim.time
	for t in view.shown:
		if t is Dictionary:
			continue
		var p: Vector2 = view.to_screen(t.pos)
		if t.is_building:
			var flicker := 0.9 + 0.1 * sin(time * 7.0 + t.id) * sin(time * 4.3 + t.id * 2.0)
			for l in Art.LIGHTS.get(t.look, []):
				light(p + l[0], l[1], KINDS[l[2]], l[3] * flicker)
			continue
		p.y -= view.lift(t)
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
		var to: Vector2 = view.to_screen(e.to) - Vector2(0, 14)
		match e.type:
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
