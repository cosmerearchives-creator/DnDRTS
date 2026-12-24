extends Control
## Diamond minimap. Click or drag to move the camera.

const View = preload("res://scripts/view.gd")
var main
var land: Image
var shown: ImageTexture
var refresh := 0.0
var version := -1


func _to_map(cell: Vector2) -> Vector2:
	var n: float = main.sim.SIZE
	return Vector2((cell.x - cell.y) / n * 0.5 + 0.5, (cell.x + cell.y) / n * 0.5) * size


func _to_cell(p: Vector2) -> Vector2:
	var n: float = main.sim.SIZE
	var u := (p.x / size.x - 0.5) * 2.0 * n
	var v := p.y / size.y * 2.0 * n
	return Vector2(v + u, v - u) * 0.5


## The land, water and gold as a small picture, redone every so often as gold is mined.
func _paint() -> void:
	var sim = main.sim
	if shown == null:
		land = Image.create(sim.SIZE, sim.SIZE, false, Image.FORMAT_RGB8)
		for y in sim.SIZE:
			for x in sim.SIZE:
				var l: Vector2 = sim.land(Vector2(x, y))
				var col := Color("36432a").lerp(Color("3d3733"), l.x).lerp(Color("a9b6c6"), l.y)
				match sim.blocked.get(Vector2i(x, y), ""):
					"water": col = Color("1d5d85")
					"tree": col = col.darkened(0.35)
					"rock": col = Color("77777c")
					"lava": col = Color("e0561c")
				land.set_pixel(x, y, col)
	var full: Image = land.duplicate()
	for c in sim.ore:
		full.set_pixelv(c, Color("e6b32e"))
	# Black where you have not been, violet where a gloom tower hides it, dim where the night does.
	var all := Rect2i(0, 0, sim.SIZE, sim.SIZE)
	var now := Image.create(sim.SIZE, sim.SIZE, false, Image.FORMAT_RGB8)
	var dark: Image = now.duplicate()
	dark.fill(Color("2a1840"))
	now.blit_rect_mask(dark, sim.sight.found, all, Vector2i.ZERO)
	if sim.sight.night:
		var dim: Image = full.duplicate()
		dim.adjust_bcs(0.4, 1.0, 0.8)
		now.blit_rect_mask(dim, sim.sight.known, all, Vector2i.ZERO)
	now.blit_rect_mask(full, sim.sight.shown, all, Vector2i.ZERO)
	if shown == null:
		shown = ImageTexture.create_from_image(now)
	else:
		shown.update(now)


## Starts over, for another map.
func forget() -> void:
	shown = null
	version = -1
	refresh = 0.0


func _process(delta: float) -> void:
	refresh -= delta
	if refresh <= 0.0 or (refresh < 1.5 and version != main.sim.sight.version):
		refresh = 2.0
		version = main.sim.sight.version
		_paint()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if main.hud.map_state() == "" and (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (main.hud.map_state() == "" and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		main.look_at_cell(_to_cell(event.position))


func _draw() -> void:
	var sim = main.sim
	var why: String = main.hud.map_state()
	if why != "":
		draw_rect(Rect2(Vector2.ZERO, size), Color("15171c"))
		draw_multiline_string(ThemeDB.fallback_font, Vector2(0, size.y * 0.5 - 6), why, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, -1, Color("8b909b"))
		return
	var n: float = sim.SIZE
	if shown != null:
		draw_colored_polygon(PackedVector2Array([_to_map(Vector2.ZERO), _to_map(Vector2(n, 0)), _to_map(Vector2(n, n)), _to_map(Vector2(0, n))]),
			Color.WHITE, PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]), shown)
	for b in sim.buildings:
		if not main.view.sees(b):
			continue
		draw_circle(_to_map(b.pos), 1.5 + b.size, View.TEAM[b.team].lightened(0.2))
	for u in sim.units:
		if u.inside == null and not (u.team != main.Data.PLAYER and u.hidden):
			draw_circle(_to_map(u.pos), 3.2 if u.stats.has("boss") else 1.7, View.TEAM[u.team].lightened(0.45))
	for l in sim.lights:
		if l.seen[main.Data.PLAYER]:
			draw_circle(_to_map(l.pos), 1.8, main.view.Maps.LIGHTS[l.kind].colour)
	for e in sim.sight.echoes:
		draw_arc(_to_map(e.pos), 2.5, 0, TAU, 8, Color(0.6, 1, 0.9, 1.0 - (sim.time - e.time) / sim.sight.PULSE), 1.0)
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var area := get_viewport_rect().size - Vector2(main.hud.wide, 0)
	var pts := PackedVector2Array()
	for c in [Vector2.ZERO, Vector2(area.x, 0), area, Vector2(0, area.y), Vector2.ZERO]:
		pts.append(_to_map(View.to_cell(main.camera.get_canvas_transform().affine_inverse() * c)).clamp(Vector2.ZERO, size))
	draw_polyline(pts, Color.WHITE, 1.0)
