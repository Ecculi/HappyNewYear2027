shader_type canvas_item;
render_mode unshaded;

// Santa is bright enough to stand out and picks up the colours of the bursts.
// The light falloff is the same as in sky.gdshader.

const int LIGHTS = 12;

uniform vec4 light_pos[LIGHTS];
uniform vec4 light_color[LIGHTS];
uniform int light_count = 0;

varying vec2 screen;

void vertex() {
	screen = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec3 light = vec3(0.88, 0.90, 0.98);
	for (int i = 0; i < light_count; i++) {
		vec2 d = (screen - light_pos[i].xy) / max(light_pos[i].z, 1.0);
		float a = 1.0 / (1.0 + dot(d, d) * 3.0);
		// Some white keeps the drawing's own colours alive in saturated light.
		vec3 c = light_color[i].rgb;
		light += mix(c, vec3(max(c.r, max(c.g, c.b))), 0.35) * a * 1.3;
	}
	COLOR.rgb *= min(light, vec3(1.5));
}
