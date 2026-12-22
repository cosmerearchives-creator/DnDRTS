extends Node2D
## Draws everything that changes. Sprites come from art/atlas.png; see tools/make_atlas.py.

const Data = preload("res://scripts/data.gd")
const Art = preload("res://scripts/art.gd")
const Glow = preload("res://scripts/glow.gd")
const HALF := Vector2(32, 16)
const TEAM := [Color("4a86ff"), Color("ff4a3d")]
const TALL := {"goblin": 29.0, "ogre": 54.0, "wagon": 34.0, "orc": 41.0, "commoner": 42.0}

var main
var pings: Array = []
var decor: Array = []  # rocks and trees: they stand still, but units can walk behind them
var glow
var bars: Array = []
var levels: Array = []
var shown: Array = []  # what is on screen this frame, for the glow layer
var font: Font = ThemeDB.fallback_font


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for c in main.sim.blocked:
		if main.sim.blocked[c] == "rock":
			var h: int = absi(hash(c))
			decor.append({"pos": Vector2(c) + Vector2(0.5, 0.5), "name": ("tree%d" if h % 5 < 2 else "rock%d") % (floori(h / 8.0) % 2), "is_decor": true})
	glow = Glow.new()
	glow.view = self
	add_child(glow)


static func to_screen(cell: Vector2) -> Vector2:
	return Vector2((cell.x - cell.y) * HALF.x, (cell.x + cell.y) * HALF.y)


static func to_cell(p: Vector2) -> Vector2:
	return Vector2(p.x / HALF.x + p.y / HALF.y, p.y / HALF.y - p.x / HALF.x) * 0.5


func ping(cell: Vector2) -> void:
	pings.append({"cell": cell, "t": 0.0})


## Whatever is under this world position: units first, then buildings.
func pick(p: Vector2):
	var best = null
	var best_d: float = 34.0 / main.camera.zoom.x if main.touch else 18.0
	for u in main.sim.units:
		if u.inside == null:
			var d := p.distance_to(to_screen(u.pos) - Vector2(0, 11))
			if d < best_d:
				best_d = d
				best = u
	if best != null:
		return best
	var front := -INF
	for b in main.sim.buildings:
		var h: float = b.def.height
		var hit := false
		for lift in [0.0, h * 0.5, h]:
			var c := to_cell(p + Vector2(0, lift))
			if Rect2(Vector2(b.cell), Vector2.ONE * b.size).has_point(c):
				hit = true
		if hit and b.pos.x + b.pos.y > front:
			front = b.pos.x + b.pos.y
			best = b
	return best


func _process(delta: float) -> void:
	for p in pings:
		p.t += delta
	pings = pings.filter(func(p): return p.t < 0.4)


func _draw() -> void:
	var sim = main.sim
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var screen := (inv * Rect2(Vector2.ZERO, get_viewport_rect().size)).grow(120)
	for c in sim.ore:
		_ore(c, sim.ore[c], screen)
	for u in sim.units:
		if u.inside == null and screen.has_point(to_screen(u.pos)):
			_shadow(u)
	for u in main.selected:
		if not u.is_building:
			_ring(u.pos, u.radius() + 0.12, Color.LIME_GREEN)
	for p in pings:
		_ring(p.cell, 0.5 * (1.0 - p.t * 2.0) + 0.1, Color.LIME_GREEN)
	for s in main.selected:
		if s.is_building:
			_footprint(s.cell, s.size, Color(1, 1, 1, 0.22))
	if main.placing and not sim.build.is_empty():
		var at: Vector2i = main.placing_cell()
		var ok: bool = sim.can_place(sim.build.kind, at)
		_footprint(at, Data.BUILDINGS[sim.build.kind].size, Color(0.2, 1, 0.3, 0.5) if ok else Color(1, 0.2, 0.2, 0.5))
	var things: Array = decor.filter(func(d): return screen.has_point(to_screen(d.pos)))
	for b in sim.buildings:
		if screen.has_point(to_screen(b.pos)):
			things.append(b)
	for u in sim.units:
		if u.inside == null and screen.has_point(to_screen(u.pos)):
			things.append(u)
	things.sort_custom(func(a, b): return a.pos.x + a.pos.y < b.pos.x + b.pos.y)
	shown = things
	for t in things:
		if t is Dictionary:
			_sprite(t.name, to_screen(t.pos))
		elif t.is_building:
			_building(t)
		else:
			_unit(t)
	# Bars and then numbers go last, together, so the sprites draw as one batch.
	for b in bars:
		draw_rect(Rect2(b[0] - Vector2(b[1] * 0.5 + 1, 1), Vector2(b[1] + 2, 5)), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(b[0] - Vector2(b[1] * 0.5, 0), Vector2(b[1] * clampf(b[2], 0.0, 1.0), 3)), b[3])
	bars.clear()
	for l in levels:
		draw_string_outline(font, l[0], l[1], HORIZONTAL_ALIGNMENT_CENTER, 18, 11, 4, Color.BLACK)
	for l in levels:
		draw_string(font, l[0], l[1], HORIZONTAL_ALIGNMENT_CENTER, 18, 11, l[2])
	levels.clear()
	for e in sim.effects:
		if e.t >= 0.0:
			_effect(e)
	glow.queue_redraw()
	if main.dragging and not main.placing:
		var a: Vector2 = inv * main.drag_from
		var box := Rect2(a, main.mouse_world() - a).abs()
		draw_rect(box, Color(0.4, 1, 0.4, 0.12))
		draw_rect(box, Color.LIME_GREEN, false, 1.5)


