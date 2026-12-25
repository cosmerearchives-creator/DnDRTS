extends Node2D
## Draws everything that changes. Sprites come from art/atlas.png; see tools/render.py.

const Data = preload("res://scripts/data.gd")
const Art = preload("res://scripts/art.gd")
const Skills = preload("res://scripts/skills.gd")
const Glow = preload("res://scripts/glow.gd")
const Fog = preload("res://scripts/fog.gd")
const Maps = preload("res://scripts/maps.gd")
const DUSK := Color(1.0, 0.8, 0.66)      # what the light looks like on the way to the night, and in it
const NIGHT := Color(0.5, 0.58, 0.86)
const HALF := Vector2(32, 16)
static var TEAM := [Color("4a86ff"), Color("ff4a3d"), Color("a45cff"), Color("ffc93d")]  # you, the warchief, the rivals
const TALL := {"goblin": 29.0, "ogre": 60.0, "wagon": 38.0, "orc": 50.0, "skeleton": 42.0, "shaman": 50.0, "lich": 58.0, "troll": 62.0, "giant": 96.0, "dragon": 128.0, "aurochs": 56.0, "hound": 28.0, "bear": 40.0, "griffin": 66.0, "mammoth": 78.0, "fiend": 52.0, "witch": 48.0, "hellhound": 34.0, "imp": 48.0, "wyvern": 72.0, "colossus": 88.0, "avatar": 128.0, "gobhound": 32.0, "gobbat": 62.0, "scarab": 32.0, "skyeye": 50.0, "falcon": 54.0, "rhino": 46.0, "mechanist": 60.0, "cannon": 46.0, "spider": 72.0, "marauder": 98.0, "skylance": 14.0}
const FRAMES := 11  # stand, six of walking, four of attacking

var main
var pings: Array = []
var decor := {}        # rocks and trees by 8x8 block of cells; units can walk behind them
var near_decor: Array = []  # the ones around the camera, back to front
var near_area := Rect2i()
var snowy := {}        # building id -> true if its roof is white
var glow
var over := Node2D.new()  # orders and selections, drawn on top of the dark
var bars: Array = []
var levels: Array = []
var shown: Array = []  # what is on screen this frame, for the glow layer
var font: Font = ThemeDB.fallback_font
var sky := CanvasModulate.new()
var bright := Color.WHITE  # undoes the colour of the sky, for what must stay readable


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for c in main.sim.blocked:
		var type: String = main.sim.blocked[c]
		if type in ["tree", "rock"]:
			var h: int = absi(hash(c))
			var land: Vector2 = main.sim.land(Vector2(c))
			var place := "snow" if land.y > 0.5 else ("dead" if land.x > 0.5 else "forest")
			var at := Vector2(c) + Vector2(0.3 + (h % 41) / 100.0, 0.3 + (floori(h / 41.0) % 41) / 100.0)
			var block := Vector2i((at / 8.0).floor())
			if not decor.has(block):
				decor[block] = []
			decor[block].append({"pos": at, "name": "%s_%s%d" % [place, type, floori(h / 2000.0) % (4 if type == "tree" else 3)]})
	for l in main.sim.lights:
		if Art.SPRITES.has(l.kind):
			var block := Vector2i((l.pos / 8.0).floor())
			if not decor.has(block):
				decor[block] = []
			decor[block].append({"pos": l.pos, "name": l.kind})
	add_child(sky)
	glow = Glow.new()
	glow.view = self
	add_child(glow)
	var fog := Fog.new()
	fog.setup(main.sim, to_screen)
	add_child(fog)
	add_child(over)
	over.draw.connect(_draw_over)


static func to_screen(cell: Vector2) -> Vector2:
	return Vector2((cell.x - cell.y) * HALF.x, (cell.x + cell.y) * HALF.y)


static func to_cell(p: Vector2) -> Vector2:
	return Vector2(p.x / HALF.x + p.y / HALF.y, p.y / HALF.y - p.x / HALF.x) * 0.5


## Your own side, and whatever of the other is not in the dark. Buildings are remembered through the night.
func sees(t) -> bool:
	return t.team == Data.PLAYER or not t.hidden or (t.is_building and t.recalled)


func ping(cell: Vector2) -> void:
	pings.append({"cell": cell, "t": 0.0})


## Whatever is under this world position: units first, unless they stand behind the building that was tapped.
func pick(p: Vector2):
	var who = null
	var best_d: float = 34.0 / main.camera.zoom.x if main.touch else 18.0
	for u in main.sim.units:
		if u.inside == null and sees(u) and not (u.rocket and u.team == Data.PLAYER):
			var d: float = p.distance_to(to_screen(u.pos) - Vector2(0, lift(u) + maxf(11.0, TALL.get(u.kind, 0.0) * 0.4))) - (u.radius() - 0.28) * 45.0
			if d < best_d:
				best_d = d
				who = u
	var best = null
	var front := -INF
	for b in main.sim.buildings:
		var h: float = b.def.height
		var hit := false
		for lift in [0.0, h * 0.5, h]:
			var c := to_cell(p + Vector2(0, lift))
			if Rect2(Vector2(b.cell), Vector2.ONE * b.size).has_point(c):
				hit = true
		if hit and sees(b) and b.pos.x + b.pos.y > front:
			front = b.pos.x + b.pos.y
			best = b
	return best if who == null or (best != null and not who.flies() and who.pos.x + who.pos.y < front) else who


## Which of the eight pictures faces this way on the map.
static func direction(facing: Vector2) -> int:
	return posmod(roundi(facing.angle() / (PI / 4.0)), 8)


## The animation frame a person or monster should show now.
func frame(u) -> int:
	var since: float = main.sim.time - u.struck
	if since < 0.45:
		return 9
	if u.flies() and (u.target == null or u.cooldown >= 0.32):
		return 1 + int(main.sim.time * 8.0 + u.id * 1.7) % 6
	if u.path_i < u.path.size():
		return 1 + int(main.sim.time * 13.0 + u.id * 1.7) % 6
	if since < 0.7:
		return 10
	if u.target != null and u.cooldown < 0.32:
		return 7 if u.cooldown > 0.14 else 8
	return 0


