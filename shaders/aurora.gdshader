shader_type canvas_item;
render_mode unshaded;

// Northern lights: glowing curtains hanging high above a viewer who looks up at
// a low angle. Every pixel marches upwards through the glowing layer of air. The
// curtains depend only on the position on the ground plan, so marching smears
// them into the tall vertical rays of a real aurora.
//
// Drawn small and stored as a square root, which keeps dark gradients smooth in
// 8 bits. sky.gdshader squares it again.

const int STEPS = 82;

uniform sampler2D noise_map : repeat_enable, filter_linear;
uniform float aspect = 1.78;
uniform float time;
uniform float intensity = 0.0;
uniform vec2 offset;
uniform float heading;
uniform float stretch = 1.0;
uniform float height = 1.0;
uniform float sharpness = 1.0;
// 0 = a lone band on a dark sky, 1 = curtains all over it.
uniform float amount = 0.5;
// How far away the curtains go on. Distant ones hang lower on the screen, so this
// decides how far down from the top edge the lights come.
uniform float reach = 9.0;
uniform vec3 low_color;
uniform vec3 middle_color;
uniform vec3 high_color;

// Brightness of the curtains above one point of the ground plan.
float curtains(vec2 p) {
	vec4 slow = textureLod(noise_map, p * 0.021 + vec2(time * 0.00050, -time * 0.00035), 0.0);
	vec2 warped = p + (slow.xy - 0.5) * 5.0;
	vec4 folds = textureLod(noise_map, warped * 0.034 + vec2(-time * 0.00085, time * 0.0006), 0.0);
	// Contour lines of smooth noise make long, winding, folded sheets.
	float field = folds.x + (folds.y - 0.5) * 0.16;
	float distance_to_sheet = abs(field - 0.5);
	float sheet = exp(-distance_to_sheet * 46.0 * sharpness);
	// Rich displays have more sheets beside the main one.
	float distance_to_second = min(abs(field - 0.36), abs(field - 0.64));
	sheet += exp(-distance_to_second * 46.0 * sharpness) * smoothstep(0.45, 1.0, amount) * 0.8;
	float veil = exp(-distance_to_sheet * 9.0) * mix(0.05, 0.14, amount);
	// Fine rays inside the sheets drift sideways and flicker.
	float rays = textureLod(noise_map, warped * 0.42 + vec2(time * 0.0065, 0.0), 0.0).z;
	rays = mix(0.35, 1.5, smoothstep(0.25, 0.75, rays));
	// Whole regions brighten and fade.
	float threshold = mix(0.42, 0.16, amount);
	float activity = smoothstep(threshold, threshold + 0.3, textureLod(noise_map, p * 0.013 + vec2(time * 0.0016, 0.3), 0.0).w);
	return (sheet * rays + veil) * (mix(0.22, 0.45, amount) + activity);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * aspect, 0.5 - UV.y);
	vec3 ray = normalize(vec3(p.x, max(p.y + 0.35, 0.04), 1.15));
	float c = cos(heading);
	float s = sin(heading);

	// Below the lights there is nothing to add up.
	bool empty = ray.z * 4.0 / ray.y > reach * 1.1;

	// A different start per pixel hides the steps of the march.
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 light = vec3(0.0);
	for (int i = 0; i < STEPS; i++) {
		if (empty) {
			break;
		}
		float h = (float(i) + jitter) / float(STEPS);
		// Finer steps near the lower edge, where the detail is.
		h = h * (0.45 + 0.55 * h);
		vec3 at = ray * (4.0 + h * 3.4 * height) / ray.y;
		// The rest of the ray is beyond the farthest curtains.
		if (at.z > reach * 1.1) {
			break;
		}
		vec2 ground = vec2(c * at.x - s * at.z, s * at.x + c * at.z);
		ground *= 1.7;
		ground.x *= stretch;
		// A crisp lower edge and a long fade upwards.
		float profile = smoothstep(0.0, 0.05, h) * exp(-h * 3.6);
		vec3 tint = mix(low_color, middle_color, smoothstep(0.05, 0.42, h));
		tint = mix(tint, high_color, smoothstep(0.35, 0.9, h));
		profile *= 1.0 - smoothstep(reach * 0.65, reach * 1.1, at.z);
		float step_size = 0.45 + 1.1 * h;
		light += tint * curtains(ground + offset) * profile * step_size;
	}
	light *= 17.0 / float(STEPS);
	light = 1.0 - exp(-light * intensity);
	COLOR = vec4(sqrt(light), 1.0);
}
