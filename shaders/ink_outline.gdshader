shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

// 原版《Real War: Not Fake》视觉灵魂：Inverted-Hull 粗黑卡通描边
uniform vec4 outline_color : source_color = vec4(0.05, 0.06, 0.09, 1.0);
uniform float outline_width = 0.032;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
