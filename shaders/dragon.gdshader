shader_type canvas_item;
render_mode blend_add, unshaded, skip_vertex_transform;

// The sparks that the dragon is made of. Each has a fixed place on the dragon, and the
// spine bends along the way the head has flown; see scripts/dragon.gd.
//
// Instance layout:
//   MODEL_MATRIX[0].xy  place along the body (0 at the neck, forward is positive), and up
//   MODEL_MATRIX[1].xy  place to the side, and how much it flutters
//   MODEL_MATRIX[3].xy  which way the skin faces: up and to the side; 0, 0 on both sides
//   INSTANCE_CUSTOM     random number, whether it moves with the jaw, whether it is a scale
//   COLOR               rgb, size

const int JOINTS = 64;

uniform float now;
uniform vec2 center;
uniform float view_scale = 1.0;
uniform float camera_distance = 1400.0;
// +1 draws what is in front of the text plane, -1 what is behind it.
uniform float side = 1.0;
uniform vec4 spine[JOINTS];
// Distance between the joints, and the scale of the whole dragon.
uniform float spacing = 16.0;
uniform float scale = 1.0;
// How far the mouth is open, in radians.
uniform float jaw = 0.0;
// What is closer to the nose than this has burned away.
uniform float burned = -1000.0;
uniform float brightness = 1.55;

varying vec2 v_uv;
varying flat vec3 v_color;
varying flat float v_z;
varying flat float v_scale;

vec3 joint(int i) {
	return spine[clamp(i, 0, JOINTS - 1)].xyz;
}

void vertex() {
	float x = MODEL_MATRIX[0].x;
	float up = MODEL_MATRIX[0].y;
	float across = MODEL_MATRIX[1].x;
	float flutter = MODEL_MATRIX[1].y;
	float seed = INSTANCE_CUSTOM.x;
	v_uv = UV;
	v_color = vec3(0.0);
	v_z = 0.0;
	v_scale = INSTANCE_CUSTOM.z;
	VERTEX = vec2(-1.0e5);
	if (-x > burned) {
		if (INSTANCE_CUSTOM.y > 0.5) {
			// The jaw turns around its hinge.
			vec2 hinge = vec2(16.0, -4.0);
			vec2 d = vec2(x, up) - hinge;
			x = hinge.x + d.x * cos(jaw) + d.y * sin(jaw);
			up = hinge.y - d.x * sin(jaw) + d.y * cos(jaw);
		}
		float wave = now * 7.0 + x * 0.05;
		up += flutter * sin(wave + seed * 1.5);
		across += flutter * 0.7 * cos(wave * 0.8 + seed * 2.0);

		float at = max(-x, 0.0) * scale / spacing;
		int i = int(at);
		float f = at - float(i);
		vec3 before = joint(i - 1);
		vec3 a = joint(i);
		vec3 b = joint(i + 1);
		vec3 after = joint(i + 2);
		vec3 forward = normalize(mix(before - b, a - after, f) + vec3(1.0e-4, 0.0, 0.0));
		// The back stays up, however the way turns.
		vec3 back = vec3(0.0, -0.97, 0.24);
		back = normalize(back - forward * dot(back, forward));
		vec3 flank = cross(forward, back);
		// A curve through the joints, so that no corners show.
		vec3 p = 0.5 * (2.0 * a + (b - before) * f + (2.0 * before - 5.0 * a + 4.0 * b - after) * f * f
				+ (3.0 * a - before - 3.0 * b + after) * f * f * f);
		p += (forward * max(x, 0.0) + back * up + flank * across) * scale;

		if (p.z * side >= 0.0) {
			// The far side of the body is dim, which makes it round.
			vec2 facing = MODEL_MATRIX[3].xy;
			float lit = 1.0;
			if (dot(facing, facing) > 0.01) {
				lit = 0.03 + 0.97 * smoothstep(-0.1, 0.8, (back * facing.x + flank * facing.y).z);
			}
			// The glow runs along the body like that of embers in the wind.
			float ember = 0.78 + 0.3 * sin(x * 0.035 + now * 5.0) + 0.22 * sin(now * (9.0 + 14.0 * seed) + seed * 90.0);
			// White hot where it is just burning away.
			float edge = 1.0 - smoothstep(0.0, 60.0, -x - burned);
			vec3 color = mix(COLOR.rgb, vec3(1.0, 0.85, 0.6), edge * 0.8);
			v_color = color * lit * ember * brightness * (1.0 + 1.5 * edge);
			v_z = p.z;
			float zoom = camera_distance / max(camera_distance - p.z, 200.0) * view_scale;
			if (v_scale > 0.5) {
				// A scale lies along the skin, so it narrows where the body turns away.
				vec3 around = back * -facing.y + flank * facing.x;
				vec3 corner = (forward * UV.x * 1.25 + around * UV.y) * COLOR.a * scale;
				VERTEX = center + (p + corner).xy * zoom;
			} else {
				VERTEX = center + p.xy * zoom + UV * max(COLOR.a * scale * zoom * 3.6, 2.0);
			}
		}
	}
}

void fragment() {
	float r = length(v_uv);
	if (v_scale > 0.5) {
		// Glowing embers inside, and a bright rim on the side of the tail.
		float inside = 1.0 - smoothstep(0.86, 1.0, r);
		float rim = smoothstep(0.5, 0.88, r) * smoothstep(0.35, -0.5, v_uv.x);
		COLOR = vec4(v_color * inside * (0.3 + 0.16 * v_uv.x + rim * 1.2), 1.0);
	} else {
		float halo = max(1.0 - r, 0.0);
		float core = 1.0 - smoothstep(0.16, 0.4, r);
		float bright = max(v_color.r, max(v_color.g, v_color.b));
		COLOR = vec4(mix(v_color, vec3(bright), 0.25) * core * 1.2 + v_color * halo * halo * 0.5, 1.0);
	}
}