func _find_decor(screen: Rect2) -> void:
	var area := Rect2i(Vector2i((screen.position / 200.0).floor()), Vector2i((screen.size / 200.0).ceil()) + Vector2i.ONE)
	if area == near_area:
		return
	near_area = area
	near_decor.clear()
	var box := Rect2(Vector2(area.position) * 200.0, Vector2(area.size) * 200.0)
	for block in decor:
		if box.grow(260).has_point(to_screen(Vector2(block) * 8.0 + Vector2(4, 4))):
			for d in decor[block]:
				if box.has_point(to_screen(d.pos)):
					near_decor.append(d)
	near_decor.sort_custom(func(a, b): return a.pos.x + a.pos.y < b.pos.x + b.pos.y)


func _process(delta: float) -> void:
	for p in pings:
		p.t += delta
	pings = pings.filter(func(p): return p.t < 0.4)
	var dark: float = main.sim.darkness()
	sky.color = Color.WHITE.lerp(DUSK, dark * 2.0) if dark < 0.5 else DUSK.lerp(NIGHT, dark * 2.0 - 1.0)
	bright = Color(1.0 / sky.color.r, 1.0 / sky.color.g, 1.0 / sky.color.b)
	glow.modulate = bright
	over.modulate = bright


func _draw() -> void:
	var sim = main.sim
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var screen := (inv * Rect2(Vector2.ZERO, get_viewport_rect().size)).grow(150)
	for c in sim.ore:
		_ore(c, sim.ore[c], screen)
	for g in sim.sight.glooms:
		if g[0] == Data.PLAYER:
			_gloom(g[3].pos, g[2])
	for u in sim.units:
		if u.inside == null and sees(u) and screen.has_point(to_screen(u.pos)):
			_shadow(u)
	for z in sim.zones:
		if z.skill.shape == "zone" and screen.has_point(to_screen(z.pos)):
			_zone(z)
	for u in main.selected:
		if not u.is_building:
			_ring(u.pos, u.radius() + 0.12, Color.LIME_GREEN)
			if u.build.get("gloom", 0.0) > 0.0:
				_ring(u.pos, u.build.gloom, Color("b58cff"))
	for s in main.selected:
		if s.is_building:
			_footprint(self, s.cell, s.size, Color(1, 1, 1, 0.22))
			if s.def.has("gloom"):
				_ring(s.pos, s.def.gloom, Color("b58cff"))
			if s.def.has("light"):
				_ring(s.pos, s.def.get("burns", s.def.light[0]), s.def.light[1])
	for e in sim.effects:
		if e.type == "tunnels":
			_tunnels(e)
	var things: Array = []
	for b in sim.buildings:
		if sees(b) and screen.has_point(to_screen(b.pos)):
			things.append(b)
	for u in sim.units:
		if u.inside == null and sees(u) and screen.has_point(to_screen(u.pos)):
			things.append(u)
	things.sort_custom(func(a, b): return a.pos.x + a.pos.y < b.pos.x + b.pos.y)
	shown = things
	_find_decor(screen)
	var next := 0
	for t in things:
		while next < near_decor.size() and near_decor[next].pos.x + near_decor[next].pos.y < t.pos.x + t.pos.y:
			_sprite(near_decor[next].name, to_screen(near_decor[next].pos))
			next += 1
		if t.is_building:
			_building(t)
		else:
			_unit(t)
	for i in range(next, near_decor.size()):
		_sprite(near_decor[i].name, to_screen(near_decor[i].pos))
	for z in sim.zones:
		if z.skill.shape == "spirit":
			_zone(z)
	# Bars and then numbers go last, together, so the sprites draw as one batch.
	for b in bars:
		draw_rect(Rect2(b[0] - Vector2(b[1] * 0.5 + 1, 1), Vector2(b[1] + 2, 5)), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(b[0] - Vector2(b[1] * 0.5, 0), Vector2(b[1] * clampf(b[2], 0.0, 1.0), 3)), b[3] * bright)
	bars.clear()
	for l in levels:
		draw_string_outline(font, l[0], l[1], HORIZONTAL_ALIGNMENT_CENTER, 18, 11, 4, Color.BLACK)
	for l in levels:
		draw_string(font, l[0], l[1], HORIZONTAL_ALIGNMENT_CENTER, 18, 11, l[2] * bright)
	levels.clear()
	for e in sim.effects:
		if e.t >= 0.0:
			_effect(e)
	glow.queue_redraw()
	over.queue_redraw()


func _draw_over() -> void:
	for p in pings:
		_ring(p.cell, 0.5 * (1.0 - p.t * 2.0) + 0.1, Color.LIME_GREEN, over)
	var sim = main.sim
	# What sonar hears: a ring that runs outward, and a mark on everyone it met.
	for c in sim.sight.calls:
		var f: float = (sim.time - c.time) / 1.2
		if f < 1.0:
			_ring(c.pos, maxf(0.3, sim.sight.SONAR * f), Color(0.55, 1, 0.9, 0.35 * (1.0 - f)), over)
	for e in sim.sight.echoes:
		var left: float = 1.0 - (sim.time - e.time) / sim.sight.PULSE
		_ring(e.pos, 0.45, Color(0.6, 1, 0.9, left), over)
		_ring(e.pos, 0.45 + 0.5 * (1.0 - left), Color(0.6, 1, 0.9, 0.5 * left), over)
	if main.placing and not sim.build.is_empty():
		var at: Vector2i = main.placing_cell()
		var def: Dictionary = Data.BUILDINGS[sim.build.kind]
		var ok: bool = sim.can_place(sim.build.kind, at)
		_footprint(over, at, def.size, Color(0.2, 1, 0.3, 0.5) if ok else Color(1, 0.2, 0.2, 0.5))
		if def.has("gloom"):
			_ring(Vector2(at) + Vector2.ONE * def.size * 0.5, def.gloom, Color("b58cff"), over)
		if def.has("light"):
			_ring(Vector2(at) + Vector2.ONE * def.size * 0.5, def.get("burns", def.light[0]), def.light[1], over)
	if main.aiming != "" and (not main.touch or not main.touches.is_empty()):
		_ring(main.mouse_cell(), Data.POWERS[main.aiming].r, Color.GOLD, over)
	if main.dragging and not main.placing and main.aiming == "":
		var a: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * main.drag_from
		var box := Rect2(a, main.mouse_world() - a).abs()
		over.draw_rect(box, Color(0.4, 1, 0.4, 0.12))
		over.draw_rect(box, Color.LIME_GREEN, false, 1.5)


