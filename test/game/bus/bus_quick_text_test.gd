extends GdUnitTestSuite
## The quick text over the bus: a stamp goes sooner than a text, several stamps at once
## land one after another, and a passenger rating the ride five stars gets one as their
## card's last star fills, in a happy voice.

const SCENE := "res://game/solar_system/solar_system.tscn"
const ICON := preload("res://shared/icons/star.svg")

var _reduce_motion: bool


func before_test() -> void:
	_reduce_motion = Settings.reduce_motion
	if Settings.reduce_motion:
		Settings.reduce_motion = false


func after_test() -> void:
	# Assigning re-saves the developer's own settings file, so only when it changed.
	if Settings.reduce_motion != _reduce_motion:
		Settings.reduce_motion = _reduce_motion


func test_a_stamp_goes_sooner_than_a_text() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var quick := runner.find_child("BusQuickText") as BusQuickText

	quick.show_text("Text", ICON)
	await await_millis(1200)
	assert_bool(quick.visible).is_true()

	await await_millis(800)
	quick.stamp("Stamp", ICON)
	assert_bool(quick.visible).is_true()
	await await_millis(1200)
	assert_bool(quick.visible).is_false()


func test_stamps_at_once_land_one_after_another() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var quick := runner.find_child("BusQuickText") as BusQuickText

	quick.stamp("First", ICON)
	quick.stamp("Second", ICON)
	# The first has landed and settled before the second comes.
	await await_millis(roundi(BusQuickText.STAMP_GAP * 1000.0) - 40)
	assert_float(quick.stamp_scale).is_equal_approx(1.0, 0.01)
	# Then the second slams in over it.
	await await_millis(80)
	assert_float(quick.stamp_scale).is_greater(1.1)


func test_five_stars_stamp_over_the_bus_as_the_card_s_last_star_fills() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var cabin := runner.find_child("Cabin") as Cabin
	var bus := runner.find_child("Bus") as FrameshiftBus
	var quick := runner.find_child("BusQuickText") as BusQuickText
	var happy := (runner.find_child("WaitingPassengers") as WaitingPassengers).create(
		bus.get_docked_planet()
	)
	cabin.board(happy)
	await runner.simulate_frames(30, 30)
	happy.happiness = Passenger.MAX_HAPPINESS

	cabin.stop_at(happy.destination)
	# Not yet: the card's stars are still filling.
	await await_millis(500)
	assert_bool(quick.visible).is_false()
	await assert_func(quick, "is_visible").wait_until(2000).is_true()
	# And they sound happy as it lands.
	assert_bool(_happy_stinger_playing(runner, happy)).is_true()


func test_fewer_stars_stamp_nothing() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var cabin := runner.find_child("Cabin") as Cabin
	var bus := runner.find_child("Bus") as FrameshiftBus
	var quick := runner.find_child("BusQuickText") as BusQuickText
	var passenger := (runner.find_child("WaitingPassengers") as WaitingPassengers).create(
		bus.get_docked_planet()
	)
	cabin.board(passenger)
	await runner.simulate_frames(30, 30)
	passenger.happiness = Passenger.MAX_HAPPINESS * 0.7

	cabin.stop_at(passenger.destination)
	await await_millis(2500)

	assert_bool(quick.visible).is_false()


# Whether [param passenger]'s card is playing one of their race's happy stingers.
func _happy_stinger_playing(runner: GdUnitSceneRunner, passenger: Passenger) -> bool:
	var stingers := VoiceSpeaker.VOICES[passenger.race].get_stingers(Voice.Stinger.HAPPY)
	for card: Node in runner.scene().find_children("*", "PassengerCard", true, false):
		if (card as PassengerCard).passenger != passenger:
			continue
		for speaker: Node in card.find_children("*", "VoiceSpeaker", true, false):
			for player: Node in speaker.get_children():
				var sound := player as AudioStreamPlayer
				if sound and sound.playing and sound.stream in stingers:
					return true
	return false
