shader_type spatial;
render_mode diffuse_toon, specular_toon;

// 原版同款：浅暖灰干净点阵水泥桥面 + 锐利白边缘线
uniform vec3 base_color : source_color = vec3(0.50, 0.54, 0.60);
uniform vec3 dot_color : source_color = vec3(0.39, 0.43, 0.49);
uniform vec3 line_color : source_color = vec3(0.96, 0.98, 1.0);
uniform float road_width = 11.2;
uniform float road_length = 260.0;

void fragment() {
	vec2 world_uv = vec2(UV.x * road_width, UV.y * road_length);
	// 细腻圆点阵纹理
	vec2 cell = fract(world_uv * 1.15) - 0.5;
	float dot_mask = smoothstep(0.16, 0.12, length(cell));
	vec3 col = mix(base_color, dot_color, dot_mask * 0.65);

	// 两侧清晰洁白边缘实线
	float edge_dist = abs(UV.x - 0.5) * road_width;
	float edge_line = smoothstep(4.65, 4.72, edge_dist) * (1.0 - smoothstep(4.92, 5.0, edge_dist));
	col = mix(col, line_color, edge_line);

	// 淡雅中央虚线
	float center_mask = (1.0 - smoothstep(0.08, 0.12, abs(UV.x - 0.5) * road_width));
	float dash = step(0.45, fract(world_uv.y * 0.14));
	col = mix(col, line_color, center_mask * dash * 0.55);

	ALBEDO = col;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
}
