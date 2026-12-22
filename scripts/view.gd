extends Node2D
## Draws everything that changes. All art is drawn in code for now.

const Data = preload("res://scripts/data.gd")
const HALF := Vector2(32, 16)
const TEAM := [Color("3d7be0"), Color("c8372d")]
const SKIN := {"goblin": Color("7fa648"), "orc": Color("5d7d4a"), "ogre": Color("b08d5f")}

var main
var pings: Array = []
var font: Font = ThemeDB.fallback_font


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
	for p in pings:
		_ring(p.cell, 0.5 * (1.0 - p.t * 2.0) + 0.1, Color.LIME_GREEN)
	for s in main.selected:
		if s.is_building:
			_footprint(s.cell, s.size, Color(1, 1, 1, 0.22))
	if main.placing and not sim.build.is_empty():
		var at: Vector2i = main.placing_cell()
		var ok: bool = sim.can_place(sim.build.kind, at)
		_footprint(at, Data.BUILDINGS[sim.build.kind].size, Color(0.2, 1, 0.3, 0.5) if ok else Color(1, 0.2, 0.2, 0.5))
	var things: Array = []
	for b in sim.buildings:
		if screen.has_point(to_screen(b.pos)):
			things.append(b)
	for u in sim.units:
		if u.inside == null and screen.has_point(to_screen(u.pos)):
			things.append(u)
	things.sort_custom(func(a, b): return a.pos.x + a.pos.y < b.pos.x + b.pos.y)
	for t in things:
		if t.is_building:
			_building(t)
		else:
			_unit(t)
	for e in sim.effects:
		if e.t >= 0.0:
			_effect(e)
	draw_set_transform(Vector2.ZERO)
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
	var n := 2 + floori(amount / 160.0)
	for i in n:
		var h := hash(Vector3i(c.x, c.y, i))
		var o := p + Vector2(h % 34 - 17, (floori(h / 64.0) % 16) - 8)
		_poly([o + Vector2(-4, 0), o + Vector2(0, 2.5), o + Vector2(4, 0), o + Vector2(0, -6)], Color("e3b23c"))
		_poly([o + Vector2(0, 2.5), o + Vector2(4, 0), o + Vector2(0, -6)], Color("a87718"))


func _bar(at: Vector2, w: float, frac: float, col: Color) -> void:
	draw_rect(Rect2(at - Vector2(w * 0.5 + 1, 1), Vector2(w + 2, 5)), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(at - Vector2(w * 0.5, 0), Vector2(w * clampf(frac, 0.0, 1.0), 3)), col)


func _health_color(f: float) -> Color:
	return Color.LIME_GREEN if f > 0.5 else (Color.GOLD if f > 0.25 else Color.RED)


## Isometric box between two heights, optionally tapering towards the top.
func _box(c: Vector2, size: Vector2, z0: float, z1: float, col: Color, taper: float = 0.0) -> void:
	var t := size * taper * 0.5
	var up0 := Vector2(0, -z0)
	var up1 := Vector2(0, -z1)
	var r := c + Vector2(size.x, 0)
	var f := c + size
	var l := c + Vector2(0, size.y)
	var tb := to_screen(c + t) + up1
	var tr := to_screen(r + Vector2(-t.x, t.y)) + up1
	var tf := to_screen(f - t) + up1
	var tl := to_screen(l + Vector2(t.x, -t.y)) + up1
	_poly([to_screen(l) + up0, to_screen(f) + up0, tf, tl], col)
	_poly([to_screen(f) + up0, to_screen(r) + up0, tr, tf], col.darkened(0.3))
	if taper < 0.95:
		_poly([tb, tr, tf, tl], col.lightened(0.18))


