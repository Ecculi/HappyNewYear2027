shader_type canvas_item;
render_mode blend_add, unshaded, skip_vertex_transform;

// Every star flies along a closed-form path (gravity + linear air drag), so the
// GPU can evaluate any moment of it. The CPU writes an instance only at birth
// and when it hits the text. Must match scripts/ballistics.gd.
//
// Instance layout (transform = full floats, custom/color = half floats):
//   MODEL_MATRIX[0].xy  start velocity xy     MODEL_MATRIX[3].xy  start position xy
//   MODEL_MATRIX[1].xy  birth time, end age
//   INSTANCE_CUSTOM     start z, velocity z, lifetime, kind + random seed
//   COLOR               rgb, size

const int KINDS = 21;
const int CRACKLE = 3;
const int FLASH = 7;
const int DUST = 9;
// Sparks of the spinning shell.
const int SWIRL = 12;
const int SWIRL_DUST = 13;
const int STROBE = 17;
const int CORKSCREW = 19;
const int DRIP = 20;

uniform float now;
uniform vec2 center;
uniform float view_scale = 1.0;
uniform float camera_distance = 1400.0;
// +1 draws what is in front of the text plane, -1 what is behind it.
uniform float side = 1.0;
uniform float kind_drag[KINDS];
uniform float kind_gravity[KINDS];
uniform float kind_trail[KINDS];

varying vec2 v_uv;
varying float v_z;
varying flat float v_ball;
varying flat vec3 v_color;
varying flat float v_heat;
varying flat float v_soft;

// Turning offset of the corkscrew rockets. Must match scripts/corkscrew.gd.
vec3 helix(float turn, float t) {
	float angle = 14.0 * t;
	return vec3(0.8 * cos(angle), sin(angle), 0.6 * cos(angle)) * turn * 44.0 * (1.0 - exp(-3.0 * t));
}

vec3 path(vec3 p0, vec3 v0, float k, float g, float turn, float t) {
	vec3 terminal = vec3(0.0, g / k, 0.0);
	vec3 p = p0 + terminal * t + (v0 - terminal) * (1.0 - exp(-k * t)) / k;
	return turn == 0.0 ? p : p + helix(turn, t);
}

float path_z(float z0, float vz0, float k, float t) {
	return z0 + vz0 * (1.0 - exp(-k * t)) / k;
}

float perspective(float z) {
	return camera_distance / max(camera_distance - z, 200.0);
}

vec2 to_screen(vec3 p, vec2 origin, float zoom) {
	return origin + p.xy * perspective(p.z) * zoom;
}

void vertex() {
	vec3 p0 = vec3(MODEL_MATRIX[3].xy, INSTANCE_CUSTOM.x);
	vec3 v0 = vec3(MODEL_MATRIX[0].xy, INSTANCE_CUSTOM.y);
	float age = now - MODEL_MATRIX[1].x;
	float end_age = MODEL_MATRIX[1].y;
	float life = INSTANCE_CUSTOM.z;
	int kind = clamp(int(INSTANCE_CUSTOM.w), 0, KINDS - 1);
	float seed = fract(INSTANCE_CUSTOM.w);
	float k = kind_drag[kind];
	float g = kind_gravity[kind];
	float trail = kind_trail[kind];
	bool dusty = kind == DUST || kind == SWIRL_DUST || kind == DRIP;
	float turn = kind == CORKSCREW ? (seed > 0.5 ? 1.0 : -1.0) : 0.0;
	float size = COLOR.a * view_scale;

	v_ball = VERTEX.x;
	v_uv = UV;
	v_color = vec3(0.0);
	v_heat = 0.0;
	v_soft = kind == FLASH ? 1.0 : 0.0;
	v_z = 0.0;

	bool dead = life <= 0.0 || age < 0.0 || age > end_age + trail || (v_ball > 0.5 && age > end_age);
	// Neither does the layer need what is wholly on the other side of the text. Depth
	// changes in one direction only, so checking both ends of the trail is enough.
	float head_z = 0.0;
	if (!dead) {
		head_z = path_z(p0.z, v0.z, k, min(age, end_age));
		float tail_z = v_ball > 0.5 ? head_z : path_z(p0.z, v0.z, k, max(age - trail, 0.0));
		dead = head_z * side < 0.0 && tail_z * side < 0.0;
	}
	if (dead) {
		VERTEX = vec2(-1.0e5);
	} else {
		float head = min(age, end_age);
		float f = clamp(head / life, 0.0, 1.0);
		float glow = pow(1.0 - f, 0.7);
		if (kind >= SWIRL) {
			// The spiral needs time to grow, so they burn evenly and die late. So do the
			// stars of the special shells.
			glow = 1.25 * (1.0 - f * f * f);
		}
		if (kind == FLASH) {
			glow = (1.0 - f) * (1.0 - f);
		} else {
			// Burning stars flicker, more so as they die out.
			float flicker = sin(now * (38.0 + 25.0 * seed) * (dusty ? 0.3 : 1.0) + seed * 90.0);
			glow *= 1.0 + flicker * (dusty ? 0.65 : mix(0.06, kind == CRACKLE ? 0.75 : 0.35, f));
		}
		if (kind == STROBE) {
			// Dark most of the time, with short bright blinks in its own rhythm.
			glow *= 1.8 * step(0.78, fract(now * (2.6 + 2.0 * seed) + seed * 17.0));
		}
		v_heat = 1.0 - smoothstep(0.0, 0.3, f);
		v_color = COLOR.rgb * glow;

		if (v_ball > 0.5) {
			vec3 p = path(p0, v0, k, g, turn, head);
			VERTEX = to_screen(p, center, view_scale) + UV * size * 5.0 * perspective(p.z);
			v_z = p.z;
		} else {
			// After the end the head stays put and the tail catches up with it.
			float tail = max(age - trail, 0.0);
			float t = mix(head, tail, UV.x);
			vec3 p = path(p0, v0, k, g, turn, t);
			vec2 s = to_screen(p, center, view_scale);
			vec2 d = to_screen(path(p0, v0, k, g, turn, t + 0.01), center, view_scale) - s;
			float len = length(d);
			vec2 n = len > 1.0e-4 ? vec2(-d.y, d.x) / len : vec2(1.0, 0.0);
			float width = max(size * 1.15 * perspective(p.z) * (1.0 - 0.75 * UV.x), 0.8);
			VERTEX = s + n * UV.y * width;
			v_z = p.z;
			v_color *= 1.0 - smoothstep(0.0, trail, age - end_age);
		}
	}
}

void fragment() {
	if (v_z * side < 0.0) {
		discard;
	}
	if (v_ball > 0.5) {
		float r = length(v_uv);
		// Flashes are pure glow; stars have a solid ball in the middle.
		float core = 1.0 - smoothstep(mix(0.12, 0.0, v_soft), mix(0.24, 0.6, v_soft), r);
		core *= mix(1.0, core * core, v_soft);
		float halo = max(1.0 - r, 0.0);
		halo = halo * halo * halo * 0.55;
		float bright = max(v_color.r, max(v_color.g, v_color.b));
		vec3 core_color = mix(v_color, vec3(bright), 0.55 + 0.4 * v_heat);
		COLOR = vec4(core_color * core * 1.3 + v_color * halo, 1.0);
	} else {
		float across = 1.0 - v_uv.y * v_uv.y;
		float along = (1.0 - v_uv.x) * (1.0 - v_uv.x);
		COLOR = vec4(v_color * across * along * 0.8, 1.0);
	}
}
