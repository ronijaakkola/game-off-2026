// The bus's shield: a pale bubble with both its walls drawn, the far one fainter, bright at
// its rim and toward its top, with soft clouds drifting over it. It closes and opens along
// a ragged, glowing edge. Unshaded and lit by nothing, as every material in the game is.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.62, 0.86, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.92, 0.98, 1.0, 1.0);
// How much of it has closed, from 0 (gone) to 1 (whole).
uniform float raised : hint_range(0.0, 1.0) = 1.0;
// How far the edge follows the bubble's height, bottom first, over the noise: 0 opens holes
// all over it, 1 is a level line climbing it.
uniform float sweep : hint_range(0.0, 1.0) = 0.7;
// How solid it is, for fading it whole under Reduce motion.
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float fill : hint_range(0.0, 1.0) = 0.08;
uniform float rim_power : hint_range(0.5, 8.0) = 2.5;
// How faint the far wall is beside the near one.
uniform float back_wall : hint_range(0.0, 1.0) = 0.45;
uniform float cloud_scale = 2.6;
uniform float cloud_speed = 0.12;
// Seconds the clouds have drifted for. The shield moves it on, and not the shader's own
// TIME, so that they hold where they are under Reduce motion.
uniform float drift_time = 0.0;
uniform float edge_scale = 5.0;
// How wide the glowing edge is, as a share of the way from gone to whole.
uniform float edge_width : hint_range(0.01, 0.5) = 0.12;

// The way out from the bubble's middle, on the mesh before it is squashed.
varying vec3 out_from_middle;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

// Smooth value noise, from 0 to 1.
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float bottom = mix(
		mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x),
		mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x),
		f.y
	);
	float top = mix(
		mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x),
		mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x),
		f.y
	);
	return mix(bottom, top, f.z);
}

void vertex() {
	out_from_middle = normalize(VERTEX);
}

void fragment() {
	vec3 out_way = normalize(out_from_middle);
	float height = out_way.y * 0.5 + 0.5;

	// Where this point falls in the order the bubble closes, against how far it has closed.
	float order = mix(noise(out_way * edge_scale), height, sweep);
	float closed = mix(-edge_width, 1.0 + edge_width, raised) - order;
	float shown = smoothstep(0.0, 0.03, closed);
	float edge = shown * (1.0 - smoothstep(0.0, edge_width, closed));

	float drift = drift_time * cloud_speed;
	float clouds = noise(out_way * cloud_scale + vec3(drift, -drift * 0.6, drift * 0.4));
	clouds = clouds * 0.6 + noise(out_way * cloud_scale * 2.3 - vec3(drift)) * 0.4;

	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), rim_power);
	float glass = fill * (0.5 + height) + smoothstep(0.45, 0.8, clouds) * 0.14;
	float wall = mix(glass, 0.9, rim) * (FRONT_FACING ? 1.0 : back_wall);

	ALBEDO = mix(color.rgb, edge_color.rgb, max(edge, rim * 0.5));
	ALPHA = clamp(max(wall, edge * 0.9) * shown, 0.0, 1.0) * opacity;
}
