extends GdUnitTestSuite

const SCENE := "res://ui/main_menu/data_consent.tscn"
const PLAYER_PATH := preload("res://core/online/online.gd").PLAYER_PATH

# Start keeps the answer in the developer's own Online file and settings, so both are put
# back after the suite.
var _player_file := ""
var _had_player_file := false
var _sharing := false
var _window_size: Vector2i


func before() -> void:
	_had_player_file = FileAccess.file_exists(PLAYER_PATH)
	if _had_player_file:
		_player_file = FileAccess.get_file_as_string(PLAYER_PATH)
	_sharing = Settings.share_gameplay_data
	# Headless, the window is 64×64, and the canvas_items stretch would scale every
	# simulated click. At the base size it scales by 1.
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1152, 648)


func after() -> void:
	get_tree().root.size = _window_size
	Settings.share_gameplay_data = _sharing
	if _had_player_file:
		var file := FileAccess.open(PLAYER_PATH, FileAccess.WRITE)
		file.store_string(_player_file)
	else:
		DirAccess.remove_absolute(PLAYER_PATH)


func test_it_opens_ticked_with_start_focused_and_esc_does_not_close_it() -> void:
	var runner := scene_runner(SCENE)
	runner.invoke("open")
	await runner.simulate_frames(2)
	assert_bool((runner.find_child("ShareButton") as Button).button_pressed).is_true()
	var start := runner.find_child("StartButton") as Control
	assert_object(start.get_viewport().gui_get_focus_owner()).is_same(start)

	runner.simulate_key_pressed(KEY_ESCAPE)
	await runner.await_input_processed()
	assert_bool(runner.scene().visible).is_true()


func test_start_with_the_box_ticked_shares() -> void:
	Settings.share_gameplay_data = false
	var runner := scene_runner(SCENE)
	runner.invoke("open")
	await runner.simulate_frames(1)
	await _click(runner, runner.find_child("StartButton") as Control)
	assert_bool(Settings.share_gameplay_data).is_true()


func test_space_unticks_the_box_and_start_then_does_not_share() -> void:
	Settings.share_gameplay_data = true
	var runner := scene_runner(SCENE)
	var answered := [false]
	runner.scene().connect(&"answered", func() -> void: answered[0] = true)
	runner.invoke("open")
	await runner.simulate_frames(1)

	runner.simulate_key_pressed(KEY_SPACE)
	await runner.await_input_processed()
	assert_bool((runner.find_child("ShareButton") as Button).button_pressed).is_false()
	assert_bool(answered[0]).override_failure_message("Space pressed Start").is_false()

	await _click(runner, runner.find_child("StartButton") as Control)
	assert_bool(answered[0]).is_true()
	assert_bool(Settings.share_gameplay_data).is_false()
	await runner.simulate_frames(30, 20)
	assert_bool(runner.scene().visible).is_false()


func _click(runner: GdUnitSceneRunner, control: Control) -> void:
	await runner.simulate_frames(1)
	runner.set_mouse_position(control.get_global_rect().get_center())
	runner.simulate_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()
