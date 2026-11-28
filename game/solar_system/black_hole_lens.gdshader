shader_type canvas_item;
// The bending of light round a black hole, over the finished 3D picture: each pixel shows
// what sits nearer the hole than it does, the more so the closer it is, so the sky, the
// orbit lines and the disc behind the hole wrap round it and the hole's dark sphere swells
// into its shadow. A thin bright ring marks the shadow's edge. The bending fades to nothing
// at the rect's edge, so there is no seam.
// Reads the screen with filter_linear, never the mipmap one (docs/web-constraints.md).

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
// The hole's dark sphere, as a share of the rect's half-width.
uniform float hole_radius : hint_range(0.0, 1.0) = 0.12;
// How hard the light bends. 0 leaves the picture as it is.
uniform float strength : hint_range(0.0, 10.0) = 3.0;
uniform vec4 ring_color : source_color = vec4(1.0, 0.88, 0.63, 1.0);
// The ring's width and the reach of its glow, as shares of the shadow's radius.
uniform float ring_width : hint_range(0.0, 0.5) = 0.05;
uniform float ring_glow : hint_range(0.0, 2.0) = 0.5;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = max(length(p), 1e-4);
	float fade = 1.0 - smoothstep(0.55, 1.0, r);
	float k = strength * hole_radius * hole_radius;
	// What shows at r sits at r - k / r: negative is the far side of the hole.
	float source_r = r - fade * k / r;
	// How far one unit of UV is in screen UV, so the shift lands on the right pixel.
	vec2 uv_scale = vec2(dFdx(SCREEN_UV.x) / dFdx(UV.x), dFdy(SCREEN_UV.y) / dFdy(UV.y));
	vec2 shift = p * (source_r / r - 1.0) * 0.5;
	vec3 color = texture(screen, SCREEN_UV + shift * uv_scale).rgb;
	// Where the dark sphere's edge shows once bent: the shadow's radius.
	float shadow = 0.5 * (hole_radius + sqrt(hole_radius * hole_radius + 4.0 * k));
	float width = max(fwidth(r), 1e-4);
	float d = (r - shadow) / shadow;
	float ring = 1.0 - smoothstep(ring_width - width / shadow, ring_width, abs(d));
	float glow = d > 0.0 ? pow(max(1.0 - d / max(ring_glow, 1e-4), 0.0), 3.0) * 0.35 : 0.0;
	float lit = step(1e-4, strength) * ring_color.a;
	// Nothing comes out of the shadow: without this the far side shows again inside it.
	color *= mix(1.0, smoothstep(-width / shadow, 0.0, d), lit);
	color += ring_color.rgb * (ring + glow) * lit;
	COLOR = vec4(color, 1.0);
}
