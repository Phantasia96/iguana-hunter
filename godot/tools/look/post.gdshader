// 全螢幕後處理：描邊、暗角、膠片顆粒、陰影／亮部色調。
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap_anisotropic;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D nr_tex : hint_normal_roughness_texture, filter_nearest;
uniform float vignette = 0.3;
uniform float grain = 0.0;
uniform float outline = 0.0;
uniform float night = 0.0;
uniform vec3 shadow_tint : source_color = vec3(1.0);
uniform vec3 high_tint : source_color = vec3(1.0);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float lin_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = textureLod(screen_tex, uv, 0.0).rgb;
	if (outline > 0.0) {
		vec2 px = 1.0 / VIEWPORT_SIZE * 1.8;
		float d0 = lin_depth(uv, INV_PROJECTION_MATRIX);
		vec3 n0 = texture(nr_tex, uv).xyz * 2.0 - 1.0;
		float de = 0.0;
		float ne = 0.0;
		vec2 offs[4] = vec2[](vec2(px.x, 0.0), vec2(-px.x, 0.0), vec2(0.0, px.y), vec2(0.0, -px.y));
		for (int i = 0; i < 4; i++) {
			float di = lin_depth(uv + offs[i], INV_PROJECTION_MATRIX);
			de += max(di - d0, 0.0) / max(d0, 0.1);
			vec3 ni = texture(nr_tex, uv + offs[i]).xyz * 2.0 - 1.0;
			ne += 1.0 - dot(n0, ni);
		}
		float e = max(smoothstep(0.05, 0.14, de), smoothstep(0.35, 0.7, ne));
		e *= 1.0 - smoothstep(25.0, 45.0, d0);
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(c, c * vec3(0.08, 0.06, 0.12), e * outline * 0.9);
	}
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	c *= mix(shadow_tint, high_tint, smoothstep(0.05, 0.6, lum));
	vec2 v = uv - 0.5;
	float vig = 1.0 - dot(v, v) * (vignette + night * vignette * 0.8) * 2.2;
	c *= clamp(vig, 0.0, 1.0);
	if (grain > 0.0) {
		float g = fract(sin(dot(uv * VIEWPORT_SIZE + fract(TIME * 13.1) * 100.0, vec2(12.9898, 78.233))) * 43758.5453);
		c += (g - 0.5) * grain * (0.3 + lum);
	}
	ALBEDO = c;
}
