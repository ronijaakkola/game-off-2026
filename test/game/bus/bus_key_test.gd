extends GdUnitTestSuite
## A bus key worked by its hotkey.


# The hotkey plays no click of its own: the key's button_down does, as for every button
# ([ButtonSounds]). A second one from the hotkey's handler would double it.
func test_a_hotkey_press_sinks_the_cap_and_clicks_once() -> void:
	var key: BusKey = auto_free(BusKey.new())
	add_child(key)
	var sounds: ButtonSounds
	for child: Node in Feedback.get_children():
		if child is ButtonSounds:
			sounds = child
	var before := sounds._next

	key.press_hotkey()
	assert_bool(key._is_down()).is_true()
	assert_int(posmod(sounds._next - before, ButtonSounds.PLAYERS)).is_equal(1)

	key.release_hotkey()
	assert_bool(key._is_down()).is_false()
	assert_int(posmod(sounds._next - before, ButtonSounds.PLAYERS)).is_equal(1)
