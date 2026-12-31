// 遠處的雞群：動作事先算好存在貼圖裡，幾千隻各走各的節奏，不用骨架。
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D poses : filter_nearest, repeat_disable;   // 上半是位置、下半是法線，一列一格動作
uniform sampler2D strokes : source_color, repeat_enable, filter_linear_mipmap;
uniform int total_frames = 1;
uniform vec4 clip_idle;      // x 第一格、y 格數、z 秒數
uniform vec4 clip_peck;
uniform vec4 clip_run;
uniform float stare = 0.0;   // 0 到 1：整群一起轉過來看玩家
uniform vec3 player_pos = vec3(0.0, -100.0, 0.0);

varying vec3 col;
varying vec2 stroke_uv;      // 筆觸跟著身體走，用沒動之前的位置

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

vec3 sample_pose(int vid, vec4 clip, float t, int offset) {
	float f = fract(t / clip.z) * clip.y;
	int a = int(f);
	int b = (a + 1) % int(clip.y);
	int base = int(clip.x) + offset;
	return mix(texelFetch(poses, ivec2(vid, base + a), 0).xyz, texelFetch(poses, ivec2(vid, base + b), 0).xyz, fract(f));
}

void vertex() {
	stroke_uv = vec2(VERTEX.z + VERTEX.x * 0.7, VERTEX.y) * 5.0;
	float id = float(INSTANCE_ID);
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 aw = o - player_pos;
	aw.y = 0.0;
	float dd = length(aw);
	bool near = dd < 1.7 && abs(o.y - player_pos.y) < 1.2;
	float speed = 0.85 + 0.3 * hash(id + 3.0);
	float t = TIME * speed + hash(id) * 40.0;
	// 站一會兒，再啄幾下，一直輪
	float pecks = 1.0 + floor(hash(id + 9.0) * 3.0);
	float cycle = clip_idle.z + clip_peck.z * pecks;
	float q = mod(t, cycle);
	vec4 clip = q < clip_idle.z ? clip_idle : clip_peck;
	float ct = q < clip_idle.z ? q : q - clip_idle.z;
	if (near) {
		clip = clip_run;
		ct = t;
	}
	// 整群轉頭：每隻慢半拍，停下來只剩很慢的呼吸
	float h = hash(id + 5.0) * 0.55;
	float st = smoothstep(h, h + 0.45, stare);
	if (st > 0.3) {
		clip = clip_idle;
		ct = t * 0.3;
	}
	VERTEX = sample_pose(VERTEX_ID, clip, ct, 0);
	NORMAL = normalize(sample_pose(VERTEX_ID, clip, ct, total_frames));
	if (st > 0.0) {
		vec3 l = inverse(mat3(MODEL_MATRIX)) * -aw;
		float a = atan(-l.x, -l.z) * st;
		mat2 r = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a)));
		VERTEX.xz = r * VERTEX.xz;
		NORMAL.xz = r * NORMAL.xz;
	}
	// 走進雞群時，附近的雞往旁邊讓開
	if (near && dd < 1.3) {
		VERTEX += inverse(mat3(MODEL_MATRIX)) * (aw / max(dd, 0.001) * (1.3 - dd));
	}
	vec3 main_c = INSTANCE_CUSTOM.rgb;
	vec3 feather = mix(main_c, main_c * vec3(0.7, 0.66, 0.62), COLOR.g);
	// 褐色的雞尾巴是黑的、頸羽偏金色，跟近處的雞一樣
	float brown = smoothstep(0.12, 0.3, main_c.r - main_c.b);
	feather = mix(feather, vec3(0.03, 0.035, 0.03), COLOR.g * brown * 0.75);
	feather = mix(feather, main_c * vec3(1.35, 1.25, 0.9), COLOR.b * brown * 0.6);
	col = mix(COLOR.rgb, feather * COLOR.r, step(0.5, COLOR.a));
}

void fragment() {
	ALBEDO = col * mix(vec3(1.0), texture(strokes, stroke_uv).rgb * 1.08, 0.75);
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
	BACKLIGHT = col * 0.2;
}