## Your own darkness: you can see through it, so it is only a shade on the ground.
func _gloom(at: Vector2, r: float) -> void:
	var half := Vector2(HALF.x, HALF.y) * r * sqrt(2.0) * 1.25
	draw_texture_rect_region(Art.sheet(0), Rect2(to_screen(at) - half, half * 2.0), Art.SPRITES.glow[0], Color(0.07, 0.02, 0.14, 0.8))


func _poly(points: Array, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), col)


func _ring(cell: Vector2, r: float, col: Color, on: Node2D = self) -> void:
	var pts := PackedVector2Array()
	var n := 16 if r < 3.0 else 48
	for i in n + 1:
		pts.append(to_screen(cell + Vector2.from_angle(TAU * i / n) * r))
	on.draw_polyline(pts, col, 1.5)


func _footprint(on: Node2D, cell: Vector2i, size: int, col: Color) -> void:
	var c := Vector2(cell)
	on.draw_colored_polygon(PackedVector2Array([to_screen(c), to_screen(c + Vector2(size, 0)), to_screen(c + Vector2(size, size)), to_screen(c + Vector2(0, size))]), col)


func _ore(c: Vector2i, amount: int, screen: Rect2) -> void:
	var p := to_screen(Vector2(c) + Vector2(0.5, 0.5))
	if not screen.has_point(p):
		return
	# Mix the pictures, mirror some and nudge them all, so a field does not look stamped.
	var h: int = absi(hash(c))
	var size := clampi(floori(amount / 270.0), 0, 2)
	var a: Array = Art.SPRITES["gold%d" % (size if h % 3 > 0 else maxi(size - 1, 0))]
	var flip := -1.0 if h % 2 == 0 else 1.0
	p += Vector2(floori(h / 8.0) % 15 - 7, floori(h / 128.0) % 9 - 4)
	var grow: float = a[2] * (0.8 + (floori(h / 2048.0) % 5) * 0.08)
	draw_texture_rect_region(Art.sheet(a[3]), Rect2(p - a[1] * grow * Vector2(flip, 1.0), a[0].size * grow * Vector2(flip, 1.0)), a[0], Color(0.8, 0.8, 0.84))


## Draws an atlas sprite with its anchor at p, in the current transform.
func _sprite(sprite: String, p: Vector2) -> void:
	_draw_art(Art.SPRITES[sprite], p)


func _draw_art(a: Array, p: Vector2, shade: Color = Color.WHITE) -> void:
	draw_texture_rect_region(Art.sheet(a[3]), Rect2(p - a[1] * a[2], a[0].size * a[2]), a[0], shade)


## Rings spreading on the water around whatever swims, in its side's colour.
func _wake(u) -> void:
	var w: float = u.radius()
	_ring(u.pos, w * 0.9, Color(TEAM[u.team], 0.75))
	for i in 2:
		var t: float = fposmod(main.sim.time * 0.55 + i * 0.5 + u.id * 0.37, 1.0)
		_ring(u.pos, w * (0.9 + t), Color(0.78, 0.9, 0.95, 0.45 * (1.0 - t)))


## A little contact shadow plus a faint team colour, so both sides are easy to tell apart in the dark.
func _shadow(u) -> void:
	if u.swims:
		_wake(u)
		return
	var p := to_screen(u.pos)
	var w: float = 30.0 if u.radius() < 0.4 else u.radius() * 120.0
	var region: Rect2 = Art.SPRITES.glow[0]
	draw_texture_rect_region(Art.sheet(0), Rect2(p - Vector2(w, w * 0.5) * 0.75, Vector2(w, w * 0.5) * 1.5), region, Color(TEAM[u.team], 0.55))
	draw_texture_rect_region(Art.sheet(0), Rect2(p - Vector2(w, w * 0.5) * 0.5, Vector2(w, w * 0.5)), region, Color(0, 0, 0, 0.45))


func _bar(at: Vector2, w: float, frac: float, col: Color) -> void:
	bars.append([at, w, frac, col])


func _health_color(f: float) -> Color:
	return Color.LIME_GREEN if f > 0.5 else (Color.GOLD if f > 0.25 else Color.RED)


func _building(b) -> void:
	var s: float = b.size
	var c := Vector2(b.cell)
	var h: float = b.def.height
	var mid := to_screen(b.pos)
	if not snowy.has(b.id):
		snowy[b.id] = main.sim.land(b.pos).y > 0.5
	var foe: bool = b.team != Data.PLAYER
	if foe:
		var w := 110.0 + 60.0 * s
		draw_texture_rect_region(Art.sheet(0), Rect2(mid - Vector2(w, w * 0.5) * 0.5, Vector2(w, w * 0.5)), Art.SPRITES.glow[0], Color(TEAM[b.team], 0.6))
	_draw_art(Art.SPRITES[b.look + "_snow" if snowy[b.id] else b.look], mid, Color(1.0, 0.8, 0.76) if foe else Color.WHITE)
	var top := mid - Vector2(0, h + 24)
	var frac: float = float(b.hp) / b.max_hp
	if (b in main.selected or frac < 1.0) and (not foe or not b.hidden):
		_bar(top, 26 * s, frac, _health_color(frac))
	if foe:
		return  # what goes on inside is his business
	if b.upgrading > 0.0:
		_bar(top - Vector2(0, 7), 26 * s, 1.0 - b.upgrading / b.upgrade_time, Color.DEEP_SKY_BLUE)
	if not b.trainees.is_empty():
		var x: float = -(b.trainees.size() - 1) * 7.0
		for u in b.trainees:
			_bar(top + Vector2(x, -8), 11, u.train_progress, Color.VIOLET)
			x += 14
	if b.def.has("teaches"):
		for i in b.tier:
			draw_circle(to_screen(c + Vector2(s, s)) + Vector2((i - (b.tier - 1) * 0.5) * 9, -4), 3.2, Color.GOLD)


## How high borrowed wings hold someone, in world pixels.
func lift(u) -> float:
	if u.rocket:
		return height(u.flown(), u.from.distance_to(u.dest))
	if u.kind == "marauder" or (u.kind == "falcon" and u.expires < INF):
		var coming: float = 1.0 - minf(1.0, (main.sim.time - u.wings_from) / 0.9) if u.expires < INF else 0.0
		return 260.0 * coming * coming + 2.5 * sin(main.sim.time * 1.7 + u.id)
	return 26.0 * clampf(minf(main.sim.time - u.wings_from, u.winged - main.sim.time) * 2.0, 0.0, 1.0) if u.winged > 0.0 else 0.0


