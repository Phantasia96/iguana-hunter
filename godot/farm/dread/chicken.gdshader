// 雞的材質：一隻雞的羽毛、皮膚、眼睛、嘴和腳都用這一個。
// 頂點顏色的意思寫在 blender/farm/dread_chicken.py 最上面。
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D strokes : source_color, repeat_enable, filter_linear_mipmap_anisotropic;

instance uniform vec3 main_col : source_color = vec3(0.95, 0.93, 0.88);      // 身體
instance uniform vec3 dark_col : source_color = vec3(0.74, 0.68, 0.6);       // 翅膀尖和尾巴
instance uniform vec3 hackle_col : source_color = vec3(0.98, 0.95, 0.88);    // 頸羽
instance uniform float bars = 0.0;      // 蘆花雞：一條一條的花紋
instance uniform float pluck = 0.0;     // 拔毛進度：0 全部都在，1 拔光
instance uniform float metal = 0.0;     // 金雞
instance uniform float mud = 0.0;       // 紅泥腳

varying vec4 data;
varying vec2 info;      // x 這片羽毛什麼時候掉，y 材質

void vertex() {
	data = COLOR;
	info = UV2;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// 毛孔：每一格一顆小突起
float pores(vec2 uv) {
	vec2 g = uv * 52.0;
	vec2 c = floor(g);
	vec2 f = fract(g) - 0.5 - (vec2(hash(c), hash(c + 7.3)) - 0.5) * 0.5;
	return smoothstep(0.32, 0.05, length(f));
}

void fragment() {
	if (info.x < pluck) {
		discard;
	}
	vec3 stroke = texture(strokes, UV * 2.4).rgb;
	if (data.a > 0.5) {
		vec3 c = mix(main_col, dark_col, data.g);
		c = mix(c, hackle_col, data.b);
		float stripe = smoothstep(-0.25, 0.25, sin(UV.y * 62.0 + UV.x * 4.0));
		c *= mix(1.0, mix(0.2, 1.0, stripe), bars);
		ALBEDO = c * data.r * mix(vec3(1.0), stroke * 1.08, 0.75);
		ROUGHNESS = mix(0.88, 0.3, metal);
		METALLIC = metal * 0.75;
		EMISSION = c * metal * 0.22;
		BACKLIGHT = c * 0.12;
		SPECULAR = 0.25;
	} else if (info.y > 0.9) {
		ALBEDO = data.rgb;
		ROUGHNESS = 0.12;
		EMISSION = data.rgb * 0.14;     // 畫面變成筆刷感以後還是看得出凸凸的眼睛
	} else if (info.y > 0.6) {
		ALBEDO = data.rgb;
		if (info.y > 0.75) {
			ALBEDO = mix(ALBEDO, vec3(0.17, 0.008, 0.005) * (0.6 + stroke.r * 0.5), mud);
		}
		ROUGHNESS = 0.42;
	} else {
		// 皮膚和雞冠：透光、有毛孔
		float p = pores(UV);
		ALBEDO = data.rgb * mix(1.0, 0.86, p) * mix(vec3(1.0), stroke, 0.35);
		vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX);
		vec3 g = cross(dpy, NORMAL) * dFdx(p) + cross(NORMAL, dpx) * dFdy(p);
		float det = dot(dpx, cross(dpy, NORMAL));
		float fade = smoothstep(2.6, 1.0, -VERTEX.z);
		NORMAL = normalize(abs(det) * NORMAL - sign(det) * g * 0.0009 * fade);
		ROUGHNESS = 0.45;
		SSS_STRENGTH = 0.35;
		BACKLIGHT = data.rgb * 0.18;
	}
}
