shader_type canvas_item;
render_mode unshaded;

// Black sky whose thin smoke is lit by the bursts. This light is what reveals
// the silhouette of the black text. The light changes so slowly from place to place that it
// is enough to compute it at the corners of a grid (see Fireworks); only the smoke is
// computed for every pixel.

const int LIGHTS = 12;

uniform vec2 size;
uniform float view_scale = 1.0;
uniform float now;
uniform vec4 light_pos[LIGHTS]; // xy screen position, z radius
uniform vec4 light_color[LIGHTS];
uniform int light_count = 0;
// Smoke comes from a texture: noise computed from a hash showed seams on phones,
// whose GPUs round differently at the borders of the noise cells.
uniform sampler2D noise_map : repeat_enable, filter_linear;
uniform sampler2D aurora : filter_linear, repeat_disable;
uniform bool aurora_on = false;

varying vec3 light;

void vertex() {
	vec2 p = UV * size;
	light = vec3(0.0);
	for (int i = 0; i < light_count; i++) {
		vec2 d = (p - light_pos[i].xy) / max(light_pos[i].z, 1.0);
		float a = 1.0 / (1.0 + dot(d, d) * 3.0);
		light += light_color[i].rgb * a * a;
	}
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 p = UV * size;
	vec2 q = p / view_scale * 0.0006 + vec2(now * 0.0036, 0.0);
	float smoke = texture(noise_map, q).x * 0.64 + texture(noise_map, q * 2.1 + 0.37).y * 0.27
			+ texture(noise_map, q * 4.3 + 0.71).z * 0.09;
	vec3 c = light * (0.45 + 0.9 * smoke);
	if (aurora_on) {
		// Nine soft taps remove the per-pixel jitter of the march.
		vec2 texel = 1.0 / vec2(textureSize(aurora, 0));
		vec3 a = vec3(0.0);
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				a += texture(aurora, UV + vec2(float(x), float(y)) * texel).rgb;
			}
		}
		c += a / 9.0;
	}
	// Dither hides 8-bit banding in the dark gradients, but keep black black.
	c += (hash(p + fract(now) * 61.0) - 0.5) / 255.0 * step(0.002, max(c.r, max(c.g, c.b)));
	COLOR = vec4(c, 1.0);
}
