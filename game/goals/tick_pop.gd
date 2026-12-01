class_name TickPop
extends RefCounted
## How a goal's or a quest's tick lands as it is met ([GoalRow], [QuestRow]): it grows into
## place from [constant FROM], overshooting a little, as a guide card's task tick does
## ([GuideTask]), while fading in. Under Reduce motion it only fades.

## The tick's size as it starts, as a share of its own, and the seconds it takes to grow
## into place and to fade in.
const FROM := 0.7
const SECONDS := 0.3
const FADE_SECONDS := 0.12


## Lands [param icon], already showing its tick, and returns the tween, for the row to kill
## before the next. It fades in from nothing, so the frame its container lays it out again
## at full size never shows.
static func play(icon: Control) -> Tween:
	icon.pivot_offset = icon.size * 0.5
	icon.modulate.a = 0.0
	var tween := icon.create_tween().set_parallel()
	tween.tween_property(icon, ^"modulate:a", 1.0, FADE_SECONDS)
	if not Settings.reduce_motion:
		icon.scale = Vector2.ONE * FROM
		(
			tween
			. tween_property(icon, ^"scale", Vector2.ONE, SECONDS)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_OUT)
		)
	return tween