## How high a rocket is after this share of its way: up steeply, level for a while, and down on its nose.
static func height(f: float, far: float) -> float:
	return (34.0 + far * 7.0) * (1.0 - pow(2.0 * f - 1.0, 4.0)) + 26.0 * (1.0 - f)


## Where on the screen it is then.
static func aloft(from: Vector2, dest: Vector2, f: float) -> Vector2:
	return to_screen(from.lerp(dest, f)) - Vector2(0, height(f, from.distance_to(dest)))


## Puffs of smoke that stay where the rocket was and thin out.
func _smoke(from: Vector2, dest: Vector2, f: float, fade: float = 1.0) -> void:
	var far := maxf(0.5, from.distance_to(dest))
	var last := floori(f * far / 0.16)
	for i in range(maxi(0, last - 38), last + 1):
		var age := (f * far / 0.16 - i) / 39.0
		var sway := Vector2(sin(i * 2.7) * 3.0, cos(i * 1.9) * 2.0) * (0.4 + age * 2.0)
		draw_circle(aloft(from, dest, i * 0.16 / far) + sway - Vector2(0, age * 9.0), 1.8 + 6.5 * sqrt(age), Color(0.72, 0.71, 0.7, 0.34 * (1.0 - age) * fade))


## Where the fire comes out of a rocket, and which way it points.
static func nozzle(u) -> Array:
	var f: float = u.flown()
	var way := (aloft(u.from, u.dest, minf(1.0, f + 0.02)) - aloft(u.from, u.dest, maxf(0.0, f - 0.02))).normalized()
	return [aloft(u.from, u.dest, f) - way * 15.0, way]


func _rocket(u) -> void:
	var f: float = u.flown()
	_smoke(u.from, u.dest, f)
	var burn := nozzle(u)
	var side: Vector2 = burn[1].orthogonal()
	var flicker: float = 0.8 + 0.2 * sin(main.sim.time * 71.0 + u.id) + 0.18 * sin(main.sim.time * 47.0)
	var boost := 1.7 - 0.7 * smoothstep(0.0, 0.3, f)   # it burns hardest on the way up
	for ring in [[5.0, 25.0, Color(1, 0.36, 0.06, 0.75)], [3.4, 17.0, Color(1, 0.72, 0.2, 0.9)], [1.8, 9.0, Color(0.85, 0.95, 1, 1)]]:
		_poly([burn[0] + side * ring[0], burn[0] + burn[1] * 3.0, burn[0] - side * ring[0], burn[0] - burn[1] * ring[1] * flicker * boost + side * sin(main.sim.time * 53.0) * 1.5], ring[2] * bright)
	var art: Array = Art.UNITS.skylance[direction(u.facing) * 3 + (0 if f < 0.24 else 1 if f < 0.76 else 2)]
	_draw_art(art, aloft(u.from, u.dest, f) + (art[1] - art[0].size * 0.5) * art[2])   # its middle, not the ground below it
	if u.hp < u.max_hp:
		_bar(aloft(u.from, u.dest, f) - Vector2(0, 20), 18.0, float(u.hp) / u.max_hp, _health_color(float(u.hp) / u.max_hp))


## Cogs that fly out of whatever was hit, and fall again.
func _cogs(at: Vector2, f: float, n: int, far: float, seed_: int) -> void:
	for i in n:
		var way := Vector2.from_angle(i * 2.4 + seed_)
		var p := at + Vector2(way.x, way.y * 0.55) * far * f * (0.6 + 0.4 * sin(i * 5.0)) - Vector2(0, sin(PI * minf(1.0, f * 1.15)) * (24.0 + 9.0 * sin(i * 3.0)))
		var r := 3.2 + sin(i * 4.0)
		var col := Color(0.72, 0.5, 0.2, 1.0 - f * f)
		for k in 3:
			var spoke := Vector2.from_angle(k * PI / 3.0 + f * 14.0 + i) * r
			draw_line(p - spoke, p + spoke, col, 1.8)
		draw_circle(p, r * 0.45, Color(0.2, 0.14, 0.08, 1.0 - f * f))


func _unit(u) -> void:
	if u.rocket:
		_rocket(u)
		return
	var p := to_screen(u.pos) - Vector2(0, lift(u))
	var i := direction(u.facing)
	var wings: Array = Art.UNITS.ashwings[i * 4 + int(main.sim.time * 9.0 + u.id * 1.7) % 4] if u.winged > main.sim.time else []
	# The back is on the far side when they face the front of the picture.
	var ahead: bool = i in [0, 1, 2]
	var pictures: Array = Art.UNITS[u.look]
	if u.gathers():
		i = i * 8 + (4 if u.cargo > 0 else 0) + (int(main.sim.time * (8.0 if u.kind != "witch" else 3.0)) % 4 if u.path_i < u.path.size() or u.kind == "witch" else 0)
	else:
		var now := frame(u)
		# Some take turns with several attacks. The next one shows as soon as it is wound up.
		var turn: int = posmod(u.rounds - (1 if now >= 9 else 0), u.build.kicks) if now >= 7 and u.build.get("kicks", 0) > 1 else 0
		if turn > 0:
			pictures = Art.UNITS["%s%d" % [u.look, turn + 1]]
			i = i * 4 + now - 7
		else:
			i = i * FRAMES + now
	if u.gathers() and u.cargo > 0:
		var w := 74.0 if u.kind != "witch" else 52.0
		draw_texture_rect_region(Art.sheet(0), Rect2(p - Vector2(w, w) * 0.5 - Vector2(0, 16), Vector2(w, w)), Art.SPRITES.glow[0], Color(1.0, 0.75, 0.25, 0.5))
	var art: Array = pictures[i]
	if u.build.get("scale", 1.0) != 1.0:
		art = [art[0], art[1], art[2] * u.build.scale, art[3]]
		_ring(u.pos, 0.42, Color(1, 0.82, 0.35, 0.9))
	if not wings.is_empty() and ahead:
		_draw_art(wings, p)
	# Under the water it is only a shape.
	var under: bool = u.stats.has("dives") and u.exposed <= main.sim.time
	_draw_art(art, p, Color(0.65, 0.9, 1.0, 0.72) if under else Color.WHITE)
	if not wings.is_empty() and not ahead:
		_draw_art(wings, p)
	if u.rallied > main.sim.time:
		_ring(u.pos, u.radius() + 0.16, Color(1, 0.82, 0.35, 0.9))
	if u.frenzied > main.sim.time:
		_ring(u.pos, u.radius() + 0.16, Color(1, 0.45, 0.12, 0.9))
	if u.raging > main.sim.time:
		_ring(u.pos, 0.42, Color(1, 0.25, 0.1, 0.8))
	var top := p - Vector2(0, TALL.get(u.kind, 41.0) * u.build.get("scale", 1.0) + 5.0)
	var frac: float = float(u.hp) / u.max_hp
	if u in main.selected or frac < 1.0:
		_bar(top, 20.0 + (u.radius() - 0.28) * 60.0, frac, _health_color(frac))
	if u.mark > 1:
		levels.append([top + Vector2(-9, -3), "II" if u.mark == 2 else "III", Color("ff8a78") if u.team != Data.PLAYER else Color("8fd4ff") if u.mark == 3 else Color.WHITE])
	if u.level > 0:
		levels.append([top + Vector2(-9, -3), str(u.level), Color("ff8a78") if u.team != Data.PLAYER else Color.GOLD if u.level >= 10 else Color.WHITE])