func _poly(points: Array, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), col)


func _ring(cell: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		pts.append(to_screen(cell + Vector2.from_angle(TAU * i / 16.0) * r))
	draw_polyline(pts, col, 1.5)


func _footprint(cell: Vector2i, size: int, col: Color) -> void:
	var c := Vector2(cell)
	_poly([to_screen(c), to_screen(c + Vector2(size, 0)), to_screen(c + Vector2(size, size)), to_screen(c + Vector2(0, size))], col)


func _ore(c: Vector2i, amount: int, screen: Rect2) -> void:
	var p := to_screen(Vector2(c) + Vector2(0.5, 0.5))
	if not screen.has_point(p):
		return
	_sprite("gold%d" % clampi(floori(amount / 160.0), 0, 2), p)


## Draws an atlas sprite with its anchor at p, in the current transform.
func _sprite(sprite: String, p: Vector2) -> void:
	var a: Array = Art.SPRITES[sprite]
	draw_texture_rect_region(Art.ATLAS, Rect2(p - a[1] * Art.SCALE, a[0].size * Art.SCALE), a[0])


## Soft shadow plus a faint team colour, so both sides are easy to tell apart in the dark.
func _shadow(u) -> void:
	var p := to_screen(u.pos)
	var w: float = 30.0 if u.radius() < 0.4 else 54.0
	var region: Rect2 = Art.SPRITES.glow[0]
	draw_texture_rect_region(Art.ATLAS, Rect2(p - Vector2(w, w * 0.5) * 0.75, Vector2(w, w * 0.5) * 1.5), region, Color(TEAM[u.team], 0.55))
	draw_texture_rect_region(Art.ATLAS, Rect2(p - Vector2(w, w * 0.5) * 0.5, Vector2(w, w * 0.5)), region, Color(0, 0, 0, 0.8))


func _bar(at: Vector2, w: float, frac: float, col: Color) -> void:
	bars.append([at, w, frac, col])


func _health_color(f: float) -> Color:
	return Color.LIME_GREEN if f > 0.5 else (Color.GOLD if f > 0.25 else Color.RED)


func _building(b) -> void:
	var s: float = b.size
	var c := Vector2(b.cell)
	var h: float = b.def.height
	var mid := to_screen(b.pos)
	_sprite(b.kind, mid)
	var top := mid - Vector2(0, h + 24)
	var frac: float = float(b.hp) / b.max_hp
	if b in main.selected or frac < 1.0:
		_bar(top, 26 * s, frac, _health_color(frac))
	if b.upgrading > 0.0:
		_bar(top - Vector2(0, 7), 26 * s, 1.0 - b.upgrading / Data.UPGRADE_TIME, Color.DEEP_SKY_BLUE)
	if not b.trainees.is_empty():
		var x: float = -(b.trainees.size() - 1) * 7.0
		for u in b.trainees:
			_bar(top + Vector2(x, -8), 11, u.train_progress, Color.VIOLET)
			x += 14
	if b.def.has("teaches"):
		for i in b.tier:
			draw_circle(to_screen(c + Vector2(s, s)) + Vector2((i - 1) * 9, -4), 3.2, Color.GOLD)


func _unit(u) -> void:
	var p := to_screen(u.pos)
	var side := 1.0 if to_screen(u.facing).x >= 0.0 else -1.0
	var moving: bool = u.path_i < u.path.size()
	var bob := absf(sin(main.sim.time * 9.0 + u.id)) * 2.0 if moving else 0.0
	# Walking rocks from foot to foot.
	var lean := sin(main.sim.time * 9.0 + u.id) * 0.07 if moving and u.kind != "wagon" else 0.0
	draw_set_transform(p - Vector2(0, bob), lean, Vector2(side, 1))
	_sprite("wagon_full" if u.kind == "wagon" and u.cargo > 0 else u.kind, Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
	var top := p - Vector2(0, TALL.get(u.kind, 40.0) + 5.0)
	var frac: float = float(u.hp) / u.max_hp
	if u in main.selected or frac < 1.0:
		_bar(top, 20, frac, _health_color(frac))
	if u.level > 0:
		levels.append([top + Vector2(-9, -3), str(u.level), Color.GOLD if u.level >= 10 else Color.WHITE])


## The jagged path of an Eldritch Blast. It flickers, but both layers must agree within a frame.
static func beam_points(e: Dictionary) -> PackedVector2Array:
	var to := to_screen(e.to) - Vector2(0, 14)
	var from := to_screen(e.from)
	from += Vector2(13.0 if to.x >= from.x else -13.0, -33)  # the tip of the staff
	var n := (to - from).orthogonal().normalized()
	var pts := PackedVector2Array()
	for i in 9:
		var off := float(absi(hash(Vector3i(Engine.get_process_frames() >> 1, i, int(from.x + to.y)))) % 100) / 10.0 - 5.0
		pts.append(from.lerp(to, i / 8.0) + n * (0.0 if i in [0, 8] else off))
	return pts


func _star(p: Vector2, r: float, col: Color) -> void:
	var pts: Array = []
	for i in 16:
		pts.append(p + Vector2.from_angle(TAU * i / 16.0) * (r if i % 2 == 0 else r * 0.4))
	if r > 0.5:
		_poly(pts, col)


func _effect(e: Dictionary) -> void:
	var f: float = e.t / e.dur
	var to := to_screen(e.to) - Vector2(0, 14)
	match e.type:
		"eldritch":
			var pts := beam_points(e)
			draw_polyline(pts, Color(0.72, 1, 0.55, 1 - f), 3.0)
			draw_polyline(pts, Color(1, 1, 1, 1 - f), 1.2)
			_star(to, 9.0 * (1.0 - f * 0.5), Color(0.85, 1, 0.75, 1 - f))
		"bolt":
			var from := to_screen(e.from) - Vector2(0, 54 if e.tower else 14)
			var head := from.lerp(to, f)
			draw_line(head, head - (to - from).normalized() * 16, Color("d9c7a0"), 2.5)
		"melee":
			var a := (to - to_screen(e.from)).angle()
			draw_arc(to, 9, a - 1.2 + f, a + 1.2 + f, 8, Color(1, 1, 1, 1 - f), 2.5)
		"number":
			_label(to - Vector2(0, 14 + f * 18), e.text, Color.ORANGE if e.crit else Color.WHITE, 1 - f, 17 if e.crit else 12)
		"gold":
			_label(to - Vector2(0, 40 + f * 20), e.text, Color.GOLD, 1 - f, 15)
		"levelup":
			_label(to - Vector2(0, 24 + f * 20), "LEVEL UP", Color.GOLD, 1 - f, 13)
			draw_arc(to, 8 + f * 22, 0, TAU, 20, Color(1, 0.85, 0.3, 1 - f), 2)
		"death":
			draw_circle(to + Vector2(0, 10), 5 + f * 8, Color(0.4, 0.05, 0.05, 0.6 * (1 - f)))
		"boom":
			draw_circle(to, 20 + f * 60, Color(1, 0.55, 0.15, 0.7 * (1 - f)))
			draw_circle(to, 10 + f * 35, Color(1, 0.9, 0.5, 1 - f))


func _label(p: Vector2, text: String, col: Color, alpha: float, size: int) -> void:
	p.x -= 40
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, 80, size, 4, Color(0, 0, 0, alpha))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, 80, size, Color(col, alpha))
