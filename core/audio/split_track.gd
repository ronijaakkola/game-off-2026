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
## [br]It names its clips' files and loads each when first asked for it, because a web
## build fetches some tracks' files after it has started ([MusicPack]): until they are in,
## [method has_files] is false and the clips are null.

## The clips' files, as [code]res://[/code] paths.
@export var intro_path := ""
@export var loop_path := ""
## Seconds into the track its loop starts.
@export var loop_point := 0.0
## Its version with effects, cut the same way from audio of the same length, or none.
@export var fx: SplitTrack

## The clips, or null while their files aren't in.
var intro: AudioStream:
	get:
		if not intro and ResourceLoader.exists(intro_path):
			intro = load(intro_path)
		return intro
var loop: AudioStream:
	get:
		if not loop and ResourceLoader.exists(loop_path):
			loop = load(loop_path)
		return loop


## Whether its clips' files, and its version with effects', are there to load.
func has_files() -> bool:
	if not ResourceLoader.exists(intro_path) or not ResourceLoader.exists(loop_path):
		return false
	return fx == null or fx.has_files()


## Its clips and its version with effects', in [enum MusicDeck.Part] order, with null for
## those of a version it doesn't have.
func get_parts() -> Array[AudioStream]:
	var fx_intro: AudioStream = fx.intro if fx else null
	var fx_loop: AudioStream = fx.loop if fx else null
	return [intro, fx_intro, loop, fx_loop]


# The whole track's, as if it were one file.
func _get_length() -> float:
	return loop_point + loop.get_length() if loop else 0.0