func _building(b) -> void:
	var s: float = b.size
	var c := Vector2(b.cell)
	var col: Color = b.def.color
	var team: Color = TEAM[b.team]
	var h: float = b.def.height
	var dark := col.darkened(0.45)
	_footprint(b.cell, b.size, Color(0, 0, 0, 0.3))
	var m := Vector2.ONE * 0.12
	var body := Vector2.ONE * (s - 0.24)
	var mid := to_screen(b.pos)
	var pulse := 0.5 + 0.5 * sin(main.sim.time * 3.0 + b.id)
	match b.kind:
		"hall":
			_box(c + m, body, 0, 8, dark)
			_box(c + Vector2(0.45, 0.45), Vector2(2.1, 2.1), 8, 34, col)
			_box(c + Vector2(0.35, 0.35), Vector2(2.3, 2.3), 34, h, team, 0.9)
			for o in [Vector2(0.15, 2.25), Vector2(2.25, 0.15), Vector2(2.25, 2.25)]:
				_box(c + o, Vector2(0.6, 0.6), 0, 42, col.lightened(0.08))
				_box(c + o - Vector2(0.05, 0.05), Vector2(0.7, 0.7), 42, 60, team.darkened(0.1), 0.96)
		"well":
			_box(c + m, body, 0, 10, col)
			var p := mid - Vector2(0, 12)
			draw_set_transform(p, 0, Vector2(1, 0.5))
			draw_circle(Vector2.ZERO, 27, Color("22344f"))
			draw_circle(Vector2.ZERO, 22, Color("37c8f0").lerp(Color("9beeff"), pulse))
			draw_set_transform(Vector2.ZERO)
			_box(c + Vector2(0.1, 0.1), Vector2(0.3, 0.3), 0, 38, team)
			_box(c + Vector2(1.6, 1.6), Vector2(0.3, 0.3), 0, 26, team)
			draw_circle(mid - Vector2(0, 24 + pulse * 8), 5, Color(0.7, 0.95, 1, 0.8))
		"refinery":
			_box(c + m, body, 0, 6, dark)
			_box(c + Vector2(0.2, 0.2), Vector2(1.5, 2.5), 6, 34, col)
			_box(c + Vector2(0.15, 0.15), Vector2(1.6, 2.6), 34, 50, team, 0.8)
			_box(c + Vector2(1.95, 0.3), Vector2(0.7, 0.7), 6, 58, Color("6d5a4a"))
			draw_circle(to_screen(c + Vector2(2.3, 0.65)) - Vector2(0, 66 + pulse * 6), 7 + pulse * 3, Color(0.8, 0.8, 0.8, 0.35))
			for o in [Vector2(2.1, 1.6), Vector2(2.4, 2.1), Vector2(2.0, 2.4)]:
				_box(c + o, Vector2(0.35, 0.35), 6, 15, Color("e3b23c"))
		"barracks":
			_box(c + m, body, 0, 24, col)
			_box(c + Vector2(0.02, 0.02), Vector2(1.96, 1.96), 24, h + 6, team, 0.75)
			var d := to_screen(c + Vector2(1.0, 1.88))
			draw_rect(Rect2(d + Vector2(-7, -17), Vector2(12, 18)), Color("2c1c12"))
			_swords(to_screen(c + Vector2(1.88, 1.0)) - Vector2(0, 14))
		"shrine":
			_box(c + m, body, 0, 8, dark)
			for o in [Vector2(0.2, 0.2), Vector2(1.45, 0.2), Vector2(0.2, 1.45)]:
				_box(c + o, Vector2(0.35, 0.35), 8, h, col, 0.6)
			var orb := mid - Vector2(0, 30 + pulse * 5)
			draw_circle(orb, 16, Color(0.5, 1, 0.3, 0.18))
			draw_circle(orb, 10, Color("6ee03a").lerp(Color("c9ff8f"), pulse))
			draw_circle(orb, 4, Color("1b0a2e"))
			_box(c + Vector2(1.45, 1.45), Vector2(0.35, 0.35), 8, h, team, 0.6)
		"tower":
			_box(c + m, body, 0, h - 14, col, 0.25)
			_box(c + Vector2(0.08, 0.08), Vector2(0.84, 0.84), h - 14, h - 4, team)
			draw_line(mid + Vector2(-12, -h - 2), mid + Vector2(12, -h - 2), Color("3a2a1c"), 3)
			draw_line(mid + Vector2(0, -h + 4), mid + Vector2(0, -h - 9), Color("3a2a1c"), 3)
		_:
			_box(c + m, body, 0, h * 0.5, col)
			_box(c + Vector2(-0.05, -0.05), Vector2.ONE * (s + 0.1), h * 0.5, h + 10, Color("8f7a4e"), 0.92)
			var pole := mid - Vector2(0, h + 8)
			draw_line(pole, pole - Vector2(0, 22), Color("2c1c12"), 2)
			_poly([pole - Vector2(0, 22), pole + Vector2(16, -17), pole - Vector2(0, 11)], team)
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


func _swords(p: Vector2) -> void:
	draw_line(p + Vector2(-6, 6), p + Vector2(6, -8), Color.LIGHT_GRAY, 2)
	draw_line(p + Vector2(6, 6), p + Vector2(-6, -8), Color.LIGHT_GRAY, 2)


