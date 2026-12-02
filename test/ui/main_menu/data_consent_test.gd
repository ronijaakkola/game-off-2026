extends GdUnitTestSuite

const SCENE := "res://ui/main_menu/data_consent.tscn"

# An answer is kept in the developer's own settings, so it is put back after the suite.
var _sharing := false
var _answered := false
var _window_size: Vector2i


func before() -> void:
	_sharing = Settings.share_gameplay_data
	_answered = Settings.is_data_consent_answered()
	# Headless, the window is 64×64, and the canvas_items stretch would scale every
	# simulated click. At the base size it scales by 1.
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1152, 648)


func after() -> void:
	get_tree().root.size = _window_size
	Settings._consent_answered = _answered
	Settings.share_gameplay_data = _sharing


func test_it_opens_with_share_focused_and_esc_does_not_close_it() -> void:
	var runner := scene_runner(SCENE)
	runner.invoke("open")
	await runner.simulate_frames(2)
	var share := runner.find_child("ShareButton") as Control
	assert_object(share.get_viewport().gui_get_focus_owner()).is_same(share)

	runner.simulate_key_pressed(KEY_ESCAPE)
	await runner.await_input_processed()
	assert_bool(runner.scene().visible).is_true()


func test_share_and_start_shares() -> void:
	Settings.share_gameplay_data = false
	var runner := scene_runner(SCENE)
	runner.invoke("open")
	await runner.simulate_frames(1)
	await _click(runner, runner.find_child("ShareButton") as Control)
	assert_bool(Settings.share_gameplay_data).is_true()
	assert_bool(Settings.is_data_consent_answered()).is_true()


func test_start_without_sharing_does_not_share_and_closes() -> void:
	Settings.share_gameplay_data = true
	var runner := scene_runner(SCENE)
	var answered := [false]
	runner.scene().connect(&"answered", func() -> void: answered[0] = true)
	runner.invoke("open")
	await runner.simulate_frames(1)

	await _click(runner, runner.find_child("SkipButton") as Control)
	assert_bool(answered[0]).is_true()
	assert_bool(Settings.share_gameplay_data).is_false()
	await runner.simulate_frames(30, 20)
	assert_bool(runner.scene().visible).is_false()


func _click(runner: GdUnitSceneRunner, control: Control) -> void:
	await runner.simulate_frames(1)
	runner.set_mouse_position(control.get_global_rect().get_center())
	runner.simulate_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()
