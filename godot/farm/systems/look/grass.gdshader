shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec3 grass_a : source_color;
uniform vec3 grass_b : source_color;
uniform vec3 grass_dry : source_color;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 wroot;

void vertex() {
	wroot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = UV.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.6 + w.x * 0.35 + w.z * 0.25) * 0.5 + sin(TIME * 2.7 + w.x * 0.9) * 0.2;
	VERTEX.x += sway * 0.08 * h * h;
	VERTEX.z += sway * 0.04 * h * h;
}

void fragment() {
	vec2 p = wroot.xz;
	float n1 = texture(noise, p * 0.012).r;
	float n2 = texture(noise, p * 0.05 + 0.3).r;
	vec3 c = mix(grass_a, grass_b, smoothstep(0.3, 0.7, n1));
	c = mix(c, grass_dry, smoothstep(0.58, 0.78, n2) * 0.55);
	float h = UV.y;
	c *= mix(0.55, 1.18, h);
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.25) * c;
}
