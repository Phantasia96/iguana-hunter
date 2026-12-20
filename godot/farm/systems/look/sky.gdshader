shader_type sky;

uniform vec3 top_color : source_color = vec3(0.3, 0.55, 0.9);
uniform vec3 horizon_color : source_color = vec3(0.75, 0.85, 0.95);
uniform vec3 cloud_color : source_color = vec3(1.0);
uniform float cloud_amount = 0.8;
uniform float night = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 c = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.45));
	if (h < 0.0) {
		c = mix(horizon_color, horizon_color * 0.5, clamp(-h * 5.0, 0.0, 1.0));
	}
	// 太陽／月亮
	if (LIGHT0_ENABLED) {
		float s = dot(d, LIGHT0_DIRECTION);
		vec3 lc = LIGHT0_COLOR;
		float disc = smoothstep(0.9994 - night * 0.0012, 0.9997 - night * 0.0012, s);
		c += lc * disc * mix(6.0, 2.5, night);
		c += lc * LIGHT0_ENERGY * pow(max(s, 0.0), 48.0) * mix(0.35, 0.25, night);
		c += lc * LIGHT0_ENERGY * pow(max(s, 0.0), 6.0) * 0.08 * (1.0 - night);
	}
	// 星星
	if (h > 0.0 && night > 0.0) {
		vec3 sp = floor(d * 260.0);
		float st = step(0.9975, hash(sp));
		float tw = 0.6 + 0.4 * sin(TIME * 3.0 + hash(sp + 3.0) * 40.0);
		c += vec3(0.9, 0.95, 1.0) * st * tw * night * smoothstep(0.0, 0.3, h) * 1.4;
	}
	// 雲
	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.12) * 0.18 + vec2(TIME * 0.002, 0.0);
		float n = texture(noise, uv).r * 0.6 + texture(noise, uv * 2.3 + 0.4).r * 0.3 + texture(noise, uv * 6.0).r * 0.1;
		float cl = smoothstep(0.48, 0.72, n) * smoothstep(0.0, 0.18, h);
		float lit = smoothstep(0.48, 0.8, texture(noise, uv - 0.01).r * 0.6 + texture(noise, (uv - 0.01) * 2.3 + 0.4).r * 0.3);
		vec3 cc = mix(cloud_color * mix(horizon_color, vec3(1.0), 0.5), horizon_color * 0.6 + top_color * 0.2, lit * 0.6);
		cc = mix(cc, top_color * 1.6 + vec3(0.02), night);
		c = mix(c, cc, cl * cloud_amount);
	}
	COLOR = c;
}