## Where a spell or arrow leaves the attacker, from its feet.
static func tip(e: Dictionary) -> Vector2:
	if e.get("tower", false):
		return Vector2(0, -74)
	var look: String = e.get("look", e.kind)
	return Art.TIPS[look][direction(e.facing) * FRAMES + 9] if Art.TIPS.has(look) else Vector2(0, -24)


## Where an attack arrives. Rockets are up in the air.
func goal(e: Dictionary) -> Vector2:
	return to_screen(e.to) - Vector2(0, 14 if not e.has("aloft") else lift(e.aloft))


## The jagged path of an Eldritch Blast. It flickers, but both layers must agree within a frame.
static func beam_points(e: Dictionary) -> PackedVector2Array:
	var to := to_screen(e.to) - Vector2(0, 14)
	var from := to_screen(e.from)
	from += tip(e)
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


func _tunnels(e: Dictionary) -> void:
	var f: float = e.t / e.dur
	# Holes in the ground with a rim of fresh earth, and clods that are thrown out.
	for i in 5:
		var hole: Vector2 = e.to + (Vector2.from_angle(i * TAU / 4.0 + 0.6) * e.r * 0.7 if i > 0 else Vector2.ZERO)
		var wide := minf(1.0, f * 8.0) * minf(1.0, (1.0 - f) * 4.0)
		_disc(hole, 0.95 * wide, Color(0.36, 0.26, 0.17, 1.0))
		var pts: Array = []
		for k in 14:
			pts.append(to_screen(hole + Vector2.from_angle(TAU * k / 14.0) * 0.5 * wide))
		if wide > 0.1:
			_poly(pts, Color("0b0805"))
		if f < 0.3:
			for k in 6:
				var way := Vector2.from_angle(k * 1.1 + i)
				draw_rect(Rect2(to_screen(hole + way * (0.4 + f * 5.0)) - Vector2(0, sin(PI * f / 0.3) * (18.0 + k * 3.0)), Vector2(3, 3)), Color("5b4630"))


