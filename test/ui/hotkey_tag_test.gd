extends GdUnitTestSuite
## The tag that names a button's hotkey.


func test_names_the_key_bound_to_its_action_and_hides_with_none() -> void:
	var tag: HotkeyTag = auto_free(HotkeyTag.new())
	assert_bool(tag.visible).is_false()

	tag.action = &"frameshift"
	assert_str(tag._text).is_equal("Space")
	assert_bool(tag.visible).is_true()
	var wide := tag.size.x

	tag.action = &"refuel"
	assert_str(tag._text).is_equal("F")
	# It takes the size that fits the name.
	assert_float(tag.size.x).is_less(wide)

	tag.action = &""
	assert_bool(tag.visible).is_false()
