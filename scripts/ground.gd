extends MeshInstance2D
## The terrain: one static mesh coloured per corner. The shader adds grain and draws the shoreline.

const View = preload("res://scripts/view.gd")
const SHADER := "
shader_type canvas_item;
varying vec4 ground;  // rgb = land colour, a = how much water is nearby
varying vec2 at;

void vertex() {
	ground = COLOR;
	at = VERTEX * vec2(1.0, 2.0);
}

void fragment() {
	float fine = texture(TEXTURE, at / 230.0).r;
	float broad = texture(TEXTURE, at / 1100.0).r;
	float wet = ground.a + (fine - 0.5) * 0.12 + (broad - 0.5) * 0.35;
	vec3 land = ground.rgb * (0.62 + fine * 0.52 + broad * 0.24);
	land = mix(land, vec3(0.34, 0.29, 0.24) * (0.7 + fine * 0.5), smoothstep(0.22, 0.4, wet));
	float wave = texture(TEXTURE, at / 420.0 + vec2(TIME * 0.012, TIME * 0.007)).r;
	vec3 water = mix(vec3(0.12, 0.33, 0.45), vec3(0.05, 0.16, 0.28), smoothstep(0.5, 0.95, wet));
	water += vec3(0.10, 0.20, 0.26) * smoothstep(0.6, 0.8, wave);
	COLOR = vec4(mix(land, water, smoothstep(0.48, 0.52, wet)), 1.0);
}
"

var verts := PackedVector2Array()
var colors := PackedColorArray()


func setup(sim) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.07
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# Colours at every half cell, blended across the mesh so no tile edges show.
	var n: int = sim.SIZE * 2 + 1
	var grid := PackedColorArray()
	grid.resize(n * n)
	for y in n:
		for x in n:
			var p := Vector2(x, y) * 0.5
			var dirt := smoothstep(0.05, 0.3, noise.get_noise_2dv(p) + 0.12)
			var rock := 0.0
			var water := 0.0
			for o in [Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(-0.4, 0.4), Vector2(0.4, 0.4)]:
				var type: String = sim.blocked.get(Vector2i((p + o).floor()), "")
				rock += 0.25 if type == "rock" else 0.0
				water += 0.25 if type == "water" else 0.0
			var col := Color("35493c").lerp(Color("584d43"), dirt).lerp(Color("41424c"), rock * 0.8)
			grid[y * n + x] = Color(col, water)
	for y in n - 1:
		for x in n - 1:
			var i := y * n + x
			var a := View.to_screen(Vector2(x, y) * 0.5)
			var b := View.to_screen(Vector2(x + 1, y) * 0.5)
			var c := View.to_screen(Vector2(x + 1, y + 1) * 0.5)
			var d := View.to_screen(Vector2(x, y + 1) * 0.5)
			verts.append_array([a, b, c, a, c, d])
			colors.append_array([grid[i], grid[i + 1], grid[i + n + 1], grid[i], grid[i + n + 1], grid[i + n]])
	for i in 5000:
		var cell: Vector2 = Vector2(rng.randf(), rng.randf()) * sim.SIZE
		var col: Color = grid[roundi(cell.y * 2) * n + roundi(cell.x * 2)]
		if sim.blocked.has(Vector2i(cell)) or col.a > 0.0:
			continue
		var p := View.to_screen(cell)
		var blade := Color(col.lightened(0.22) if rng.randf() < 0.5 else col.darkened(0.35), 0.0)
		for lean in [-3.0, 0.0, 3.0]:
			verts.append_array([p + Vector2(lean * 0.4 - 0.7, 0), p + Vector2(lean * 0.4 + 0.7, 0), p + Vector2(lean, -rng.randf_range(4, 7))])
			colors.append_array([blade, blade, blade])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = m
	var grain := FastNoiseLite.new()
	grain.frequency = 0.035
	grain.fractal_octaves = 5
	grain.fractal_gain = 0.65
	var image := grain.get_seamless_image(256, 256)
	image.generate_mipmaps()
	texture = ImageTexture.create_from_image(image)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var shader := Shader.new()
	shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	material = mat
