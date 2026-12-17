shader_type spatial;
render_mode diffuse_toon, specular_toon;

// 原版同款：澄澈深蓝卡通波纹海面
uniform vec3 deep_color : source_color = vec3(0.11, 0.39, 0.74);
uniform vec3 foam_color : source_color = vec3(0.32, 0.66, 0.94);

void fragment() {
	vec2 p = UV * 280.0;
	float w1 = sin(p.x * 1.7 + TIME * 1.4 + cos(p.y * 1.3 + TIME * 0.9));
	float w2 = cos(p.y * 2.2 - TIME * 1.8 + sin(p.x * 1.1));
	float wave = smoothstep(0.55, 0.72, (w1 + w2) * 0.5 + 0.35);
	ALBEDO = mix(deep_color, foam_color, wave * 0.55);
	ROUGHNESS = 0.4;
}
