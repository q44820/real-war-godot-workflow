shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

// 黄金觉醒战士专属：明亮白金辉光外描边
uniform vec4 outline_color : source_color = vec4(1.0, 0.98, 0.85, 1.0);
uniform float outline_width = 0.042;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb * 1.35;
}
