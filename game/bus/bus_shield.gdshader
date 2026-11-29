// The bus's shield: a pale bubble, faint in its middle and bright at its rim, as glass
// seen edge on. Unshaded and lit by nothing, as every material in the game is.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 color : source_color = vec4(0.62, 0.86, 1.0, 1.0);
// How solid it is, from 0 (gone) to 1, as it closes and opens.
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
// How much it dims now, from 0 to 1, as it flickers before dropping.
uniform float flicker : hint_range(0.0, 1.0) = 0.0;
uniform float fill : hint_range(0.0, 1.0) = 0.1;
uniform float rim_power : hint_range(0.5, 8.0) = 2.5;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	ALBEDO = color.rgb;
	ALPHA = mix(fill, 0.9, rim) * opacity * (1.0 - 0.7 * flicker);
}
