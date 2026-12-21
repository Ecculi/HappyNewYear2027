shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Drawn once for a text: how early the snow reaches each point above the letters
// and in their holes. 1 is the first to be covered, 0.5 the top of the deepest
// snow, and less than that stays bare. See scripts/snow_cover.gd.

const int STEPS = 20;
const int REACH = 9;

uniform sampler2D letters : filter_linear, repeat_disable;
uniform vec2 size;
// Deepest snow in pixels of this map.
uniform float depth = 14.0;

bool solid(vec2 p) {
	return textureLod(letters, p / size, 0.0).r > 0.5;
}

// Distance down to the nearest letter below an empty point, or -1.
float drop_to_letter(vec2 p, float range) {
	float part = range / float(STEPS);
	for (int i = 1; i <= STEPS; i++) {
		if (solid(p + vec2(0.0, float(i) * part))) {
			return (float(i) - 0.5) * part;
		}
	}
	return -1.0;
}

// 1 on level ground, 0 on a wall: how much the surface faces upwards.
float upward(vec2 ground) {
	vec2 normal = vec2(0.0);
	for (int i = 0; i < 16; i++) {
		float angle = 6.2831853 * float(i) / 16.0;
		vec2 way = vec2(cos(angle), sin(angle));
		normal -= way * (textureLod(letters, (ground + way * 2.0) / size, 0.0).r
				+ textureLod(letters, (ground + way * 4.0) / size, 0.0).r);
	}
	return -normal.y / max(length(normal), 0.001);
}

void fragment() {
	vec2 p = UV * size;
	// A thin rim of the letter itself is covered too, so that no gap shows.
	bool rim = solid(p);
	if (rim) {
		p.y -= 1.5;
	}
	float value = 0.0;
	float height = solid(p) ? -1.0 : drop_to_letter(p, depth * 1.35);
	if (height >= 0.0) {
		vec2 ground = p + vec2(0.0, height);
		// Uneven, and shallower where the ceiling of a hole is near.
		float limit = depth * (0.86 + 0.14 * sin(p.x / depth * 0.9) + 0.1 * sin(p.x / depth * 2.3 + 1.0));
		for (int i = 1; i <= 10; i++) {
			float up = float(i) * depth * 0.3;
			if (solid(ground - vec2(0.0, up + 1.5))) {
				limit = min(limit, up * 0.55);
				break;
			}
		}
		// Look to both sides: the snow is rounded at an edge and slides off a slope.
		for (int side = -1; side <= 1; side += 2) {
			for (int i = 1; i <= REACH; i++) {
				float away = float(i) * depth * 1.3 / float(REACH);
				vec2 q = ground + vec2(float(side) * away, -away * 1.2 - 1.0);
				if (solid(q)) {
					// A wall or a rising slope holds the snow.
					break;
				}
				float fall = drop_to_letter(q, away * 2.6 + 2.0);
				if (fall < 0.0) {
					float round_edge = 1.0 - (away - 0.5 * depth * 1.3 / float(REACH)) / (depth * 1.3);
					limit = min(limit, depth * sqrt(max(1.0 - round_edge * round_edge, 0.0)));
					break;
				}
			}
		}
		limit *= smoothstep(0.42, 0.8, upward(ground));
		// A thinner layer would only show as separate dots.
		if (limit > depth * 0.12) {
			value = 1.0 - 0.5 * min((rim ? 0.0 : height) / limit, 2.0);
		}
	}
	COLOR = vec4(value, value, value, 1.0);
}
