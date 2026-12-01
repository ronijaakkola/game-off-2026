extends GdUnitTestSuite
## The badge that points at the bus from the screen's edge while it is off screen: where
## it goes on the line toward the bus, and when it shows.

const SCENE := "res://game/solar_system/solar_system.tscn"
const PREVIEW := "res://test/previews/bus_indicator_preview.tscn"
const VIEW := Rect2(0.0, 0.0, 1152.0, 648.0)
# How far the badge's centre stays from the edge, and from a panel in its way.
const FROM_EDGE := BusIndicator.EDGE_GAP + BusIndicator.TIP
const FROM_PANEL := BusIndicator.PANEL_GAP + BusIndicator.TIP

var _window_size: Vector2i


func before() -> void:
	# Headless, the window is 64×64, and the canvas_items stretch would scale every
	# simulated click. At the base size it scales by 1.
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1152, 648)


func after() -> void:
	get_tree().root.size = _window_size


func test_with_nothing_in_the_way_its_point_stops_short_of_the_edge() -> void:
	var at := BusIndicator.place_on_line(VIEW, Vector2.RIGHT, [])

	assert_vector(at).is_equal_approx(Vector2(VIEW.end.x - FROM_EDGE, 324.0), Vector2.ONE * 0.01)


func test_toward_a_corner_it_stays_inside_both_edges() -> void:
	var at := BusIndicator.place_on_line(VIEW, Vector2(1.0, 1.0).normalized(), [])

	# The screen is wider than tall, so the bottom edge stops it first.
	assert_float(at.y).is_equal_approx(VIEW.end.y - FROM_EDGE, 0.01)
	assert_float(at.x).is_less(VIEW.end.x - FROM_EDGE)


func test_a_panel_in_the_way_stops_it_short_of_the_panel() -> void:
	var panel := Rect2(876.0, 122.0, 264.0, 400.0)

	var at := BusIndicator.place_on_line(VIEW, Vector2.RIGHT, [panel])

	assert_vector(at).is_equal_approx(
		Vector2(panel.position.x - FROM_PANEL, 324.0), Vector2.ONE * 0.01
	)


func test_a_panel_the_disc_clears_is_passed() -> void:
	# The line runs under the panel, farther off than the disc but nearer than the whole
	# badge with its gap: it goes on to the edge rather than waiting by the panel.
	var clearance := BusIndicator.RADIUS + BusIndicator.PASS_GAP + 1.0
	var panel := Rect2(876.0, 122.0, 264.0, 324.0 - clearance - 122.0)

	var at := BusIndicator.place_on_line(VIEW, Vector2.RIGHT, [panel])

	assert_float(at.x).is_equal_approx(VIEW.end.x - FROM_EDGE, 0.01)


func test_a_panel_the_disc_would_touch_holds_it() -> void:
	var clearance := BusIndicator.RADIUS + BusIndicator.PASS_GAP - 1.0
	var panel := Rect2(876.0, 122.0, 264.0, 324.0 - clearance - 122.0)

	var at := BusIndicator.place_on_line(VIEW, Vector2.RIGHT, [panel])

	assert_float(at.x).is_equal_approx(panel.position.x - FROM_PANEL, 0.01)


func test_a_panel_behind_it_or_off_its_line_changes_nothing() -> void:
	var behind := Rect2(12.0, 12.0, 240.0, 600.0)
	var above := Rect2(437.0, 12.0, 277.0, 32.0)

	var at := BusIndicator.place_on_line(VIEW, Vector2.RIGHT, [behind, above])

	assert_float(at.x).is_equal_approx(VIEW.end.x - FROM_EDGE, 0.01)


func test_a_bus_past_the_edge_is_out_of_sight_and_one_touching_it_is_not() -> void:
	var past := Vector2(VIEW.end.x + 21.0, 324.0)
	var touching := Vector2(VIEW.end.x + 19.0, 324.0)

	assert_bool(BusIndicator.is_out_of_sight(VIEW, past, 20.0, [])).is_true()
	assert_bool(BusIndicator.is_out_of_sight(VIEW, touching, 20.0, [])).is_false()


