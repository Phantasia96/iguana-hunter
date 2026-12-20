// 全螢幕後處理：暗角、膠片顆粒、陰影／亮部色調。
// FarmSky 每格把它移到目前鏡頭前面，並依夜晚／緊張程度調整參數。
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.25;
uniform float grain = 0.0;
uniform vec3 shadow_tint : source_color = vec3(1.0);
uniform vec3 high_tint : source_color = vec3(1.0);

void vertex() {
	// 不管鏡頭在哪，都蓋滿整個畫面
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = textureLod(screen_tex, uv, 0.0).rgb;
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	c *= mix(shadow_tint, high_tint, smoothstep(0.05, 0.6, lum));
	vec2 v = uv - 0.5;
	c *= clamp(1.0 - dot(v, v) * vignette * 2.2, 0.0, 1.0);
	if (grain > 0.0) {
		float g = fract(sin(dot(uv * VIEWPORT_SIZE + fract(TIME * 13.1) * 100.0, vec2(12.9898, 78.233))) * 43758.5453);
		c += (g - 0.5) * grain * (0.3 + lum);
	}
	ALBEDO = c;
}
