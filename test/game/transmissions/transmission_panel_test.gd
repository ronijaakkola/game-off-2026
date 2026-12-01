extends GdUnitTestSuite
## Answering a transmission from code, as a balance run does, accepts and lets the game run
## again.

const SCENE := "res://game/transmissions/transmission_panel.tscn"
const PauseProofWait := preload("res://test/support/pause_proof_wait.gd")

var _window_size: Vector2i


func before() -> void:
	# Headless, the window is 64×64 and the canvas_items stretch would scale every click.
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1152, 648)


func after() -> void:
	get_tree().root.size = _window_size


func after_test() -> void:
	get_tree().paused = false


func test_accept_answers_yes_and_unpauses() -> void:
	var runner := scene_runner(SCENE)
	var panel := runner.scene() as TransmissionPanel
	var call := Transmission.from_boss()
	call.text = "Hello."
	panel.open(call)
	assert_bool(get_tree().paused).is_true()
	var answers: Array[bool] = []
	panel.answered.connect(func(accepted: bool) -> void: answers.append(accepted))
	panel.accept()
	var answered := await PauseProofWait.for_signal(panel.answered, 3000)
	assert_bool(answered).override_failure_message("The transmission never closed").is_true()
	if is_failure():
		return
	assert_array(answers).contains_exactly([true])
	assert_bool(get_tree().paused).is_false()


# Closed while the caller talks, as a skipped tutorial closes The Boss's call, the caller
# falls quiet: the text stops coming and the voice stops with it.
func test_close_while_talking_stops_the_voice() -> void:
	var runner := scene_runner(SCENE)
	var panel := runner.scene() as TransmissionPanel
	var call := Transmission.from_boss()
	call.text = TutorialCall.FIRST_TEXT
	panel.open(call)
	await runner.simulate_frames(60, 30)
	var message := runner.find_child("Message") as RichTextLabel
	assert_int(message.visible_characters).is_greater(0)
	panel.close()
	var answered := await PauseProofWait.for_signal(panel.answered, 3000)
	assert_bool(answered).override_failure_message("The transmission never closed").is_true()
	if is_failure():
		return
	var shown := message.visible_characters
	await runner.simulate_frames(60, 30)
	assert_int(message.visible_characters).is_equal(shown)
	for player: AudioStreamPlayer in panel.get_voice().find_children(
		"", "AudioStreamPlayer", true, false
	):
		assert_bool(player.playing).is_false()


func test_a_transmission_with_more_to_come_stays_open_until_the_last_is_answered() -> void:
	var runner := scene_runner(SCENE)
	var panel := runner.scene() as TransmissionPanel
	var call := Transmission.from_boss()
	call.text = "First."
	call.then = Transmission.from_boss()
	call.then.text = "Second."
	var answers: Array[bool] = []
	panel.answered.connect(func(accepted: bool) -> void: answers.append(accepted))
	panel.open(call)
	panel.skip()

	panel.accept()
	var message := runner.find_child("Message") as RichTextLabel
	var said := await PauseProofWait.for_condition(
		func() -> bool: return message.get_parsed_text() == "Second.", 3000
	)

	assert_bool(said).override_failure_message("The second part never came").is_true()
	if is_failure():
		return
	assert_bool(panel.is_open()).is_true()
	assert_bool(get_tree().paused).is_true()
	assert_array(answers).is_empty()
	panel.skip()
	panel.accept()
	var answered := await PauseProofWait.for_signal(panel.answered, 3000)
	assert_bool(answered).override_failure_message("The transmission never closed").is_true()
	if is_failure():
		return
	assert_array(answers).contains_exactly([true])
	assert_bool(get_tree().paused).is_false()


