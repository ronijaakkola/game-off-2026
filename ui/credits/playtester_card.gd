class_name PlaytesterCard
extends Control
## One [Playtester] in the credits' grid: their portrait as a small print, tilted a little,
## over their name. The grid's studio renders the portrait and hands the card its picture
## ([method show_photo]). It comes up into its place from below and drops back out
## ([method rise]); under Reduce motion it fades there instead.

## Who it shows, once [method setup] has run.
var playtester: Playtester
## How far out it is, from 0 in its place to 1 gone.
var away := 0.0


## Shows [param tester]'s name and tilts and tints the print as theirs.
func setup(tester: Playtester) -> void:
	playtester = tester
	(%Name as Label).text = tester.display_name
	(%Frame as Control).rotation = deg_to_rad(-tester.tilt)
	var backdrop := (%Backdrop as ColorRect).material as ShaderMaterial
	backdrop.set_shader_parameter(&"backdrop_color", Race.BACKDROP_COLORS[tester.race])
	backdrop.set_shader_parameter(&"seed", tester.backdrop_seed)


## Shows [param photo], the render of their portrait, in the frame.
func show_photo(photo: Texture2D) -> void:
	(%Photo as TextureRect).texture = photo


## Puts the card [param out] of the way out: 0 in its place, 1 gone, [param drop] pixels
## down.
func rise(out: float, drop: float) -> void:
	away = out
	var body := %Body as Control
	body.visible = out < 1.0
	body.position.y = 0.0 if Settings.reduce_motion else out * drop
	body.modulate.a = 1.0 - out if Settings.reduce_motion else 1.0
