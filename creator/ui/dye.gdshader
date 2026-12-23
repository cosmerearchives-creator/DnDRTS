shader_type canvas_item;
uniform bool leggings = false;
uniform bool outfit = false;
uniform bool plate = false;
uniform bool exposed_skin = false;
uniform bool face = false;
uniform bool lighten = false;
uniform vec4 pigment : source_color;
uniform vec4 skin : source_color = vec4(1.0);
void fragment(){
	COLOR = texture(TEXTURE,UV,-0.55);
	vec3 src = COLOR.rgb;
	float light = max(src.r,max(src.g,src.b));
	float chroma = face ? max(src.g,src.b) - src.r : src.r - max(src.g,src.b);
	float mask = smoothstep(0.015,0.26,chroma/max(0.05,light));
	if (outfit) {
		float ratio = src.g/max(src.r,0.02);
		float skin_mask = smoothstep(0.45,0.57,ratio)*(1.0-smoothstep(0.78,0.9,ratio))*smoothstep(0.05,0.18,src.g-src.b)*smoothstep(0.40,0.58,src.b/max(src.g,0.02));
		src = mix(src,lighten ? mix(src,vec3(1.0,0.91,0.84),light*0.36) : src*skin.rgb,skin_mask);
		mask *= 1.0-smoothstep(0.22,0.48,ratio);
	} else if (exposed_skin) {
		mask = 0.0;
		// Hide boots and fists beneath full-length plate. Ear regions sit above these cutoffs.
		if (plate && UV.x>0.76 && (UV.y>0.69 || (UV.y>0.365 && abs(UV.x-0.881)>0.071))) {
			COLOR.a = 0.0;
		}
		if (leggings && UV.y>0.46 && UV.y<0.71 && (UV.y>0.5 || abs(UV.x-0.371)<0.081)) {
			src = vec3(0.045,0.038,0.046) + src.r*vec3(0.16,0.14,0.16);
		}
		float skin_mask = smoothstep(0.05,0.19,src.r-src.b) * (1.0-step(0.71,UV.y));
		src = mix(src,lighten ? mix(src,vec3(1.0,0.91,0.84),light*0.36) : src*skin.rgb,skin_mask);
	} else if (!face) {
		mask *= 1.0-smoothstep(0.37,0.63,src.g/max(src.r,0.02));
	} else {
		float skin_mask = smoothstep(0.03,0.15,src.r-src.b);
		src = mix(src,lighten ? mix(src,vec3(1.0,0.91,0.84),light*0.36) : src*skin.rgb,skin_mask);
	}
	vec3 tint = pigment.rgb * (light*1.15) + vec3(pow(light,5.0)*0.21);
	COLOR.rgb = mix(src,tint,mask);
}
