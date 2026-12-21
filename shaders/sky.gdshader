shader_type canvas_item;
render_mode unshaded;

// Black sky whose thin smoke is lit by the bursts. This light is what reveals
// the silhouette of the black text.

const int LIGHTS = 12;

uniform vec2 size;
uniform float view_scale = 1.0;
uniform float now;
uniform vec4 light_pos[LIGHTS]; // xy screen position, z radius
uniform vec4 light_color[LIGHTS];
uniform sampler2D aurora : filter_linear, repeat_disable;
uniform bool aurora_on = false;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * size;
	vec3 light = vec3(0.0);
	for (int i = 0; i < LIGHTS; i++) {
		vec2 d = (p - light_pos[i].xy) / max(light_pos[i].z, 1.0);
		float a = 1.0 / (1.0 + dot(d, d) * 3.0);
		light += light_color[i].rgb * a * a;
	}
	vec2 q = p / view_scale * 0.005 + vec2(now * 0.03, 0.0);
	float smoke = noise(q) * 0.55 + noise(q * 2.1 + 7.0) * 0.3 + noise(q * 4.3 + 3.0) * 0.15;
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
		a /= 9.0;
		c += a * a;
	}
	// Dither hides 8-bit banding in the dark gradients, but keep black black.
	c += (hash(p + fract(now) * 61.0) - 0.5) / 255.0 * step(0.002, max(c.r, max(c.g, c.b)));
	COLOR = vec4(c, 1.0);
}
