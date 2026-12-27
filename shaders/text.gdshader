shader_type canvas_item;
render_mode unshaded;

// The letters are black. Only a flare that sinks in front of them lights their faces.

const int LIGHTS = 12;

uniform vec4 light_pos[LIGHTS]; // xy screen position, z radius, w how much it lights the text
uniform vec4 light_color[LIGHTS];
uniform int light_count = 0;

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec3 light = vec3(0.0);
	for (int i = 0; i < light_count; i++) {
		// A smaller pool of light than on the sky.
		vec2 d = (place - light_pos[i].xy) / max(light_pos[i].z * 0.5, 1.0);
		float a = 1.0 / (1.0 + dot(d, d) * 3.0);
		light += light_color[i].rgb * a * a * light_pos[i].w;
	}
	COLOR.rgb += light * 0.9;
}
