extends Node2D
## Light: torches, magic and explosions, added on top of the scene.

const Art = preload("res://scripts/art.gd")
const FIRE := Color("ff9238")
const ELDRITCH := Color("6dff3a")
const MANA := Color("3aa8ff")
# Building lights: offset from the centre, size, colour, strength.
const LIGHTS := {
	"hall": [[Vector2(-66, 8), 58, FIRE, 0.5], [Vector2(-20, 38), 50, FIRE, 0.4], [Vector2(52, 24), 44, FIRE, 0.3]],
	"refinery": [[Vector2(-52, 12), 50, FIRE, 0.5], [Vector2(14, 2), 55, FIRE, 0.55]],
	"barracks": [[Vector2(-28, 16), 44, FIRE, 0.55]],
	"stronghold": [[Vector2(-34, 18), 62, FIRE, 0.45], [Vector2(40, 34), 48, FIRE, 0.4]],
	"hut": [[Vector2(-27, 16), 46, FIRE, 0.42]],
	"tower": [[Vector2(0, -44), 34, FIRE, 0.4]],
	"well": [[Vector2(0, -16), 62, MANA, 0.6], [Vector2(0, -38), 26, MANA, 0.6]],
	"shrine": [[Vector2(0, -43), 40, ELDRITCH, 0.75], [Vector2(0, -10), 78, ELDRITCH, 0.3]],
}

var view


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func light(p: Vector2, r: float, col: Color, strength: float) -> void:
	draw_texture_rect_region(Art.ATLAS, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), Art.SPRITES.glow[0], Color(col, strength))


func _draw() -> void:
	var time: float = view.main.sim.time
	for t in view.shown:
		if t is Dictionary:
			continue
		var p: Vector2 = view.to_screen(t.pos)
		if t.is_building:
			var flicker := 0.9 + 0.1 * sin(time * 7.0 + t.id) * sin(time * 4.3 + t.id * 2.0)
			for l in LIGHTS.get(t.kind, []):
				light(p + l[0], l[1], l[2], l[3] * flicker)
		elif t.kind == "warlock":
			var side := 1.0 if view.to_screen(t.facing).x >= 0.0 else -1.0
			light(p + Vector2(13 * side, -33), 13, ELDRITCH, 0.6)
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
			"levelup":
				light(to, 46, Color.GOLD, 0.6 * f)
			"boom":
				light(to, 190, FIRE, 0.9 * f)