func _effect(e: Dictionary) -> void:
	var f: float = e.t / e.dur
	var to := goal(e)
	match e.type:
		"eldritch":
			var pts := beam_points(e)
			draw_polyline(pts, Color(0.72, 1, 0.55, 1 - f), 3.0)
			draw_polyline(pts, Color(1, 1, 1, 1 - f), 1.2)
			_star(to, 9.0 * (1.0 - f * 0.5), Color(0.85, 1, 0.75, 1 - f))
		"bolt":
			var from := to_screen(e.from) - Vector2(0, 80 if e.tower else 14)
			var head := from.lerp(to, f)
			draw_line(head, head - (to - from).normalized() * 16, Color("d9c7a0"), 2.5)
		"arrow":
			var from := to_screen(e.from) + tip(e)
			var head := from.lerp(to, f)
			draw_line(head, head - (to - from).normalized() * 13, Color("d9c7a0"), 1.6)
		"bomb":
			# Up and over, then everything flies apart.
			var from := to_screen(e.from) + (Vector2(0, -74) if e.tower else tip(e))
			var fly := minf(1.0, f / 0.6)
			if fly < 1.0:
				var head := from.lerp(to + Vector2(0, 10), fly) - Vector2(0, sin(PI * fly) * 26.0)
				draw_circle(head, 3.6, Color("16171b"))
				draw_circle(head + Vector2(2, -4), 1.6, Color("ffd060"))
			else:
				var k := (f - 0.6) / 0.4
				_disc(e.to, 0.5 + 1.1 * k, Color(1, 0.55, 0.15, 0.7 * (1 - k)))
				for i in 8:
					var way := Vector2.from_angle(i * TAU / 8.0 + 0.3)
					draw_circle(to + Vector2(way.x, way.y * 0.6) * (6.0 + 20.0 * k) - Vector2(0, sin(PI * k) * 10.0), 2.4 * (1 - k) + 0.6, Color(0.2, 0.15, 0.1, 1 - k))
		"bullet":
			# A streak of light, a flash at the muzzle and dust where it lands.
			var from := to_screen(e.from) + tip(e)
			var head := from.lerp(to, minf(1.0, f * 1.6))
			var way := (to - from).normalized()
			if f < 0.62:
				draw_line(head - way * minf(26.0, from.distance_to(head)), head, Color(1, 0.86, 0.5, 0.9) * bright, 1.8)
				if f < 0.3:
					_star(from, 7.0 * (1.0 - f * 2.0), Color(1, 0.85, 0.45, 0.95) * bright)
			else:
				_star(to, 5.0 * (1.0 - f) + 1.5, Color(1, 0.8, 0.4, 2.0 - f * 2.0) * bright)
		"shell":
			var from := to_screen(e.from) + tip(e)
			var fly := minf(1.0, f / 0.55)
			if fly < 1.0:
				var head := from.lerp(to + Vector2(0, 8), fly)
				draw_line(head, head - (to - from).normalized() * 12.0, Color(1, 0.55, 0.2, 0.7) * bright, 3.0)
				draw_circle(head, 3.2, Color("1b1d22"))
			else:
				var k := (f - 0.55) / 0.45
				_disc(e.to, 0.4 + 1.3 * k, Color(1, 0.55, 0.15, 0.7 * (1 - k)))
				_cogs(to, k, 5, 24.0, 1)
		"torpedo":
			var from := to_screen(e.from)
			var run := minf(1.0, f / 0.7)
			if run < 1.0:
				var head := from.lerp(to + Vector2(0, 14), run)
				draw_line(from.lerp(head, maxf(0.0, 1.0 - 60.0 / maxf(1.0, from.distance_to(head)))), head, Color(0.85, 0.95, 1.0, 0.6), 3.0)
				draw_circle(head, 3.0, Color("1b1d22"))
			else:
				var k := (f - 0.7) / 0.3
				_disc(e.to, 0.3 + 1.0 * k, Color(0.82, 0.93, 1.0, 0.8 * (1 - k)))
		"launch":
			# Steam and sparks out of the back, and a flash in front.
			var back: Vector2 = to_screen(e.from) - Vector2(0, 16) - to_screen(e.facing) * 0.35
			var out: Vector2 = -to_screen(e.facing).normalized()
			for i in 16:
				var way := out.rotated(sin(i * 7.3) * 0.75) * (8.0 + 46.0 * sqrt(f)) * (0.35 + 0.65 * fmod(i * 0.37, 1.0))
				draw_circle(back + way - Vector2(0, f * 16.0), 3.0 + 10.0 * f, Color(0.9, 0.9, 0.92, 0.5 * (1.0 - f)))
			if f < 0.35:
				for i in 9:
					var way := out.rotated(sin(i * 4.1) * 0.6) * (14.0 + 110.0 * f + i * 2.0)
					draw_line(back + way * 0.8, back + way, Color(1, 0.7, 0.25, 1.0 - f * 2.8) * bright, 1.6)
				_star(to_screen(e.from + e.facing * 0.5) - Vector2(0, 26), 20.0 * (1.0 - f * 2.8), Color(1, 0.85, 0.5, 1.0 - f * 2.6) * bright)
		"impact":
			var ground := to_screen(e.to)
			_smoke(e.start, e.to, 1.0, 1.0 - f)
			_disc(e.to, e.r * minf(1.0, 0.4 + f * 3.0), Color(1, 0.55, 0.16, 0.85 * maxf(0.0, 1.0 - f * 1.6)) * bright)
			# A ring of dust that runs outward along the ground, and a column of smoke.
			for i in 20:
				var way := Vector2.from_angle(i * TAU / 20.0 + sin(i * 3.0) * 0.1)
				draw_circle(to_screen(e.to + way * e.r * (0.35 + 0.95 * sqrt(f))) - Vector2(0, 7.0 * f), 4.0 + 8.0 * f, Color(0.52, 0.45, 0.36, 0.42 * (1.0 - f)))
			for i in 9:
				draw_circle(ground + Vector2(sin(i * 2.3) * 9.0, -10.0 - i * 8.0 * sqrt(f)), (7.0 + i * 0.8) * (0.6 + 0.7 * f), Color(0.17, 0.15, 0.14, 0.55 * (1.0 - f)))
			if f < 0.3:
				_star(ground - Vector2(0, 12), 46.0 * (1.0 - f * 2.5), Color(1, 0.95, 0.75, 1.0 - f * 3.0) * bright)
			_cogs(ground - Vector2(0, 8), f, 9, 62.0, 3)
		"airburst":
			var at := to_screen(e.to) - Vector2(0, height(e.up, e.far))
			_smoke(e.start, e.dest, e.up, 1.0 - f)
			draw_circle(at, 8.0 + 26.0 * sqrt(f), Color(1, 0.6, 0.2, 0.75 * maxf(0.0, 1.0 - f * 2.0)) * bright)
			for i in 10:
				var way := Vector2.from_angle(i * TAU / 10.0) * (6.0 + 24.0 * sqrt(f))
				draw_circle(at + way + Vector2(0, f * 8.0), 5.0 + 5.0 * f, Color(0.3, 0.28, 0.27, 0.5 * (1.0 - f)))
			_cogs(at + Vector2(0, 46.0 * f * f), f, 7, 44.0, 5)
		"repulse":
			for k in 3:
				var out := clampf(f * 1.8 - k * 0.16, 0.0, 1.0)
				if out > 0.0:
					_ring(e.to, e.r * sqrt(out), Color(0.55, 0.85, 1, 1.0 - out) * bright)
			_disc(e.to, e.r * minf(1.0, f * 2.5), Color(0.2, 0.6, 1, 0.5 * (1.0 - f)) * bright)
			for i in 12:
				var way := Vector2.from_angle(i * TAU / 12.0)
				draw_line(to_screen(e.to + way * e.r * sqrt(f) * 0.75), to_screen(e.to + way * e.r * sqrt(f)), Color(0.8, 0.95, 1, 1.0 - f) * bright, 2.0)
		"arrival":
			_ring(e.to, 0.4 + 1.4 * f, Color(0.55, 0.85, 1, 1.0 - f) * bright)
		"shot":
			var from := to_screen(e.from) + tip(e)
			var head := from.lerp(to, f)
			var col := tint(e)
			draw_line(head, head - (to - from) * minf(f, 0.25), Color(col, 0.7), 3.0)
			draw_circle(head, 2.6, col.lightened(0.6))
		"lightning":
			_bolt_down(to, Color(0.75, 0.88, 1, 1 - f))
		"roots":
			# Thorny vines around everyone caught.
			_vines(e.to, e.r, minf(1.0, (1.0 - f) * 4.0), minf(1.0, f * 14.0))
		"stun":
			if e.has("unit"):
				if not e.unit.alive or (e.sleep and e.unit.asleep <= 0.0):
					return
				to = to_screen(e.unit.pos) - Vector2(0, 14)
				if e.sleep:
					_label(to - Vector2(-8, 26 + fmod(e.t, 1.0) * 8), "z", Color("c9b8ff"), 1.0 - fmod(e.t, 1.0), 14)
					return
			for i in 3:
				_star(to - Vector2(0, 24) + Vector2(cos(e.t * 6.0 + i * TAU / 3.0) * 9.0, sin(e.t * 6.0 + i * TAU / 3.0) * 4.0), 3.5, Color(1, 0.9, 0.4, 1 - f * f))
		"smite":
			draw_line(to + Vector2(0, 12), to - Vector2(0, 70), Color(1, 0.93, 0.65, 1 - f), 5.0 * (1 - f) + 1.0)
		"inspire":
			_label(to - Vector2(0, 24 + f * 14), "+d6", Color("e39bff"), 1 - f, 12)
		"heal":
			_label(to - Vector2(0, 18 + f * 18), e.text, Color("8dff9a"), 1 - f, 13)
		"melee":
			var a := (to - to_screen(e.from)).angle()
			draw_arc(to, 9, a - 1.2 + f, a + 1.2 + f, 8, Color(tint(e), 1 - f), 2.5)
		"beam":
			var pts := beam_points(e)
			draw_polyline(pts, Color(tint(e), 1 - f), 3.0)
			draw_polyline(pts, Color(1, 1, 1, 1 - f), 1.2)
			_star(to, 8.0 * (1.0 - f * 0.5), Color(tint(e).lightened(0.4), 1 - f))
		"flash":
			_disc(e.to, e.r * minf(1.0, 0.3 + f * 2.0), Color(tint(e), 0.4 * (1 - f)))
		"burst":
			_disc(e.to, e.r * minf(1.0, f * 2.0), Color(tint(e), 0.35 * (1 - f)))
			_ring(e.to, e.r * minf(1.0, f * 2.0), Color(tint(e).lightened(0.4), 1 - f))
		"dawn":
			# Light falls from the sky and spreads.
			_disc(e.to, e.r * minf(1.0, f * 4.0), Color(1, 0.85, 0.45, 0.55 * (1 - f)))
			_ring(e.to, e.r * minf(1.0, f * 4.0), Color(1, 0.95, 0.7, 1 - f))
			for k in 9:
				var foot := to_screen(e.to + Vector2.from_angle(k * 2.4) * e.r * sqrt(k / 9.0))
				var wide := 11.0 * (1 - f)
				draw_primitive(PackedVector2Array([foot - Vector2(wide, 0), foot + Vector2(wide, 0), foot + Vector2(wide * 0.6, -230), foot - Vector2(wide * 0.6, 230)]),
					PackedColorArray([Color(1, 0.9, 0.55, 0.5 * (1 - f)), Color(1, 0.9, 0.55, 0.5 * (1 - f)), Color(1, 0.9, 0.55, 0), Color(1, 0.9, 0.55, 0)]), PackedVector2Array())
		"blast":
			_disc(e.to, e.r * minf(1.0, 0.4 + f * 2.0), Color(tint(e), 0.75 * (1 - f)))
			_ring(e.to, e.r * minf(1.0, 0.4 + f * 2.0), Color(tint(e).lightened(0.3), 0.6 * (1 - f)))
			match e.falls:
				"lightning":
					_bolt_down(to, Color(tint(e), 1 - f))
				"meteors", "arrows":
					for i in 8 if e.falls == "meteors" else 14:
						var p: Vector2 = to_screen(e.to + Vector2.from_angle(i * 2.4) * e.r * sqrt((i + 0.5) / 14.0))
						var drop := maxf(0.0, 1.0 - f * 3.0 + i * 0.05) * 190.0
						if drop > 0.0:
							var size := 5.0 if e.falls == "meteors" else 1.4
							draw_line(p - Vector2(-drop * 0.4, drop), p - Vector2(-drop * 0.4, drop) + Vector2(16, -40), Color(tint(e), 0.8), size)
							draw_circle(p - Vector2(-drop * 0.4, drop), size, tint(e).lightened(0.6))
		"blink":
			# Smoke where the unit was, and where it is now.
			for end in [e.from, e.to]:
				for i in 7:
					var way := Vector2.from_angle(i * TAU / 7.0) * (4.0 + 15.0 * f)
					draw_circle(to_screen(end) - Vector2(0, 14.0 + 10.0 * f + 5.0 * sin(i * 3.0)) + Vector2(way.x, way.y * 0.7), 7.0 * (1.0 - f) + 1.0, Color(0.2, 0.1, 0.28, 0.75 * (1.0 - f)))
		"leap":
			# A streak that hops through the air.
			var a := to_screen(e.from) - Vector2(0, 16)
			var pts := PackedVector2Array()
			for i in 9:
				pts.append(a.lerp(to, i / 8.0) - Vector2(0, sin(PI * i / 8.0) * 26.0))
			draw_polyline(pts, Color(1, 1, 1, 0.55 * (1 - f)), 5.0 * (1 - f) + 1.0)
		"sweep":
			_slash(e.from, e.from.distance_to(e.to), e.facing.angle() - 1.0, 2.0 * minf(1.0, f * 3.0), Color(tint(e), 1 - f))
		"spin":
			for i in 2:
				_slash(e.to, e.r * (0.75 + 0.25 * f), f * 9.0 + PI * i, 2.2, Color(tint(e), 1 - f))
		"slam":
			_disc(e.to, e.r * minf(1.0, 0.3 + f * 2.5), Color(0.62, 0.5, 0.36, 0.6 * (1 - f)))
			# Short jagged cracks, thinner further out, and stones thrown up.
			for i in 13:
				var way := Vector2.from_angle(i * TAU / 13.0 + 0.25 * sin(i * 5.0))
				var out: float = e.r * minf(1.0, f * 4.0) * (0.55 + 0.2 * sin(i * 3.0))
				var bend := 0.22 if i % 2 == 0 else -0.22
				var a := to_screen(e.to + way * out * 0.35)
				var b := to_screen(e.to + way.rotated(bend) * out * 0.65)
				draw_line(a, b, Color(0.08, 0.05, 0.03, 0.6 * (1 - f)), 2.2)
				draw_line(b, to_screen(e.to + way * out), Color(0.08, 0.05, 0.03, 0.5 * (1 - f)), 1.1)
				var stone := to_screen(e.to + way * e.r * (0.3 + 0.7 * f)) - Vector2(0, sin(PI * f) * (22.0 + 9.0 * sin(i * 7.0)))
				draw_rect(Rect2(stone, Vector2(3, 3)), Color(0.45, 0.38, 0.3, 1 - f))
		"knives":
			for i in 7:
				var way: Vector2 = e.facing.rotated((i - 3) * 0.17) * e.from.distance_to(e.to)
				var head := to_screen(e.from + way * minf(1.0, f * 2.5)) - Vector2(0, 16)
				draw_line(head, head - (to_screen(way)).normalized() * 9.0, Color(tint(e).lightened(0.3), 1 - f), 2.2)
		"cone":
			var along: Vector2 = e.to - e.from
			var reach: Vector2 = along * minf(1.0, f * 2.5)
			if e.kind == "dragon":
				return  # its breath is all light; see glow.gd
			_poly([to_screen(e.from), to_screen(e.from + reach + reach.orthogonal() * 0.6), to_screen(e.from + reach * 1.1), to_screen(e.from + reach - reach.orthogonal() * 0.6)], Color(tint(e), 0.5 * (1 - f)) if f > 0.02 else Color.TRANSPARENT)
		"line":
			var a: Vector2 = to_screen(e.from) + tip(e)
			draw_line(a, to, Color(tint(e), 1 - f), 7.0 * (1 - f) + 2.0)
			draw_line(a, to, Color(1, 1, 1, 1 - f), 2.0)
		"number":
			_label(to - Vector2(0, 14 + f * 18), e.text, Color.WHITE, 1 - f, 12)
		"gold":
			_label(to - Vector2(0, 40 + f * 20), e.text, Color.GOLD, 1 - f, 15)
		"levelup":
			_label(to - Vector2(0, 24 + f * 20), e.get("text", "LEVEL UP"), Color.GOLD, 1 - f, 13)
			draw_arc(to, 8 + f * 22, 0, TAU, 20, Color(1, 0.85, 0.3, 1 - f), 2)
		"death":
			draw_circle(to + Vector2(0, 10), 5 + f * 8, Color(0.4, 0.05, 0.05, 0.6 * (1 - f)))
		"boom":
			draw_circle(to, 20 + f * 60, Color(1, 0.55, 0.15, 0.7 * (1 - f)))
			draw_circle(to, 10 + f * 35, Color(1, 0.9, 0.5, 1 - f))