# The caller talks through the next part too, after saying the first one out in full: the
# words the first part's blips covered don't keep the next part's words quiet. The voice
# times its clips by the clock, so this runs at the game's own pace.
func test_the_caller_talks_through_the_next_part_after_the_first_is_said_out() -> void:
	var runner := scene_runner(SCENE)
	var panel := runner.scene() as TransmissionPanel
	var call := Transmission.from_boss()
	call.text = "Hello there, driver."
	call.then = Transmission.from_boss()
	call.then.text = "Now listen."
	# The boss's voice with the chances taken out, so only the words' blips sound.
	var voice := panel.get_voice()
	var steady := voice.voices[call.race].duplicate() as Voice
	steady.start_long_chance = 0.0
	steady.pause_long_chance = 0.0
	voice.voices[call.race] = steady
	panel.open(call)
	var message := runner.find_child("Message") as RichTextLabel
	var said_out := await _in_real_time(func() -> bool: return message.visible_characters == -1)
	assert_bool(said_out).override_failure_message("The first part never finished").is_true()
	if is_failure():
		return

	panel.accept()
	var next_text := call.then.text
	var started := await _in_real_time(
		func() -> bool: return message.get_parsed_text() == next_text
	)
	assert_bool(started).override_failure_message("The second part never came").is_true()
	if is_failure():
		return
	var since := Time.get_ticks_msec() / 1000.0
	var talked := await _in_real_time(func() -> bool: return voice._ends.max() > since)

	assert_bool(talked).override_failure_message("The caller fell silent").is_true()


# Waits up to 5 s for [param condition], holding the frames to the clock: each is due its
# delta after the one before, so a sleep that runs long is made up on the next ones. A
# fixed sleep a frame falls behind the clock with Windows' coarse timer, which turns a
# 16 ms sleep into one of about 30 ms.
func _in_real_time(condition: Callable) -> bool:
	var due := Time.get_ticks_usec()
	var deadline := due + 5000000
	while not condition.call() and Time.get_ticks_usec() < deadline:
		await get_tree().process_frame
		due += int(get_process_delta_time() * 1000000.0)
		while Time.get_ticks_usec() < due:
			OS.delay_msec(1)
	return condition.call()


func test_a_caller_in_the_dark_says_their_opening_first_and_ends_in_the_light() -> void:
	var runner := scene_runner(SCENE)
	var panel := runner.scene() as TransmissionPanel
	var call := Transmission.from_boss()
	call.opening = "Well."
	call.text = "Hello."
	panel.open(call)
	var eyes := func() -> Array:
		var shown: Array[Node] = []
		for portrait: Node in runner.find_child("Talk").get_children():
			if (portrait as Node3D).visible and not portrait.is_queued_for_deletion():
				shown.append_array((portrait as AlienPortrait).eyes.filter(_is_shown))
		return shown
	assert_array(eyes.call()).is_empty()

	panel.skip()
	var lit := await PauseProofWait.for_condition(
		func() -> bool: return not (eyes.call() as Array).is_empty(), 3000
	)

	assert_bool(lit).override_failure_message("The lights never came on").is_true()
	var message := runner.find_child("Message") as RichTextLabel
	assert_str(message.get_parsed_text()).is_equal("Well. Hello.")


func _is_shown(eye: MeshInstance3D) -> bool:
	return eye.visible


# Godot's own moving effects don't heed Reduce motion, so under it the panel leaves them out
# and keeps the words; the game's own effects hold still by themselves and stay.
func test_reduce_motion_leaves_out_the_moving_effects() -> void:
	var reduce_motion := Settings.reduce_motion
	Settings.reduce_motion = true
	var runner := scene_runner(SCENE)
	var panel := runner.scene() as TransmissionPanel
	var call := Transmission.from_boss()
	call.text = "[shake rate=20 level=5]Now[/shake], [wave]resource[/wave]. [shout]Go[/shout]."
	panel.open(call)
	var message := panel.find_child("Message") as RichTextLabel
	Settings.reduce_motion = reduce_motion
	assert_str(message.text).is_equal("Now, resource. [shout]Go[/shout].")


# The promotion's call shows its tag beside the caller's name, at once when the player
# skips ahead, and a call after it that is no promotion shows none.
func test_promotion_shows_its_tag_and_other_calls_do_not() -> void:
	var runner := scene_runner(SCENE)
	var panel := runner.scene() as TransmissionPanel
	var tag := runner.find_child("PromotionTag") as Control
	var call := Transmission.from_boss()
	call.text = "Hello."
	call.promotion = true
	panel.open(call)
	panel.skip()
	assert_bool(tag.is_visible_in_tree()).is_true()
	assert_float(tag.modulate.a).is_equal(1.0)
	panel.accept()
	var answered := await PauseProofWait.for_signal(panel.answered, 3000)
	assert_bool(answered).override_failure_message("The transmission never closed").is_true()
	if is_failure():
		return
	var plain := Transmission.from_boss()
	plain.text = "Hello."
	panel.open(plain)
	assert_bool(tag.is_visible_in_tree()).is_false()
