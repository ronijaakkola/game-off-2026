class_name SystemMusic
extends Node
## Plays the music of the star system the bus works in ([member StarSystem.music]): as the
## game scene starts, and again as the bus crosses into another system, where the track
## playing fades out as the new one fades in. The music is muffled as the star chart pulls
## back, as much as it has, and clears as it closes in again ([method Audio.set_view_muffle]).
## While an unstable star's swell is high, a track with a version with effects fades over to
## it, and back as the swell goes down ([method Audio.set_music_fx]).

## Seconds one track fades out and the next in over.
const FADE_SECONDS := 2.0
## The version with effects is heard while the swell ([method StarSystem.get_swell]) is at
## this or more.
const FX_SWELL := 0.5
## Seconds of the game the change to it, or back from it, takes: about 3 s by the clock, as
## the game runs a little slow ([constant SolarSystem.PACE]).
const FX_FADE_SECONDS := 4.0 * 60.0 / 88.0

@export var star_map: StarMap
@export var star_chart: StarChart


func _ready() -> void:
	star_map.changed.connect(_play)
	_play()


# The muffle follows the zoom, but no faster than a call's muffle comes and goes, so a
# chart that cuts under Reduce motion still eases the music.
func _process(delta: float) -> void:
	var muffle := Audio.get_view_muffle()
	var target := star_chart.get_progress()
	var seconds := Audio.MUFFLE_IN_SECONDS if target > muffle else Audio.MUFFLE_OUT_SECONDS
	Audio.set_view_muffle(move_toward(muffle, target, delta / seconds))
	var fx := 1.0 if star_map.get_current().get_swell() >= FX_SWELL else 0.0
	Audio.set_music_fx(move_toward(Audio.get_music_fx(), fx, delta / FX_FADE_SECONDS))


# Leaving the game from the open chart doesn't take the muffle to the menu.
func _exit_tree() -> void:
	Audio.set_view_muffle(0.0)


# The map changes without the bus moving too, and asking for the track already playing
# does nothing.
func _play() -> void:
	var music := star_map.get_current().music
	if not music.is_empty():
		Audio.late_music.play(music, FADE_SECONDS)