func _unit(u) -> void:
	var p := to_screen(u.pos)
	var team: Color = TEAM[u.team]
	var side := 1.0 if to_screen(u.facing).x >= 0.0 else -1.0
	var moving: bool = u.path_i < u.path.size()
	var bob := absf(sin(main.sim.time * 9.0 + u.id)) * 2.0 if moving else 0.0
	if u in main.selected:
		_ring(u.pos, u.radius() + 0.12, Color.LIME_GREEN)
	draw_set_transform(p, 0, Vector2(1, 0.5))
	draw_circle(Vector2.ZERO, 9 if u.radius() < 0.4 else 17, Color(0, 0, 0, 0.35))
	var big := 1.75 if u.kind == "ogre" else (0.8 if u.kind == "goblin" else 1.0)
	draw_set_transform(p - Vector2(0, bob), 0, Vector2(side * big, big))
	match u.kind:
		"wagon":
			draw_rect(Rect2(-17, -17, 26, 11), Color("7a5230"))
			draw_rect(Rect2(-17, -9, 26, 3), team)
			if u.cargo > 0:
				_poly([Vector2(-15, -17), Vector2(-4, -25), Vector2(7, -17)], Color("e3b23c"))
			draw_circle(Vector2(-11, -4), 5, Color("2c1c12"))
			draw_circle(Vector2(4, -4), 5, Color("2c1c12"))
			draw_rect(Rect2(10, -13, 11, 7), Color("8c6a4a"))
			draw_circle(Vector2(21, -15), 3.5, Color("8c6a4a"))
		"fighter":
			_body(team, Color("b9c0c9"), Color("e8b98f"))
			_poly([Vector2(-5, -20), Vector2(0, -28), Vector2(5, -20)], Color("9aa3ad"))
			draw_line(Vector2(7, -9), Vector2(13, -24), Color.WHITE, 2)
			draw_circle(Vector2(-5, -10), 5, team.lightened(0.2))
			draw_circle(Vector2(-5, -10), 2, Color.GOLD)
		"warlock":
			_poly([Vector2(-8, 0), Vector2(8, 0), Vector2(4, -17), Vector2(-4, -17)], Color("43265f"))
			_poly([Vector2(-2, 0), Vector2(2, 0), Vector2(2, -16), Vector2(-2, -16)], team)
			draw_circle(Vector2(0, -20), 5.5, Color("2c1740"))
			draw_circle(Vector2(1.5, -19), 3, Color("d9a988"))
			draw_circle(Vector2(9, -13), 3.5, Color("8dff4f"))
			draw_circle(Vector2(9, -13), 6, Color(0.5, 1, 0.3, 0.25))
		"commoner":
			_body(Color("8a6f4d"), Color("a78b63"), Color("e8b98f"))
			draw_rect(Rect2(-4, -11, 8, 2), team)
			draw_line(Vector2(7, 0), Vector2(7, -20), Color("5b4028"), 2)
		_:
			var skin: Color = SKIN[u.kind]
			_body(Color("4b3626"), skin, skin)
			draw_rect(Rect2(-4, -10, 8, 2.5), team)
			draw_circle(Vector2(2, -20), 1.2, Color.RED)
			draw_line(Vector2(6, -8), Vector2(11, -22), Color("6b4a2c") if u.kind == "ogre" else Color("9aa3ad"), 3)
	draw_set_transform(Vector2.ZERO)
	var top := p - Vector2(0, 33 if big <= 1.0 else 50)
	var frac: float = float(u.hp) / u.max_hp
	if u in main.selected or frac < 1.0:
		_bar(top, 20, frac, _health_color(frac))
	if u.level > 0:
		draw_string_outline(font, top + Vector2(-9, -3), str(u.level), HORIZONTAL_ALIGNMENT_CENTER, 18, 11, 4, Color.BLACK)
		draw_string(font, top + Vector2(-9, -3), str(u.level), HORIZONTAL_ALIGNMENT_CENTER, 18, 11, Color.GOLD if u.level >= 10 else Color.WHITE)


func _body(cloth: Color, chest: Color, skin: Color) -> void:
	draw_rect(Rect2(-4, -7, 3, 7), cloth.darkened(0.4))
	draw_rect(Rect2(1, -7, 3, 7), cloth.darkened(0.4))
	draw_rect(Rect2(-5, -16, 10, 10), chest)
	draw_rect(Rect2(-5, -9, 10, 3), cloth)
	draw_circle(Vector2(0, -20), 4.5, skin)


func _effect(e: Dictionary) -> void:
	var f: float = e.t / e.dur
	var to := to_screen(e.to) - Vector2(0, 14)
	match e.type:
		"eldritch":
			var from := to_screen(e.from) - Vector2(0, 14)
			var pts := PackedVector2Array()
			var n := (to - from).orthogonal().normalized()
			for i in 9:
				pts.append(from.lerp(to, i / 8.0) + n * (0.0 if i in [0, 8] else randf_range(-5, 5)))
			draw_polyline(pts, Color(0.4, 1, 0.25, 0.35 * (1 - f)), 8)
			draw_polyline(pts, Color(0.75, 1, 0.55, 1 - f), 2.5)
			draw_circle(to, 8 * (1 - f), Color(0.6, 1, 0.4, 0.7))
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
