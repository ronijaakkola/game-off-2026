class_name SuccessSound
## The stepped success sounds, from a small success ([constant Step.ONE]) to a big one
## ([constant Step.FOUR]). Only one is heard at a time, and a smaller one never cuts off a
## bigger one ([method Audio.play_stinger]), so of the successes that land together the
## biggest is heard. As the bus lands they wait for the landing jingle's place, which the
## biggest takes ([LandingSound]).

enum Step { ONE, TWO, THREE, FOUR }

const SOUNDS: Array[AudioStream] = [
	preload("res://shared/sounds/success01.ogg"),
	preload("res://shared/sounds/success02.ogg"),
	preload("res://shared/sounds/success03.ogg"),
	preload("res://shared/sounds/success04.ogg"),
]


## Plays [param step]'s sound. With [param over_any] it cuts off a bigger one too, so what the
## player just did is always heard.
static func play(step: Step, over_any := false) -> void:
	Audio.play_stinger(SOUNDS[step], step, over_any)
