// 雞版的全螢幕後處理：在原本的暗角／顆粒／色調之外，加上 Kuwahara 濾鏡，
// 把畫面變成一塊塊平順的色面，看起來像手繪的油畫；再做暖色的調色。
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.25;
uniform float grain = 0.0;
uniform vec3 shadow_tint : source_color = vec3(1.0);
uniform vec3 high_tint : source_color = vec3(1.0);
uniform float paint = 1.0;        // 0 = 原本的畫面，1 = 完整的筆刷感
uniform float brush = 1.6;        // 筆刷大小（像素，1080p 為準）
uniform float warmth = 0.0;       // 暖色調色（白天的午後陽光）

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 kuwahara(vec2 uv, vec2 px) {
	vec3 m0 = vec3(0.0), m1 = vec3(0.0), m2 = vec3(0.0), m3 = vec3(0.0);
	vec3 s0 = vec3(0.0), s1 = vec3(0.0), s2 = vec3(0.0), s3 = vec3(0.0);
	for (int j = 0; j <= 3; j++) {
		for (int i = 0; i <= 3; i++) {
			vec3 c;
			c = textureLod(screen_tex, uv + vec2(float(-i), float(-j)) * px, 0.0).rgb; m0 += c; s0 += c * c;
			c = textureLod(screen_tex, uv + vec2(float(i), float(-j)) * px, 0.0).rgb; m1 += c; s1 += c * c;
			c = textureLod(screen_tex, uv + vec2(float(-i), float(j)) * px, 0.0).rgb; m2 += c; s2 += c * c;
			c = textureLod(screen_tex, uv + vec2(float(i), float(j)) * px, 0.0).rgb; m3 += c; s3 += c * c;
		}
	}
	float n = 16.0;
	m0 /= n; m1 /= n; m2 /= n; m3 /= n;
	vec3 v0 = abs(s0 / n - m0 * m0), v1 = abs(s1 / n - m1 * m1), v2 = abs(s2 / n - m2 * m2), v3 = abs(s3 / n - m3 * m3);
	float a0 = v0.r + v0.g + v0.b, a1 = v1.r + v1.g + v1.b, a2 = v2.r + v2.g + v2.b, a3 = v3.r + v3.g + v3.b;
	vec3 best = m0;
	float bv = a0;
	if (a1 < bv) { bv = a1; best = m1; }
	if (a2 < bv) { bv = a2; best = m2; }
	if (a3 < bv) { bv = a3; best = m3; }
	return best;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = textureLod(screen_tex, uv, 0.0).rgb;
	// 筆刷只刷近處：遠處的雞只有幾個像素大，刷過去會變成一格一格的色塊，轉視角時還會一直跳
	float brush_amt = paint;
	if (paint > 0.01) {
		vec4 vp = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, textureLod(depth_tex, uv, 0.0).r, 1.0);
		brush_amt *= 1.0 - smoothstep(5.0, 11.0, -vp.z / vp.w);
	}
	if (brush_amt > 0.01) {
		vec2 px = brush * max(VIEWPORT_SIZE.y / 1080.0, 0.5) / VIEWPORT_SIZE;
		c = mix(c, kuwahara(uv, px), brush_amt);
	}
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	// 午後的暖光：亮部偏金黃、暗部偏一點藍紫，飽和度稍微拉高
	vec3 warm = c * mix(vec3(0.92, 0.94, 1.04), vec3(1.07, 1.0, 0.86), smoothstep(0.1, 0.8, lum));
	warm = mix(vec3(lum), warm, 1.12);
	c = mix(c, warm, warmth);
	c *= mix(shadow_tint, high_tint, smoothstep(0.05, 0.6, lum));
	vec2 v = uv - 0.5;
	c *= clamp(1.0 - dot(v, v) * vignette * 2.2, 0.0, 1.0);
	if (grain > 0.0) {
		float g = fract(sin(dot(uv * VIEWPORT_SIZE + fract(TIME * 13.1) * 100.0, vec2(12.9898, 78.233))) * 43758.5453);
		c += (g - 0.5) * grain * (0.3 + lum);
	}
	ALBEDO = c;
}
