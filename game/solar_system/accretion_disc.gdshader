shader_type spatial;
// The glowing disc of matter round a black hole, drawn on the orbit plane: brightest at
// its inner edge and fading out to nothing at the rim, with streaks wound round the hole
// that turn slowly. Added on top, so it lightens what is behind it. A touch of dither
// keeps the fade from banding, as there is no debanding on the web.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 inner_color : source_color = vec3(1.0, 0.96, 0.85);
uniform vec3 outer_color : source_color = vec3(1.0, 0.82, 0.5);
// Where the disc starts, as a share of the quad's half-width.
uniform float inner_radius : hint_range(0.0, 1.0) = 0.3;
uniform float brightness : hint_range(0.0, 2.0) = 1.0;
// How much darker the gaps between the streaks are.
uniform float streaks : hint_range(0.0, 1.0) = 0.6;
// How far the streaks wind round the hole toward the inner edge, in radians.
uniform float winding = 2.5;
// Radians a second the disc turns. 0 holds it still.
uniform float turn_speed = 0.12;
// How much of that turn shows, from 0 (still, as under Reduce motion) to 1.
uniform float motion : hint_range(0.0, 1.0) = 1.0;

float dither(vec2 pixel) {
	return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715)))) - 0.5;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Smooth value noise, from 0 to 1.
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Turns p by angle radians round the centre.
vec2 turned(vec2 p, float angle) {
	return mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * p;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float width = max(fwidth(r), 1e-4);
	float t = clamp((r - inner_radius) / (1.0 - inner_radius), 0.0, 1.0);
	float fall = pow(1.0 - t, 1.8) * smoothstep(inner_radius - width, inner_radius + width, r);
	// Wound tighter toward the hole, so round noise stretches into arcs.
	vec2 q = turned(p, winding / (0.25 + r) + TIME * turn_speed * motion);
	float n = noise(q * 5.0) * 0.6 + noise(q * 11.0 + vec2(3.7, 1.3)) * 0.4;
	float streak = mix(1.0, smoothstep(0.3, 0.7, n), streaks);
	ALBEDO = mix(outer_color, inner_color, fall);
	ALPHA = clamp(fall * streak * brightness + dither(FRAGCOORD.xy) / 255.0, 0.0, 1.0);
}
