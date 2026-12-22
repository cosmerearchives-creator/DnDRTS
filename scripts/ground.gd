extends MeshInstance2D
## The terrain, baked once into a single mesh so it costs almost nothing to draw.

const View = preload("res://scripts/view.gd")

var verts := PackedVector2Array()
var colors := PackedColorArray()


func setup(sim) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.07
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for y in sim.SIZE:
		for x in sim.SIZE:
			var c := Vector2i(x, y)
			var type: String = sim.blocked.get(c, "")
			var n := noise.get_noise_2d(x, y)
			var col := Color("4f6b3a").lerp(Color("7a7146"), clampf(n * 1.6 + 0.35, 0.0, 1.0))
			if type == "water":
				col = Color("2f5f7d")
			elif type == "rock":
				col = Color("5c574e")
			col = col.lightened(rng.randf() * 0.05)
			_quad(Vector2(x, y), Vector2(x + 1, y), Vector2(x + 1, y + 1), Vector2(x, y + 1), col)
			if type == "":
				for i in 3:
					var p := View.to_screen(Vector2(x + rng.randf(), y + rng.randf()))
					_tri(p, p + Vector2(3, 0), p + Vector2(1.5, -rng.randf_range(2, 5)), col.darkened(0.18))
			elif type == "water" and rng.randf() < 0.4:
				var p := View.to_screen(Vector2(x + 0.5, y + 0.5))
				_tri(p, p + Vector2(14, 0), p + Vector2(7, -2), col.lightened(0.2))
	# Rocks stand up from the ground, drawn back to front.
	for c in sim.blocked:
		if sim.blocked[c] != "rock":
			continue
		var base := View.to_screen(Vector2(c) + Vector2(0.5, 0.5))
		var h := rng.randf_range(18, 40)
		var top := base + Vector2(rng.randf_range(-6, 6), -h)
		var grey := Color("7d766a").lightened(rng.randf() * 0.12)
		_tri(base + Vector2(-30, 0), base + Vector2(0, 15), top, grey)
		_tri(base + Vector2(0, 15), base + Vector2(30, 0), top, grey.darkened(0.35))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = m


func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	verts.append_array([a, b, c])
	colors.append_array([col, col, col])


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	_tri(View.to_screen(a), View.to_screen(b), View.to_screen(c), col)
	_tri(View.to_screen(a), View.to_screen(c), View.to_screen(d), col)
