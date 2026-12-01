extends GdUnitTestSuite
## Holding the fuel button.

const SCENE := "res://game/solar_system/fuel_button.tscn"

var _window_size: Vector2i


func before() -> void:
	# Headless, the window is 64×64, and the canvas_items stretch would scale every
	# simulated click by 18. At the base size it scales by 1.
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1152, 648)


func after() -> void:
	get_tree().root.size = _window_size


# A pan key lets go of the focus a click left hidden, and an arrow key moves the focus on;
# the fuel button held down keeps both, so the camera pans while the tank fills.
func test_the_fuel_button_stays_held_while_a_pan_key_moves_the_camera() -> void:
	# With a button to its right for the right arrow key to move the focus to, as in the
	# station panel.
	var row := HBoxContainer.new()
	var button := (load(SCENE) as PackedScene).instantiate() as FuelButton
	var neighbour := Button.new()
	neighbour.text = "Research"
	row.add_child(button)
	row.add_child(neighbour)
	var runner := scene_runner(row)
	button.show_fuel(0.5, 8, true, "")
	await runner.simulate_frames(2)
	runner.set_mouse_position(button.get_global_rect().get_center())
	runner.simulate_mouse_button_press(MOUSE_BUTTON_LEFT)
	await runner.simulate_frames(2)
	assert_bool(button.is_held()).is_true()

	FocusRing.drop_hidden()
	await runner.simulate_frames(2)
	assert_bool(button.is_held()).is_true()

	runner.simulate_key_press(KEY_RIGHT)
	await runner.simulate_frames(2)
	assert_bool(button.is_held()).is_true()
	assert_bool(neighbour.has_focus()).is_false()

	runner.simulate_key_release(KEY_RIGHT)
	runner.simulate_mouse_button_release(MOUSE_BUTTON_LEFT)
	await runner.simulate_frames(2)
	assert_bool(button.is_held()).is_false()


func test_f_holds_the_fuel_button_as_the_pointer_does_but_not_while_it_is_off() -> void:
	var button := (load(SCENE) as PackedScene).instantiate() as FuelButton
	var runner := scene_runner(button)
	button.show_fuel(0.5, 8, true, "")
	await runner.simulate_frames(2)

	runner.simulate_key_press(KEY_F)
	await runner.await_input_processed()
	assert_bool(button.is_held()).is_true()
	runner.simulate_key_release(KEY_F)
	await runner.await_input_processed()
	assert_bool(button.is_held()).is_false()

	button.show_fuel(1.0, 0, false, "Tank full")
	runner.simulate_key_press(KEY_F)
	await runner.await_input_processed()
	assert_bool(button.is_held()).is_false()
	runner.simulate_key_release(KEY_F)
	await runner.await_input_processed()


# A nearly full tank's fill rounds down to no whole credit, and read "$ 0", as if free.
func test_a_fill_under_one_credit_reads_under_one() -> void:
	var button := (load(SCENE) as PackedScene).instantiate() as FuelButton
	var runner := scene_runner(button)
	button.show_fuel(0.99, 0, true, "")
	await runner.simulate_frames(2)

	var shown := (button.find_child("CostLabel") as Label).text
	assert_str(shown).is_equal(FuelButton.UNDER_ONE_TEXT)
