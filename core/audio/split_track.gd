class_name SplitTrack
extends AudioStream
## A music track cut into parts, as the web needs: it loops a clip only from where it was
## first played, never from a loop point (docs/web-constraints.md, Audio). It may have a
## version with effects ([member fx]), in step with it and with a level of its own. Hand it
## to [code]Audio.play_music()[/code], which plays it ([MusicDeck]); a player of its own
## can't. [member intro] is the track from its top to one beat past [member loop_point].
## [member loop] is the track from there to its end, turned round to loop from its own top
## while playing beside the intro: the track's last [member loop_point] seconds, then the
## rest from the loop point on. So [member loop_point] seconds in, it comes to the loop
## point, and for that beat the two hold the same audio. The part from the loop point on has
## to be longer than [member loop_point].

@export var intro: AudioStream
@export var loop: AudioStream
## Seconds into the track its loop starts.
@export var loop_point := 0.0
## Its version with effects, cut the same way from audio of the same length, or none.
@export var fx: SplitTrack


## Its clips and its version with effects', in [enum MusicDeck.Part] order, with null for
## those of a version it doesn't have.
func get_parts() -> Array[AudioStream]:
	var fx_intro: AudioStream = fx.intro if fx else null
	var fx_loop: AudioStream = fx.loop if fx else null
	return [intro, fx_intro, loop, fx_loop]


# The whole track's, as if it were one file.
func _get_length() -> float:
	return loop_point + loop.get_length() if loop else 0.0
