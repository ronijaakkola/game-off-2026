extends GdUnitTestSuite
## The end screen: it shows the ending the campaign keeps, brings its rows in only once the
## picture is out of black, steps on to the credits and the thank-you, and keeps both of
## the other players' choices on screen whatever the stats.

const END_SCREEN := "res://ui/end_screen/end_screen.tscn"


func before() -> void:
	SaveGame.use_test_files("end_screen")


func after() -> void:
	SaveGame.use_player_files()


func before_test() -> void:
	SaveGame.delete()


func test_it_shows_the_ending_the_campaign_keeps() -> void:
	Campaign.finish(Campaign.Ending.SAVED)
	var runner := scene_runner(END_SCREEN)

	var picture := (runner.find_child("Picture") as TextureRect).texture
	assert_str(picture.resource_path).is_equal("res://ui/end_screen/ending_saved.jpg")
	assert_str((runner.find_child("Headline") as Label).text).is_equal(
		"You started your own company"
	)
	assert_bool(_tag(runner, "Save").visible).is_true()
	assert_bool(_tag(runner, "Kill").visible).is_false()


func test_it_starts_the_endings_song() -> void:
	Audio.stop_music(0.0)
	var runner := scene_runner(END_SCREEN)
	await runner.simulate_frames(1)

	assert_str(Audio.get_music().resource_path).is_equal("res://ui/audio/ending.tres")
	Audio.stop_music(0.0)


func test_the_rows_come_in_only_once_the_picture_is_out_of_black() -> void:
	var runner := scene_runner(END_SCREEN)
	await runner.simulate_frames(1)
	var black := runner.find_child("Black") as Control
	var title := runner.find_child("EndingRows").find_child("Title") as Control
	var button := runner.find_child("ContinueButton") as Control
	assert_float(black.modulate.a).is_greater(0.9)
	assert_float(title.modulate.a).is_equal(0.0)
	assert_bool(button.visible).is_false()

	await assert_func(black, "is_visible").wait_until(3000).is_false()
	await assert_func(self, "_alpha", [button]).wait_until(3000).is_equal(1.0)
	assert_float(title.modulate.a).is_equal(1.0)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(button)


func test_continue_steps_to_the_credits_then_the_thank_you() -> void:
	var runner := scene_runner(END_SCREEN)
	var button := runner.find_child("ContinueButton") as Button
	await assert_func(self, "_alpha", [button]).wait_until(3000).is_equal(1.0)

	button.pressed.emit()
	var credits := runner.find_child("CreditsRows").find_child("Title") as Control
	await assert_func(self, "_alpha", [credits]).wait_until(3000).is_equal(1.0)
	assert_str(button.text).is_equal("Continue")

	button.pressed.emit()
	var thanks := runner.find_child("ThanksRows").find_child("Title") as Control
	await assert_func(self, "_alpha", [thanks]).wait_until(3000).is_equal(1.0)
	assert_str(button.text).is_equal("Main menu")
	assert_float(credits.modulate.a).is_equal(0.0)


# The step turned to the thank-you at the press, while the plate still said Continue until
# the credits had left, so a second quick press went to the main menu.
func test_a_quick_second_press_on_the_credits_still_shows_the_thank_you() -> void:
	var runner := scene_runner(END_SCREEN)
	var button := runner.find_child("ContinueButton") as Button
	await assert_func(self, "_alpha", [button]).wait_until(3000).is_equal(1.0)
	button.pressed.emit()
	var credits := runner.find_child("CreditsRows").find_child("Title") as Control
	await assert_func(self, "_alpha", [credits]).wait_until(3000).is_equal(1.0)

	button.pressed.emit()
	button.pressed.emit()
	assert_bool(SceneFlow.is_busy()).is_false()
	var thanks := runner.find_child("ThanksRows").find_child("Title") as Control
	await assert_func(self, "_alpha", [thanks]).wait_until(3000).is_equal(1.0)
	assert_bool(SceneFlow.is_busy()).is_false()


func test_both_choices_show_without_numbers_too() -> void:
	var runner := scene_runner(END_SCREEN)
	var screen := runner.scene() as EndScreen
	var heading := runner.find_child("ChoicesHeading") as Label

	screen.show_stats(EndScreen.Stats.TOO_FEW)
	assert_str(heading.text).is_equal("You're one of the first to get this far")
	assert_bool(_percent(runner, "Kill").visible).is_false()
	assert_bool(_percent(runner, "Save").visible).is_false()

	screen.show_stats(EndScreen.Stats.UNREACHABLE)
	assert_str(heading.text).is_equal("Couldn't load what other players chose")
	assert_str(_percent(runner, "Kill").text).is_equal("—")
	assert_bool(_percent(runner, "Save").visible).is_true()

	screen.show_stats(EndScreen.Stats.SHARED, 0.25)
	assert_str(heading.text).is_equal("What other players chose")
	assert_str(_percent(runner, "Kill").text).is_equal("25%")
	assert_str(_percent(runner, "Save").text).is_equal("75%")
	assert_bool((runner.find_child("Kill") as Control).visible).is_true()
	assert_bool((runner.find_child("Save") as Control).visible).is_true()


func _alpha(control: Control) -> float:
	return control.modulate.a if control.visible else 0.0


func _percent(runner: GdUnitSceneRunner, plate: String) -> Label:
	return runner.find_child(plate).find_child("Percent") as Label


func _tag(runner: GdUnitSceneRunner, plate: String) -> Control:
	return runner.find_child(plate).find_child("Tag") as Control


func test_offline_the_choices_show_without_numbers() -> void:
	var runner := scene_runner(END_SCREEN)
	var heading := runner.find_child("ChoicesHeading") as Label

	assert_str(heading.text).is_equal("Couldn't load what other players chose")
	assert_str(_percent(runner, "Kill").text).is_equal("—")
