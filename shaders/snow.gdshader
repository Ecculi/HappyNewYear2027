shader_type canvas_item;
render_mode blend_mix, unshaded, skip_vertex_transform;

// Snowflakes floating down. The place of a flake at any moment follows from its
// random numbers. Instance layout, see scripts/snow.gd:
//   MODEL_MATRIX[0].xy  nearness, order of appearing
//   MODEL_MATRIX[1].xy  random numbers    MODEL_MATRIX[3].xy  start place (0..1)
//   INSTANCE_CUSTOM     random numbers

const int LIGHTS = 12;

uniform vec2 view = vec2(1280.0, 720.0);
uniform float view_scale = 1.0;
uniform float time;
uniform float amount = 1.0;
uniform vec4 light_pos[LIGHTS]; // xy screen position, z radius
uniform vec4 light_color[LIGHTS];
uniform int light_count = 0;

varying vec2 v_uv;
varying flat vec4 v_color;
varying flat vec2 v_shape;

void vertex() {
	float near = MODEL_MATRIX[0].x;
	vec2 random = MODEL_MATRIX[1].xy;
	vec4 more = INSTANCE_CUSTOM;
	v_uv = VERTEX;
	v_shape = vec2(more.x * 6.28, near);
	v_color = vec4(0.0);
	// Flakes join and leave one by one as the snowfall grows and ends.
	float shown = smoothstep(0.0, 0.12, amount * 1.12 - MODEL_MATRIX[0].y);
	if (shown <= 0.0) {
		VERTEX = vec2(-1.0e5);
	} else {
		float zoom = mix(0.35, 1.5, near) * view_scale;
		vec2 area = view + 80.0 * view_scale;
		// Light flakes hang in the air longer. The wind is the same for all and changes slowly.
		float fall = mix(38.0, 62.0, random.x) * zoom;
		float wind = (time * 9.0 + 55.0 * sin(time * 0.071) + 24.0 * sin(time * 0.19 + 1.3)) * zoom;
		vec2 place = MODEL_MATRIX[3].xy * area + vec2(wind, fall * time);
		// Each one swings from side to side in its own rhythm and slows down at the turns.
		float a = time * mix(0.5, 1.1, random.y) + more.y * 6.28;
		float b = time * mix(1.3, 2.4, more.x) + more.z * 6.28;
		place += vec2(sin(a) * 26.0 + sin(b) * 6.0, sin(a * 2.0) * 5.0 + cos(b) * 2.0) * zoom;
		place = mod(place, area) - 40.0 * view_scale;

		vec3 light = vec3(0.50, 0.54, 0.63);
		for (int i = 0; i < light_count; i++) {
			vec2 d = (place - light_pos[i].xy) / max(light_pos[i].z, 1.0);
			float s = 1.0 / (1.0 + dot(d, d) * 3.0);
			vec3 c = light_color[i].rgb;
			light += mix(c, vec3(max(c.r, max(c.g, c.b))), 0.4) * s * 0.8;
		}
		// A tumbling flake catches the light now and then.
		float tumble = 0.78 + 0.22 * sin(time * mix(1.0, 3.2, more.w) + more.z * 6.28);
		float size = mix(2.0, 10.0, near * near) * mix(0.75, 1.3, more.w) * view_scale;
		float visible = max(size, 1.3);
		// What is too small to draw becomes fainter instead; close flakes are out of focus.
		float alpha = mix(0.85, 0.34, smoothstep(0.35, 1.0, near)) * (size / visible) * (size / visible);
		v_color = vec4(min(light, vec3(1.1)) * tumble, alpha * shown);
		VERTEX = place + VERTEX * visible;
	}
}

void fragment() {
	// Uneven clumps rather than perfect discs.
	float angle = atan(v_uv.y, v_uv.x);
	float edge = 0.88 + 0.05 * sin(angle * 2.0 + v_shape.x) + 0.05 * sin(angle * 5.0 - v_shape.x * 2.0);
	float r = length(v_uv) / edge;
	float soft = mix(0.6, 0.95, v_shape.y);
	COLOR = vec4(v_color.rgb, v_color.a * (1.0 - smoothstep(1.0 - soft, 1.0, r)));
}
