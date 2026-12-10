shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

uniform vec3 root_color : source_color;
uniform vec3 tip_color : source_color;
uniform vec3 dry_color : source_color;
uniform float dryness = 0.3;
uniform float blade_height = 0.55;
uniform float blade_width = 0.035;
uniform vec2 wind_dir = vec2(1.0, 0.0);
uniform float wind_strength = 0.45;
uniform float clumping = 0.5;
uniform float radius = 70.0;
uniform float near_distance = 14.0;
uniform vec3 focus;
uniform bool use_heightmap = false;
uniform sampler2D heightmap : filter_linear, repeat_disable;
uniform vec4 terrain_rect;
uniform float height_scale = 1.0;
uniform float base_height = 0.0;
uniform vec4 bodies[16]; // xyz position, w radius
uniform int body_count = 0;

varying float t;
varying float dry;
varying float cover;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	t = UV.y;
	vec3 root = MODEL_MATRIX[3].xyz;
	// every tile shares one pattern: world-space hashes break the repeat
	root.xz += (vec2(hash(root.xz), hash(root.zx + 19.7)) - 0.5) * 0.35;
	// tussocks: pull blades toward one point per 0.55 m cell, and splay them out from it
	vec2 cell = floor(root.xz / 0.55);
	vec2 heart = (cell + vec2(0.2) + 0.6 * vec2(hash(cell), hash(cell + 41.0))) * 0.55;
	vec2 splay = root.xz - heart;
	root.xz = mix(root.xz, heart, clumping * 0.8);
	root.y = base_height;
	if (use_heightmap) {
		root.y += textureLod(heightmap, (root.xz - terrain_rect.xy) / terrain_rect.zw, 0.0).r * height_scale;
	}

	float d = distance(root, focus);
	float keep = d <= near_distance ? 1.0 : pow(near_distance / d, 1.5);
	float alive = smoothstep(0.0, 0.2, 1.0 - INSTANCE_CUSTOM.x / keep); // thin out without popping
	alive *= 1.0 - smoothstep(radius * 0.8, radius, d);

	float tuft = noise(root.xz * 0.8);
	float h = blade_height * (0.55 + 0.7 * hash(root.xz + 3.1)) * (0.6 + 0.8 * tuft) * (1.0 + clumping * (hash(cell + 9.0) - 0.5)) * alive;
	float yaw = hash(root.xz + 7.9) * TAU;
	vec3 side = vec3(cos(yaw), 0.0, sin(yaw));
	vec3 front = vec3(-side.z, 0.0, side.x);
	float lean = 0.15 + 0.45 * hash(root.xz + 11.3);

	float gust = noise(root.xz * 0.09 - wind_dir * TIME * 0.9);
	float flutter = sin(TIME * (2.2 + wind_strength * 3.0) + hash(root.xz) * TAU);
	vec2 bend = front.xz * lean + splay * clumping * 1.6 + wind_dir * wind_strength * (0.2 + 1.1 * gust * gust + 0.08 * flutter);

	float flat_ = 0.0;
	for (int i = 0; i < body_count; i++) {
		vec3 away = root - bodies[i].xyz;
		float len = length(away.xz);
		float k = (1.0 - smoothstep(bodies[i].w * 0.4, bodies[i].w * 1.4, len)) * (1.0 - smoothstep(bodies[i].w, bodies[i].w * 2.0, abs(away.y)));
		if (k > 0.0) {
			bend = mix(bend, away.xz / max(len, 0.001) * 1.2, k);
			flat_ = max(flat_, k);
		}
	}
	// the blade keeps its length: what goes sideways comes off its height
	float b = min(length(bend), 1.3);
	vec2 off = b > 0.001 ? normalize(bend) * b : vec2(0.0);
	float curve = t * t;

	vec3 v = root;
	v.xz += off * h * curve * 0.75;
	v.y += h * t * (1.0 - 0.35 * b * t) * (1.0 - 0.6 * flat_);

	// no blade thinner than a pixel (Open Ground's anti-shimmer trick): widen it, and fade its colour by what it really covers
	float hw = 0.5 * blade_width * (1.0 - t * 0.92) * min(inversesqrt(max(keep, 0.001)), 3.0) * step(0.001, alive);
	float depth = length((VIEW_MATRIX * vec4(v, 1.0)).xyz);
	float px = (PROJECTION_MATRIX[3][3] > 0.5 ? 2.0 : 2.0 * depth) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float wide = max(hw, 0.4 * px * step(0.001, alive));
	cover = hw / max(wide, 0.0001);
	v += side * (UV.x * 2.0 - 1.0) * wide;
	VERTEX = v;
	NORMAL = normalize(vec3(0.0, 1.0, 0.0) + side * (UV.x - 0.5) * 0.8 + front * 0.35);
	dry = smoothstep(1.0 - dryness - 0.15, 1.0 - dryness + 0.15, noise(root.xz * 0.12) * 0.75 + hash(root.xz + 23.0) * 0.25);
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL; // light both faces as the same soft surface
	}
	vec3 tip = mix(tip_color, dry_color, dry);
	vec3 c = mix(root_color, tip, smoothstep(0.0, 1.0, t));
	ALBEDO = mix(mix(root_color, tip, 0.35), c, clamp(cover * 1.5, 0.0, 1.0));
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	AO = mix(0.35, 1.0, t);
	BACKLIGHT = tip * 0.5 * t;
}
