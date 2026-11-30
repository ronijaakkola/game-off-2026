extends GdUnitTestSuite
## The bus's flying sound, heard through the bus's own scene beside the music. Positions are
## the clip's and the music's own, in real time, so the waits are in real time too.

const BUS := "res://game/bus/bus.tscn"
const MUSIC := "res://ui/audio/bgm1.tres"
# Seconds the clip may be off the music: a frame and a mix, with room to spare.
const IN_TIME := 0.15
const WAIT_MS := 8000

var _bus: FrameshiftBus
var _sound: FlightSound
var _player: AudioStreamPlayer


func before_test() -> void:
	Audio.play_music(load(MUSIC) as AudioStream, 0.0)
	# Well into the first bar, so a clip that started with the bus would be far out of time.
	await _wait_for(
		func() -> bool:
			var to_start := Audio.seconds_to_beat(4.0)
			return to_start > 0.5 and to_start < 2.0
	)
	_bus = auto_free((load(BUS) as PackedScene).instantiate()) as FrameshiftBus
	add_child(_bus)
	_bus.set_process(false)
	_sound = _bus.get_node("FlightSound") as FlightSound
	_player = _sound.find_children("*", "AudioStreamPlayer", false, false)[0] as AudioStreamPlayer


func after_test() -> void:
	get_tree().paused = false
	Audio.stop_music(0.0)


func test_the_sound_is_heard_in_time_with_the_music() -> void:
	_bus.state = FrameshiftBus.State.FLYING
	await _wait_for(_is_heard)
	assert_float(_seconds_out_of_time()).is_less(IN_TIME)


func test_taking_off_turns_the_running_sound_up_without_starting_it_again() -> void:
	await _wait_for(func() -> bool: return _player.playing)
	var playback := _player.get_stream_playback()
	assert_float(_player.volume_linear).is_equal(0.0)
	_bus.state = FrameshiftBus.State.FLYING
	await _wait_for(_is_heard)
	assert_object(_player.get_stream_playback()).is_same(playback)


func test_a_pause_turns_the_sound_down_and_it_comes_back_in_time() -> void:
	_bus.state = FrameshiftBus.State.FLYING
	await _wait_for(_is_heard)
	get_tree().paused = true
	await _wait_for(func() -> bool: return _player.volume_linear == 0.0)
	get_tree().paused = false
	await _wait_for(_is_heard)
	assert_float(_seconds_out_of_time()).is_less(IN_TIME)


func test_a_towed_bus_is_silent_so_only_the_tow_ship_is_heard() -> void:
	_bus.state = FrameshiftBus.State.FLYING
	await _wait_for(_is_heard)

	var planet := auto_free(Planet.new()) as Planet
	_bus.tow_to(planet)

	await _wait_for(func() -> bool: return _player.volume_linear == 0.0)
	assert_bool(_sound.is_flying()).is_false()
	assert_int(_bus.state).is_equal(FrameshiftBus.State.FLYING)


func _is_heard() -> bool:
	return _player.playing and _player.volume_linear > 0.1


# Seconds between the clip's place and the music's place in as many beats as the clip is long.
func _seconds_out_of_time() -> float:
	var length := _player.stream.get_length()
	var music := length - Audio.seconds_to_beat(4.0)
	var apart := fposmod(_player.get_playback_position() - music, length)
	return minf(apart, length - apart)


# Waits in real time, which also goes on through a pause: the clips play by the clock, so each
# frame takes about as long as the fixed step it counts for.
func _wait_for(condition: Callable) -> void:
	var deadline := Time.get_ticks_msec() + WAIT_MS
	while not condition.call() and Time.get_ticks_msec() < deadline:
		OS.delay_msec(16)
		await get_tree().process_frame
	assert_bool(condition.call()).is_true()
