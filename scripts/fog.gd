extends Polygon2D
## Covers what you have not found in black, what a gloom tower hides in violet smoke, and at night whatever is far from
## your people in a blue dark that still shows the land. See sight.gd.

const SHADER := "
shader_type canvas_item;
uniform sampler2D before : filter_linear;
uniform sampler2D after : filter_linear;
uniform sampler2D found : filter_linear;
uniform sampler2D known : filter_linear;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float blend;
uniform float map_size;
uniform vec4 night : source_color;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 cell = vec2(at.y / 32.0 + at.x / 64.0, at.y / 32.0 - at.x / 64.0) / map_size;
	vec2 flat_at = at * vec2(1.0, 2.0);
	float smoke = texture(grain, flat_at / 700.0 + vec2(TIME * 0.012, TIME * 0.007)).r;
	float wisps = texture(grain, flat_at / 420.0 - vec2(TIME * 0.009, TIME * 0.015)).r;
	float seen = mix(texture(before, cell).a, texture(after, cell).a, blend);
	float dark = 1.0 - smoothstep(0.3, 0.8, seen + (smoke - 0.5) * 0.4);
	float been = smoothstep(0.3, 0.8, texture(found, cell).a);
	float clear = smoothstep(0.3, 0.8, texture(known, cell).a);
	vec3 gloom = mix(vec3(0.035, 0.02, 0.06), vec3(0.17, 0.09, 0.27), smoothstep(0.85, 1.35, smoke + wisps));
	vec4 hidden = mix(vec4(gloom, 0.95), vec4(0.012, 0.02, 0.055, 0.66), clear);
	COLOR = mix(vec4(night.rgb, 1.0), hidden, been);
	COLOR.a *= dark;
}
"
const FADE := 0.2      # the time between two looks around, so the edge glides
const TURN := 2.5      # the same when night falls or day breaks

var sim
var version := -1
var age := 0.0
var last: Image
var before: ImageTexture
var after: ImageTexture
var found: ImageTexture
var known: ImageTexture
var night := false
var fade := FADE


func setup(new_sim, corner: Callable) -> void:
	sim = new_sim
	var n: float = sim.SIZE
	var out := 10.0  # tall trees on the far edge stick out over the map
	polygon = PackedVector2Array([corner.call(Vector2(-out, -out)), corner.call(Vector2(n + out, -out)), corner.call(Vector2(n + out, n + out)), corner.call(Vector2(-out, n + out))])
	last = sim.sight.shown.duplicate()
	before = ImageTexture.create_from_image(last)
	after = ImageTexture.create_from_image(last)
	found = ImageTexture.create_from_image(sim.sight.found)
	known = ImageTexture.create_from_image(sim.sight.known)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var image := noise.get_seamless_image(256, 256)
	image.generate_mipmaps()
	var shader := Shader.new()
	shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("before", before)
	mat.set_shader_parameter("after", after)
	mat.set_shader_parameter("found", found)
	mat.set_shader_parameter("known", known)
	mat.set_shader_parameter("grain", ImageTexture.create_from_image(image))
	mat.set_shader_parameter("map_size", n)
	mat.set_shader_parameter("night", ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color"))
	material = mat


func _process(delta: float) -> void:
	age += delta
	if version != sim.sight.version and (fade == FADE or age >= fade):
		fade = TURN if night != sim.sight.night else FADE
		night = sim.sight.night
		version = sim.sight.version
		age = 0.0
		before.update(last)
		last.copy_from(sim.sight.shown)
		after.update(last)
		found.update(sim.sight.found)
		known.update(sim.sight.known)
	material.set_shader_parameter("blend", clampf(age / fade, 0.0, 1.0))
