extends GdUnitTestSuite

# Tests run offline, where the live config never arrives, so these drive the box as the
# config's arrival does, through show_message. The fetch itself needs a web build
# (docs/online.md, The galactic transmission).

const SCENE := "res://ui/main_menu/galactic_transmission.tscn"


func test_shows_nothing_while_offline() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(1)
	assert_bool((runner.find_child("Lines") as Control).visible).is_false()


func test_shows_the_title_the_date_and_the_message() -> void:
	var runner := scene_runner(SCENE)
	var box := runner.scene() as GalacticTransmission
	box.show_message(" Level 3 has landed ", "30 Nov", "Sol is open.\n")
	assert_bool((runner.find_child("Lines") as Control).visible).is_true()
	assert_str((runner.find_child("Title") as Label).text).is_equal("Level 3 has landed")
	assert_str((runner.find_child("Date") as Label).text).is_equal("30 Nov")
	assert_str((runner.find_child("Message") as Label).text).is_equal("Sol is open.")


func test_shows_nothing_without_a_title_or_without_a_message() -> void:
	var runner := scene_runner(SCENE)
	var box := runner.scene() as GalacticTransmission
	var lines := runner.find_child("Lines") as Control
	box.show_message("", "30 Nov", "Sol is open.")
	assert_bool(lines.visible).is_false()
	box.show_message("Level 3 has landed", "30 Nov", "  ")
	assert_bool(lines.visible).is_false()
	# A message taken down while the menu shows goes too.
	box.show_message("Level 3 has landed", "30 Nov", "Sol is open.")
	box.show_message("", "", "")
	assert_bool(lines.visible).is_false()