func test_a_bus_wholly_under_a_panel_is_out_of_sight() -> void:
	var panel := Rect2(12.0, 12.0, 240.0, 388.0)

	var under := BusIndicator.is_out_of_sight(VIEW, Vector2(130.0, 200.0), 20.0, [panel])
	var peeking := BusIndicator.is_out_of_sight(VIEW, Vector2(240.0, 200.0), 20.0, [panel])
	var beside := BusIndicator.is_out_of_sight(VIEW, Vector2(400.0, 200.0), 20.0, [panel])

	assert_bool(under).is_true()
	# Part of it shows past the panel's edge, so the player can still find it.
	assert_bool(peeking).is_false()
	assert_bool(beside).is_false()


func test_a_bus_under_a_panel_stays_out_of_sight_as_it_crosses_the_edge_there() -> void:
	# The bus bars reach the bottom edge: a bus half past that edge is still wholly hidden,
	# what is left of it on screen being under the bars.
	var bars := Rect2(357.0, 560.0, 438.0, 88.0)
	var under := Vector2(576.0, 610.0)
	var crossing := Vector2(576.0, 650.0)
	var past := Vector2(576.0, 680.0)

	for at: Vector2 in [under, crossing, past]:
		assert_bool(BusIndicator.is_out_of_sight(VIEW, at, 20.0, [bars])).is_true()


func test_a_bus_under_a_panel_at_the_middle_of_the_screen_gets_no_badge() -> void:
	# There is no way to point from the middle of the screen at the middle of the screen.
	var panel := Rect2(376.0, 250.0, 400.0, 150.0)

	var under := BusIndicator.is_out_of_sight(VIEW, VIEW.get_center(), 20.0, [panel])

	assert_bool(under).is_false()


func test_the_badge_for_a_bus_under_a_panel_stops_beside_that_panel() -> void:
	var panel := Rect2(12.0, 250.0, 240.0, 150.0)

	var at := BusIndicator.place_on_line(VIEW, Vector2.LEFT, [panel])

	assert_float(at.x).is_equal_approx(panel.end.x + FROM_PANEL, 0.01)


func test_it_stays_down_while_the_bus_is_on_screen() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(5)

	assert_bool((runner.find_child("BusIndicator") as BusIndicator).is_showing()).is_false()


func test_it_shows_once_the_camera_leaves_the_bus_and_hides_while_the_bus_is_open() -> void:
	var runner := scene_runner(PREVIEW)
	await runner.simulate_frames(5)
	var indicator := runner.find_child("BusIndicator") as BusIndicator

	assert_bool(indicator.is_showing()).is_true()
	assert_float(indicator.modulate.a).is_greater(0.0)

	(runner.find_child("SolarSystem") as SolarSystem).open_bus()
	await runner.simulate_frames(2)

	assert_bool(indicator.is_showing()).is_false()


func test_a_left_click_on_the_disc_glides_the_camera_over_the_bus_and_sets_no_course() -> void:
	await _assert_click_glides(MOUSE_BUTTON_LEFT)


func test_a_right_click_on_the_disc_glides_the_camera_over_the_bus_and_sets_no_course() -> void:
	await _assert_click_glides(MOUSE_BUTTON_RIGHT)


# Clicks the badge's disc with [param button] while the camera is off the bus, and checks
# that the camera comes back to the bus, which is given no stop.
func _assert_click_glides(button: MouseButton) -> void:
	var runner := scene_runner(PREVIEW)
	await runner.simulate_frames(5)
	var indicator := runner.find_child("BusIndicator") as BusIndicator
	var rig := runner.find_child("CameraRig") as CameraRig
	var bus := runner.find_child("Bus") as FrameshiftBus
	var before := rig.global_position.distance_to(bus.global_position)
	assert_bool(indicator.is_showing()).is_true()
	assert_float(before).is_greater(5.0)

	runner.set_mouse_position(indicator.get_global_transform_with_canvas().origin)
	await runner.await_input_processed()
	runner.simulate_mouse_button_press(button)
	await runner.await_input_processed()
	runner.simulate_mouse_button_release(button)
	await runner.await_input_processed()
	await runner.simulate_frames(int(CameraRig.GLIDE_SECONDS * 60.0) + 20, 16)

	assert_float(rig.global_position.distance_to(bus.global_position)).is_less(1.0)
	assert_array(bus.get_route_stops()).is_empty()
