shader_type canvas_item;
void fragment(){
	vec4 pixel = texture(TEXTURE,UV,-0.65);
	float paper = min(pixel.r,min(pixel.g,pixel.b));
	pixel.a *= 1.0-smoothstep(0.84,0.935,paper);
	COLOR = pixel;
}
