extends Control
## Diamond minimap. Click or drag to move the camera.

const View = preload("res://scripts/view.gd")
var main


func _to_map(cell: Vector2) -> Vector2:
	var n: float = main.sim.SIZE
	return Vector2((cell.x - cell.y) / n * 0.5 + 0.5, (cell.x + cell.y) / n * 0.5) * size


func _to_cell(p: Vector2) -> Vector2:
	var n: float = main.sim.SIZE
	var u := (p.x / size.x - 0.5) * 2.0 * n
	var v := p.y / size.y * 2.0 * n
	return Vector2(v + u, v - u) * 0.5


func _process(_delta: float) -> void:
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		main.look_at_cell(_to_cell(event.position))


func _draw() -> void:
	var sim = main.sim
	var n: float = sim.SIZE
	draw_colored_polygon(PackedVector2Array([_to_map(Vector2.ZERO), _to_map(Vector2(n, 0)), _to_map(Vector2(n, n)), _to_map(Vector2(0, n))]), Color("2c3d33"))
	for c in sim.blocked:
		draw_circle(_to_map(Vector2(c)), 1.8, Color("1d5d85") if sim.blocked[c] == "water" else Color("6d7182"))
	for c in sim.ore:
		draw_circle(_to_map(Vector2(c)), 1.5, Color("d9a92e"))
	for b in sim.buildings:
		draw_circle(_to_map(b.pos), 2.0 + b.size, View.TEAM[b.team].lightened(0.2))
	for u in sim.units:
		if u.inside == null:
			draw_circle(_to_map(u.pos), 1.7, View.TEAM[u.team].lightened(0.45))
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var area := get_viewport_rect().size - Vector2(main.hud.wide, 0)
	var pts := PackedVector2Array()
	for c in [Vector2.ZERO, Vector2(area.x, 0), area, Vector2(0, area.y), Vector2.ZERO]:
		pts.append(_to_map(View.to_cell(main.camera.get_canvas_transform().affine_inverse() * c)).clamp(Vector2.ZERO, size))
	draw_polyline(pts, Color.WHITE, 1.0)
