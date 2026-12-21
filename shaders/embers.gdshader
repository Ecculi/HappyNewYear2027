shader_type canvas_item;
render_mode blend_add, unshaded, skip_vertex_transform;

// Sparks around the letters. Instance layout, see scripts/embers.gd:
//   MODEL_MATRIX[0].xy  velocity on the screen    MODEL_MATRIX[3].xy  place on the screen
//   MODEL_MATRIX[1].xy  start of burning, lifetime
//   INSTANCE_CUSTOM     in use, at rest, random seed
//   COLOR               rgb, size

uniform float now;
uniform float view_scale = 1.0;

varying vec2 v_uv;
varying flat vec3 v_color;

void vertex() {
	float f = (now - MODEL_MATRIX[1].x) / max(MODEL_MATRIX[1].y, 0.01);
	v_uv = VERTEX;
	v_color = vec3(0.0);
	if (INSTANCE_CUSTOM.x < 0.5 || f > 1.0) {
		VERTEX = vec2(-1.0e5);
	} else {
		float seed = INSTANCE_CUSTOM.z;
		bool at_rest = INSTANCE_CUSTOM.y > 0.5;
		float flicker = sin(now * (7.0 + 9.0 * seed) + seed * 90.0) * sin(now * (2.3 + seed) + seed * 40.0);
		// On a letter the spark cools: its own colour first, then a dull orange glow.
		float cool = at_rest ? smoothstep(0.0, 0.45, f) : 0.0;
		float glow = at_rest ? mix(1.0, 0.5, cool) * (1.0 - smoothstep(0.55, 1.0, f)) : 1.0 - smoothstep(0.6, 1.0, f);
		glow *= 1.0 + flicker * (at_rest ? 0.3 : 0.15);
		v_color = mix(COLOR.rgb, vec3(1.0, 0.36, 0.08), cool * 0.8) * glow;
		float size = max(COLOR.a * view_scale * 1.3, 0.8) * 5.0;
		// Fast sparks are drawn out along their path.
		vec2 speed = MODEL_MATRIX[0].xy;
		float len = length(speed);
		vec2 along = len > 1.0 ? speed / len : vec2(1.0, 0.0);
		float stretch = 1.0 + min(len * 0.012 / size, 1.5);
		VERTEX = MODEL_MATRIX[3].xy + (along * VERTEX.x * stretch + vec2(-along.y, along.x) * VERTEX.y) * size;
	}
}

void fragment() {
	float r = length(v_uv);
	float core = 1.0 - smoothstep(0.1, 0.26, r);
	float halo = max(1.0 - r, 0.0);
	float bright = max(v_color.r, max(v_color.g, v_color.b));
	COLOR = vec4(mix(v_color, vec3(bright), 0.45) * core * 1.2 + v_color * halo * halo * halo * 0.5, 1.0);
}
