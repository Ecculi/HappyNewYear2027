shader_type canvas_item;
render_mode unshaded;

// Northern lights, from the sky of RuneDraught (sky_dome.gdshader): a winding band
// on a plane high above, sampled at several heights. The same pattern seen at
// different heights smears into the tall vertical rays of a real aurora. The lowest
// layer gives a crisp green lower edge, the upper ones fade to violet and red.
//
// Drawn small and stored gamma encoded, ready to be added to the picture.

const int STEPS = 40;

// White noise, one texel per lattice point. The original computes it from a hash,
// but that shows seams on phones, whose GPUs round differently.
uniform sampler2D cells : repeat_enable, filter_linear;
uniform float aspect = 1.78;
uniform float time;
uniform float strength = 0.0;
uniform vec3 low_color = vec3(0.18, 1.0, 0.45);
uniform vec3 high_color = vec3(0.55, 0.22, 0.85);
uniform float folds = 1.0;
uniform float height = 3.2;
// Distance of the band; a larger one hangs lower.
uniform float distance_out = 3.6;
// Place along the band, different in every display.
uniform float along_offset = 0.0;
// How much there is besides the main band: 0 = a part of it, 1 = both bands whole.
uniform float amount = 0.5;
// Moves the picture down from the upper part of the screen.
uniform float lower = 0.0;

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(cells, (i + f + 0.5) / 256.0, 0.0).r;
}

float fbm(vec2 p) {
	return 0.5 * noise(p) + 0.27 * noise(p * 2.03 + 3.1) + 0.14 * noise(p * 4.1 + 7.7) + 0.09 * noise(p * 8.3 + 1.3);
}

// Brightness of the main and the far band at a point of the plane.
vec2 curtain(vec2 p, float t) {
	p.x = p.x * folds + along_offset;
	// The middle line of the band winds slowly, as if carried by a wind.
	float wave = (fbm(vec2(p.x * 0.22 + t * 0.035, t * 0.021)) - 0.5) * 3.4
			+ sin(p.x * 0.45 + t * 0.11) * 0.55 + sin(p.x * 1.3 - t * 0.27) * 0.12;
	float d = p.y + distance_out - wave;
	// Crisp at the far side, which is the lower edge, and soft towards the viewer.
	float band = exp(-d * d * (d > 0.0 ? 14.0 : 2.6));

	// Most of the sky is dark, and the rays need not be computed there.
	vec2 light = vec2(0.0);
	if (band > 0.003) {
		// Fine rays stream along the curtain.
		float along = p.x + wave * 2.5;
		float rays = noise(vec2(along * 7.0 + t * 0.9, t * 0.35)) * 0.6 + noise(vec2(along * 19.0 - t * 1.7, t * 0.6)) * 0.4;
		rays = 0.25 + 1.1 * pow(rays, 2.2);
		// Waves of brightness run through it.
		float surge = 0.45 + 0.55 * smoothstep(0.2, 0.9, noise(vec2(along * 0.6 - t * 0.55, t * 0.08)));
		// In scant displays only stretches of the band glow.
		float gaps = smoothstep(0.5 - amount, 1.25 - amount, noise(vec2(p.x * 0.25 + t * 0.02, 40.0)));
		light.x = band * rays * surge * gaps;
	}
	float far = 0.55 * smoothstep(0.25, 0.85, amount);
	if (far > 0.0) {
		float wave2 = (fbm(vec2(p.x * 0.17 - t * 0.02 + 11.0, t * 0.017 + 5.0)) - 0.5) * 4.0;
		float d2 = p.y + distance_out + 2.3 - wave2;
		float band2 = exp(-d2 * d2 * (d2 > 0.0 ? 9.0 : 1.8));
		if (band2 > 0.003) {
			float rays2 = 0.35 + 0.9 * pow(noise(vec2(p.x * 9.0 - t * 0.5, 3.0)), 2.0);
			light.y = band2 * rays2 * far;
		}
	}
	return light;
}

void fragment() {
	// Narrow screens see a little more to the sides.
	float wide = aspect < 1.0 ? 1.4 : 1.0;
	vec3 dir = normalize(vec3((UV.x - 0.5) * aspect * 1.7 * wide, (0.5 - UV.y + lower) * 1.7, -1.0));
	vec3 light = vec3(0.0);
	if (dir.y > 0.01) {
		// A different start per pixel hides the layers.
		float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		vec3 middle = mix(low_color, high_color, 0.32);
		vec3 top = mix(high_color, vec3(0.75, 0.12, 0.25), 0.65);
		for (int i = 0; i < STEPS; i++) {
			float layer = (float(i) + jitter) / float(STEPS);
			vec2 p = dir.xz * ((1.0 + layer * layer * height) / dir.y);
			vec2 c = curtain(p, time);
			vec3 tint = layer < 0.25 ? mix(low_color, middle, layer / 0.25)
					: layer < 0.6 ? mix(middle, high_color, (layer - 0.25) / 0.35)
					: mix(high_color, top, (layer - 0.6) / 0.4);
			light += tint * (c.x + c.y * 0.8) * exp(-layer * 3.2);
		}
		// Far away the curtain is seen through more air.
		light *= 3.0 / float(STEPS) * smoothstep(0.03, 0.32, dir.y) * strength;
	}
	COLOR = vec4(pow(min(light, vec3(1.0)), vec3(1.0 / 2.2)), 1.0);
}