## Part of a circle on the ground, thin at the start and thick at the leading edge, like the trail of a blade.
func _slash(cell: Vector2, r: float, start: float, sweep: float, col: Color) -> void:
	if sweep < 0.05:
		return
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var fade := PackedColorArray()
	for i in 13:
		fade.append(Color(col, col.a * 0.75 * i / 12.0))
		var way := Vector2.from_angle(start + sweep * i / 12.0)
		outer.append(to_screen(cell + way * r) - Vector2(0, 12))
		inner.append(to_screen(cell + way * r * (1.0 - 0.32 * i / 12.0 - 0.02)) - Vector2(0, 12))
	inner.reverse()
	outer.append_array(inner)
	var back := fade.duplicate()
	back.reverse()
	fade.append_array(back)
	draw_polygon(outer, fade)


func tint(e: Dictionary) -> Color:
	return Skills.COLORS[e.col] if e.get("col", "") != "" else (Glow.SPELLS.get(e.kind, Color.WHITE) if e.type == "shot" else Color.WHITE)


func _disc(cell: Vector2, r: float, col: Color) -> void:
	if r < 0.05:
		return
	var pts := PackedVector2Array()
	for i in 20:
		pts.append(to_screen(cell + Vector2.from_angle(TAU * i / 20.0) * r))
	pts.append(pts[0])
	# Bright in the middle and soft at the rim.
	var mid := to_screen(cell)
	var rim := Color(col, col.a * 0.12)
	for i in 20:
		draw_primitive(PackedVector2Array([mid, pts[i], pts[i + 1]]), PackedColorArray([col, rim, rim]), PackedVector2Array())


