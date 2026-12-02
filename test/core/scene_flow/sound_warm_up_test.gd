extends GdUnitTestSuite

const PARK := preload("res://game/bus/arrival.ogg")
const FLYING := preload("res://game/bus/flying.ogg")
const PICKUP := preload("res://game/capsules/pickup.ogg")
const FUEL := preload("res://game/solar_system/fuel.ogg")
const TRACK := preload("res://ui/audio/bgm1.tres")
const TRACK_LOOP := preload("res://ui/audio/bgm1/loop.ogg")
## A node that keeps its sounds as the game's scripts do: in a variable, an array and a
## constant, beside music and things that are no sound.
const KEEPER := """extends Node
const PICKUP := preload("res://game/capsules/pickup.ogg")
const NAME := "keeper"
var sound: AudioStream = preload("res://game/bus/arrival.ogg")
var several: Array[AudioStream] = [preload("res://game/bus/flying.ogg"), null]
var music: AudioStream = preload("res://ui/audio/bgm1.tres")
var loop: AudioStream = preload("res://ui/audio/bgm1/loop.ogg")
var freed := Node.new()


func _init() -> void:
	freed.free()
"""

var _scene: Node


func before_test() -> void:
	_scene = auto_free(Node.new())
	add_child(_scene)


func test_finds_the_sounds_a_script_keeps() -> void:
	_keeper()

	assert_array(SoundWarmUp.find(_scene)).contains_exactly_in_any_order([PARK, FLYING, PICKUP])


func test_leaves_music_out() -> void:
	_keeper()

	var clips := SoundWarmUp.find(_scene)

	assert_array(clips).not_contains([TRACK, TRACK_LOOP])


func test_finds_a_player_s_sound_even_made_in_code() -> void:
	var player := AudioStreamPlayer.new()
	player.stream = FUEL
	_scene.add_child(player, false, Node.INTERNAL_MODE_BACK)

	assert_array(SoundWarmUp.find(_scene)).contains_exactly([FUEL])


func test_a_sound_held_twice_is_found_once() -> void:
	_keeper()
	var player := AudioStreamPlayer.new()
	player.stream = PARK
	_scene.add_child(player)

	assert_array(SoundWarmUp.find(_scene)).contains_exactly_in_any_order([PARK, FLYING, PICKUP])


func test_stops_at_the_most_one_scene_decodes() -> void:
	# Each copy is a clip of its own, as every clip in the mixer is.
	var seconds := 0.0
	while seconds <= SoundWarmUp.MAX_TOTAL_SECONDS:
		var player := AudioStreamPlayer.new()
		player.stream = PARK.duplicate()
		_scene.add_child(player)
		seconds += PARK.get_length()

	var found := 0.0
	for clip: AudioStream in SoundWarmUp.find(_scene):
		found += clip.get_length()

	assert_float(found).is_greater(0.0).is_less_equal(SoundWarmUp.MAX_TOTAL_SECONDS)


func _keeper() -> Node:
	var script := GDScript.new()
	script.source_code = KEEPER
	script.reload()
	var keeper := Node.new()
	keeper.set_script(script)
	_scene.add_child(keeper)
	return keeper
