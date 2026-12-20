shader_type spatial;
render_mode diffuse_burley;

uniform vec3 grass_a : source_color;
uniform vec3 grass_b : source_color;
uniform vec3 grass_dry : source_color;
uniform vec3 dirt : source_color = vec3(0.47, 0.36, 0.24);
uniform vec3 soil : source_color = vec3(0.33, 0.23, 0.15);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec4 paths[12];
uniform int path_count = 0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - (a + ab * t));
}

void fragment() {
	vec2 p = wpos.xz;
	float n1 = texture(noise, p * 0.012).r;
	float n2 = texture(noise, p * 0.05 + 0.3).r;
	float n3 = texture(noise, p * 0.35).r;
	float n4 = texture(noise, p * 1.7).r;
	vec3 c = mix(grass_a, grass_b, smoothstep(0.3, 0.7, n1));
	c = mix(c, grass_dry, smoothstep(0.58, 0.78, n2) * 0.55);
	c *= 0.82 + 0.3 * n3 * (0.7 + 0.6 * n4);
	// 泥土小路
	float d = 1e9;
	for (int i = 0; i < path_count; i++) {
		d = min(d, seg(p, paths[i].xy, paths[i].zw));
	}
	float edge = 0.75 + (n3 - 0.5) * 0.6;
	float path = 1.0 - smoothstep(edge - 0.2, edge + 0.1, d);
	vec3 dc = dirt * (0.8 + 0.35 * n4) * (0.9 + 0.2 * n2);
	c = mix(c, dc, path);
	// 田下面的土
	vec2 q = abs(p - vec2(-7.0, 0.0)) - vec2(3.1, 2.0);
	float field = 1.0 - smoothstep(-0.2, 0.25 + (n3 - 0.5) * 0.4, max(q.x, q.y));
	c = mix(c, soil * (0.85 + 0.3 * n4), field);
	// 穀倉前的泥地
	float barn = 1.0 - smoothstep(3.0, 5.5 + n3 * 1.5, length((p - vec2(-1.0, -11.0)) * vec2(0.8, 1.2)));
	c = mix(c, dc, barn * 0.85);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
