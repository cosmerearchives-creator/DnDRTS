extends Polygon2D
## The terrain: one big diamond. A small map picture says what each cell is made of (red dead land,
## green snow, blue bare earth, alpha water) and the shader blends the rendered grounds by it.

const View = preload("res://scripts/view.gd")
const SHADER := "
shader_type canvas_item;
uniform sampler2D cells : filter_linear;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D forest : repeat_enable, filter_linear_mipmap;
uniform sampler2D dead : repeat_enable, filter_linear_mipmap;
uniform sampler2D snow : repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt : repeat_enable, filter_linear_mipmap;
uniform sampler2D heat : filter_linear;
uniform float map_size;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 cell = vec2(at.y / 32.0 + at.x / 64.0, at.y / 32.0 - at.x / 64.0);
	vec2 flat_at = at * vec2(1.0, 2.0);
	float fine = texture(grain, flat_at / 260.0).r - 0.5;
	float broad = texture(grain, flat_at / 1500.0).r - 0.5;
	vec4 made = texture(cells, cell / map_size);
	vec2 uv = at / vec2(768.0, 384.0);
	vec3 col = texture(forest, uv).rgb;
	col = mix(col, texture(dead, uv).rgb, smoothstep(0.38, 0.62, made.r + fine * 0.6 + broad * 0.3));
	col = mix(col, texture(snow, uv).rgb, smoothstep(0.42, 0.58, made.g + fine * 0.7 + broad * 0.3));
	col = mix(col, texture(dirt, uv).rgb, smoothstep(0.42, 0.66, made.b + fine * 0.7 + broad * 0.5));
	col *= 1.0 + broad * mix(0.7, 0.28, made.g);
	float wet = made.a + fine * 0.3 + broad * 0.2;
	col = mix(col, texture(dirt, uv).rgb * 0.62, smoothstep(0.22, 0.42, wet) * (1.0 - made.g * 0.6));
	float wave = texture(grain, flat_at / 330.0 + vec2(TIME * 0.011, TIME * 0.006)).r + texture(grain, flat_at / 210.0 - vec2(TIME * 0.008, TIME * 0.012)).r - 1.0;
	vec3 water = mix(vec3(0.16, 0.215, 0.205), vec3(0.075, 0.13, 0.155), smoothstep(0.5, 0.95, wet));
	water = mix(water, vec3(0.20, 0.27, 0.33), made.g * 0.7);
	water += vec3(0.20, 0.21, 0.19) * smoothstep(0.16, 0.42, wave) * 0.55;
	col = mix(col, water, smoothstep(0.47, 0.52, wet));
	// Lava: a charred rim, then a dark crust that drifts over the glow.
	float hot = texture(heat, cell / map_size).r + fine * 0.35 + broad * 0.15;
	col *= 1.0 - 0.75 * smoothstep(0.12, 0.42, hot);
	float crust = texture(grain, flat_at / 190.0 + vec2(TIME * 0.006, -TIME * 0.004)).r + texture(grain, flat_at / 120.0 - vec2(TIME * 0.005, TIME * 0.007)).r - 1.0;
	vec3 melt = mix(vec3(1.0, 0.72, 0.22), vec3(0.86, 0.2, 0.03), smoothstep(0.0, 0.14, abs(crust)));
	melt = mix(melt, vec3(0.16, 0.05, 0.04), smoothstep(0.1, 0.3, abs(crust)));
	col = mix(col, melt * (1.1 + 0.15 * sin(TIME * 1.3 + broad * 9.0)), smoothstep(0.42, 0.5, hot));
	COLOR = vec4(col, 1.0);
}
"

var sim
var cells: Image
var picture: ImageTexture
var trodden := {}  # building ids whose plot has been worn bare


func setup(new_sim) -> void:
	sim = new_sim
	var n: int = sim.SIZE
	cells = Image.create(n, n, false, Image.FORMAT_RGBA8)
	var heat := Image.create(n, n, false, Image.FORMAT_R8)
	var patches := FastNoiseLite.new()
	patches.seed = 5
	patches.frequency = 0.05
	for y in n:
		for x in n:
			var c := Vector2i(x, y)
			var land: Vector2 = sim.land(Vector2(c) + Vector2(0.5, 0.5))
			var bare := smoothstep(0.25, 0.5, patches.get_noise_2d(x, y)) * (0.75 if land.y < 0.5 else 0.5)
			var type: String = sim.blocked.get(c, "")
			if type == "lava":
				heat.set_pixel(x, y, Color.WHITE)
			if type == "rock" or sim.ore.has(c):
				bare = 0.8
			cells.set_pixel(x, y, Color(land.x, land.y, bare, 1.0 if type == "water" else 0.0))
	picture = ImageTexture.create_from_image(cells)
	_process(0.0)
	polygon = PackedVector2Array([View.to_screen(Vector2.ZERO), View.to_screen(Vector2(n, 0)), View.to_screen(Vector2(n, n)), View.to_screen(Vector2(0, n))])
	var noise := FastNoiseLite.new()
	noise.frequency = 0.035
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.65
	var image := noise.get_seamless_image(256, 256)
	image.generate_mipmaps()
	var shader := Shader.new()
	shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("cells", picture)
	mat.set_shader_parameter("grain", ImageTexture.create_from_image(image))
	mat.set_shader_parameter("map_size", float(n))
	mat.set_shader_parameter("heat", ImageTexture.create_from_image(heat))
	for kind in ["forest", "dead", "snow", "dirt"]:
		mat.set_shader_parameter(kind, load("res://art/ground_%s.png" % kind))
	material = mat


## Feet and wheels wear the ground bare around every building.
func _process(_delta: float) -> void:
	var changed := false
	for b in sim.buildings:
		if trodden.has(b.id):
			continue
		trodden[b.id] = true
		changed = true
		for y in range(-2, b.size + 2):
			for x in range(-2, b.size + 2):
				var c: Vector2i = b.cell + Vector2i(x, y)
				if c.x < 0 or c.y < 0 or c.x >= sim.SIZE or c.y >= sim.SIZE:
					continue
				var edge := maxi(maxi(-x, x - b.size + 1), maxi(-y, y - b.size + 1))
				var col := cells.get_pixelv(c)
				col.b = maxf(col.b, [1.0, 0.85, 0.45][clampi(edge, 0, 2)])
				cells.set_pixelv(c, col)
	if changed:
		picture.update(cells)
