shader_type canvas_item;
render_mode unshaded;

// The snow lying on the letters, lit by the bursts like the flakes in snow.gdshader.

const int LIGHTS = 12;

uniform sampler2D map : filter_linear, repeat_disable;
uniform vec2 view = vec2(1280.0, 720.0);
// 0 = bare letters, 1 = the deepest snow.
uniform float cover = 0.0;
uniform vec4 light_pos[LIGHTS]; // xy screen position, z radius
uniform vec4 light_color[LIGHTS];
uniform int light_count = 0;

void fragment() {
	float value = texture(map, UV).r;
	float edge = 1.0 - 0.5 * cover;
	float soft = clamp(fwidth(value), 0.004, 0.08);
	float alpha = smoothstep(edge - soft * 0.5, edge + soft * 0.5, value) * smoothstep(0.0, 0.06, cover);
	if (alpha > 0.0) {
		vec2 p = UV * view;
		vec3 light = vec3(0.34, 0.37, 0.46);
		for (int i = 0; i < light_count; i++) {
			vec2 d = (p - light_pos[i].xy) / max(light_pos[i].z, 1.0);
			float s = 1.0 / (1.0 + dot(d, d) * 3.0);
			vec3 c = light_color[i].rgb;
			light += mix(c, vec3(max(c.r, max(c.g, c.b))), 0.4) * s * 0.8;
		}
		// Bluish shade at the bottom, the bright crust on top.
		float up = clamp((1.0 - value) / max(1.0 - edge, 0.01), 0.0, 1.0);
		light *= mix(vec3(0.62, 0.68, 0.82), vec3(1.0), up);
		COLOR = vec4(min(light, vec3(1.1)), alpha * 0.96);
	} else {
		COLOR = vec4(0.0);
	}
}