func _bolt_down(to: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var off := float(absi(hash(Vector3i(Engine.get_process_frames() >> 1, i, int(to.x)))) % 100) / 5.0 - 10.0
		pts.append(to + Vector2(0.0 if i == 8 else off, 12 - (8 - i) * 34))
	draw_polyline(pts, col, 3.5)
	draw_polyline(pts, Color(1, 1, 1, col.a), 1.4)


## Thorny vines around everyone caught.
func _vines(at: Vector2, r: float, fade: float, grown: float) -> void:
	for i in 26:
		var a := i * 2.4
		var root: Vector2 = to_screen(at + Vector2.from_angle(a) * r * sqrt((i + 0.5) / 26.0))
		var tall := (9.0 + i * 7 % 8) * grown
		var curl := cos(a) * 7.0
		var pts := PackedVector2Array()
		for k in 7:
			var h := k / 6.0
			pts.append(root + Vector2(curl * sin(h * 4.2), -tall * sin(h * 2.2)))
		draw_polyline(pts, Color(0.1, 0.13, 0.04, fade), 3.4)
		draw_polyline(pts, Color(0.27, 0.36, 0.12, fade), 1.8)


## A lasting spell on the ground. Its motes rise, so it reads as alive.
func _zone(z: Dictionary) -> void:
	var s: Dictionary = z.skill
	var col: Color = Skills.COLORS[s.col]
	var age: float = main.sim.time - z.from
	var fade: float = minf(1.0, minf(age * 4.0, (z.until - main.sim.time) * 2.0))
	if s.shape == "spirit":
		var p := to_screen(z.pos) - Vector2(0, 26 + sin(age * 4.0) * 4.0)
		var swing := sin(age * 7.0) * 0.7
		draw_line(p + Vector2(0, 7).rotated(swing), p + Vector2(0, -24).rotated(swing), Color(col, fade), 6.0)
		draw_line(p + Vector2(0, 7).rotated(swing), p + Vector2(0, -24).rotated(swing), Color(col.lightened(0.7), fade), 2.5)
		draw_line(p + Vector2(-7, 0).rotated(swing), p + Vector2(7, 0).rotated(swing), Color(col.lightened(0.4), fade), 3.0)
		return
	_disc(z.pos, s.r, Color(col, 0.35 * fade))
	_ring(z.pos, s.r, Color(col, 0.5 * fade))
	if s.col == "wild":
		_vines(z.pos, s.r, fade, minf(1.0, age * 3.0))
		return
	for i in 18:
		var a := i * 2.4 + age * 0.5
		var rise := fmod(age * 0.8 + i * 0.37, 1.0)
		var p: Vector2 = to_screen(z.pos + Vector2.from_angle(a) * s.r * sqrt((i + 0.5) / 18.0)) - Vector2(0, rise * 22.0)
		draw_circle(p, 2.6 * (1.0 - rise) + 0.6, Color(col.lightened(0.3), fade * (1.0 - rise)))


func _label(p: Vector2, text: String, col: Color, alpha: float, size: int) -> void:
	p.x -= 40
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, 80, size, 4, Color(0, 0, 0, alpha))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, 80, size, Color(col, alpha))
