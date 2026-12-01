class_name LandingSound
extends Node
## The bus coming in to a planet. As it starts to park
## ([signal FrameshiftBus.parking_started]), [member sound] plays, and [constant JINGLE_BEATS]
## beats into it [member jingle], or in its place the biggest success earned by then
## ([SuccessSound]), as by a quest done as the bus docks. One earned after that takes the
## jingle's place from there. The two are stingers ([method Audio.hold_stingers]), so one of
## them is heard at a time.

## How far into [member sound] the jingle comes, in beats of the music's tempo
## ([constant Audio.MUSIC_BPM]).
const JINGLE_BEATS := 3.0
## The jingle's rank among the stingers: below every success.
const JINGLE_RANK := -1

## The landing, which leaves room for the jingle.
@export var sound: AudioStream
@export var jingle: AudioStream
## The bus whose parking it follows.
@export var bus: FrameshiftBus


func _ready() -> void:
	bus.parking_started.connect(_on_parking_started)


func _on_parking_started() -> void:
	Audio.play_sfx(sound)
	Audio.hold_stingers(JINGLE_BEATS * 60.0 / Audio.MUSIC_BPM, jingle, JINGLE_RANK)
