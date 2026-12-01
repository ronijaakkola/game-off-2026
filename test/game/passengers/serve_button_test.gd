extends GdUnitTestSuite
## The player serves a request from a passenger's card: a snack by holding its button, a
## drink by dragging its slider to the right end. With the game's own needs, so a change to
## one that takes its way of serving away fails here.

const SCENE := "res://game/passengers/passenger_panel.tscn"
const SNACK: Need = preload("res://game/passengers/needs/snack.tres")
const DRINK: Need = preload("res://game/passengers/needs/drink.tres")
## How far in from a button's end the pointer goes to be on the slider's knob, in pixels.
const IN_FROM_END := 12.0
## Frames of 100 ms that outlast a hold that serves.
const LONG_HOLD_FRAMES := 20

var _window_size: Vector2i


func before() -> void:
	# Headless, the window is 64×64 and the canvas_items stretch would scale every click.
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1152, 648)


func after() -> void:
	get_tree().root.size = _window_size


func test_a_snack_is_served_by_holding_its_button() -> void:
	var runner := scene_runner(SCENE)
	var passenger := _passenger()
	var button := await _ask(runner, passenger, SNACK, false)

	await _hold_still(runner, button.get_global_rect().get_center())

	assert_object(passenger.request).is_null()


func test_a_drink_is_not_served_by_holding_its_button() -> void:
	var runner := scene_runner(SCENE)
	var passenger := _passenger()
	var button := await _ask(runner, passenger, DRINK, false)

	await _hold_still(runner, button.get_global_rect().get_center())

	assert_object(passenger.request).is_same(DRINK)
	assert_float(passenger.serving).is_equal(0.0)


func test_a_drink_is_poured_by_dragging_to_the_right_end() -> void:
	var runner := scene_runner(SCENE)
	var passenger := _passenger()
	var button := await _ask(runner, passenger, DRINK, false)

	await _drag_to_the_right_end(runner, button.get_global_rect())

	assert_object(passenger.request).is_null()


# Docked, the button says something else, and the station takes longer than a drag does.
func test_a_drink_is_poured_by_dragging_at_a_station_too() -> void:
	var runner := scene_runner(SCENE)
	var passenger := _passenger()
	var button := await _ask(runner, passenger, DRINK, true)

	await _drag_to_the_right_end(runner, button.get_global_rect())

	assert_object(passenger.request).is_null()


# Someone who asks for nothing until told to.
func _passenger() -> Passenger:
	var kind := PassengerType.new()
	kind.needs = []
	return Passenger.new(kind, auto_free(Planet.new()), 1000.0, 40.0)


# Boards [param passenger] and has them ask for [param need], and returns their card's serve
# button once the card is in.
func _ask(runner: GdUnitSceneRunner, passenger: Passenger, need: Need, docked: bool) -> ServeButton:
	var cabin := Cabin.new()
	runner.scene().add_child(cabin)
	runner.set_property("cabin", cabin)
	cabin.board(passenger)
	cabin.docked = false
	# Long enough for the card to come in: it takes no clicks while its place opens.
	await runner.simulate_frames(20, 20)
	cabin.docked = docked
	passenger.ask_for(need)
	await runner.simulate_frames(2)
	var button := runner.find_child("ServeButton") as ServeButton
	assert_bool(button.is_visible_in_tree()).is_true()
	return button


func _hold_still(runner: GdUnitSceneRunner, at: Vector2) -> void:
	runner.set_mouse_position(at)
	runner.simulate_mouse_button_press(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()
	await runner.simulate_frames(LONG_HOLD_FRAMES, 100)
	runner.simulate_mouse_button_release(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()


# From the knob, at the button's left end, and let go at its right end.
func _drag_to_the_right_end(runner: GdUnitSceneRunner, button: Rect2) -> void:
	var middle := button.get_center().y
	runner.set_mouse_position(Vector2(button.position.x + IN_FROM_END, middle))
	runner.simulate_mouse_button_press(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()
	runner.simulate_mouse_move(Vector2(button.end.x - 2.0, middle))
	await runner.await_input_processed()
	await runner.simulate_frames(2)
	runner.simulate_mouse_button_release(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()
