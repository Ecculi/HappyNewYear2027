shader_type canvas_item;
render_mode blend_add, unshaded;

// The burning outlines of the letters. Vertex layout, see scripts/text_fire.gd:
//   UV      distance along the outline in pixels, time when the fire arrives
//   COLOR   r across the line or up the flame, g 0 for the line and 1 for the flames

uniform float elapsed = -1.0;
uniform float burn = 6.5;
uniform float glow = 2.5;
// Half width of the line with its halo, and height of the flames, in pixels.
uniform float width = 10.0;
uniform float height = 30.0;
uniform float strength = 1.0;

varying vec2 v_place;
varying vec3 v_part;

void vertex() {
	v_place = VERTEX;
	v_part = COLOR.rgb;
	if (COLOR.g > 0.5) {
		// The tips sway.
		VERTEX.x += COLOR.r * height * 0.16 * sin(elapsed * 5.0 + VERTEX.x / height * 1.7);
	}
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float age = elapsed - UV.y;
	vec3 light = vec3(0.0);
	if (age > 0.0) {
		// Some places go out before others.
		float patch_noise = noise(v_place / height * 0.9 + 40.0);
		float left = burn - patch_noise * 1.6 - age;
		float fire = smoothstep(0.0, 1.1, left);
		float fresh = exp(-age * 7.0);
		if (v_part.g < 0.5) {
			float d = abs(v_part.r * 2.0 - 1.0);
			// Never thinner than a pixel, however small the letters are.
			float line = max(0.17, 1.1 / width);
			float core = 1.0 - smoothstep(line * 0.4, line * 1.3, d);
			float halo = (1.0 - d) * (1.0 - d);
			float flicker = 0.72 + 0.5 * noise(vec2(UV.x / width * 0.7, elapsed * 7.0));
			vec3 hot = mix(vec3(1.0, 0.66, 0.24), vec3(1.0, 0.95, 0.82), clamp(fresh * 1.5, 0.0, 1.0));
			light = hot * core * flicker * (fire + fresh);
			light += vec3(1.0, 0.45, 0.1) * halo * flicker * (0.4 * fire + 1.3 * fresh);
			// What is left glows red.
			float dying = 1.0 - smoothstep(burn - 1.0, burn + glow, age);
			light += vec3(0.75, 0.13, 0.02) * core * dying * (1.0 - fire) * flicker;
		} else {
			float up = v_part.r;
			vec2 p = vec2(v_place.x / height * 3.6, v_place.y / height * 2.2 + elapsed * 3.4);
			float tongue = noise(p) * 0.65 + noise(p * 2.1 + 7.0) * 0.35;
			float flame = smoothstep(up * 0.8 + 0.12, up * 0.8 + 0.5, tongue) * (1.0 - up);
			flame *= smoothstep(0.05, 0.5, age) * fire;
			light = mix(vec3(1.0, 0.55, 0.14), vec3(0.95, 0.2, 0.03), up) * flame * 0.62;
		}
	}
	COLOR = vec4(light * strength, 1.0);
}
