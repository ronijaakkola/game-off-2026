extends GdUnitTestSuite
## A passenger card's happiness bar shows their mood's colour, and blends into the new
## mood's when it changes. Getting off, the bar's row gives way to the stars they rate the
## ride, which fill up, and five stars cheer. The
## card's linger-then-slide-out is tested in passenger_panel_test.gd.

const SCENE := preload("res://game/passengers/passenger_card.tscn")
const COMMUTER := preload("res://game/passengers/types/commuter.tres")

var _reduce_motion: bool


func before_test() -> void:
	_reduce_motion = Settings.reduce_motion


func after_test() -> void:
	# Assigning re-saves the developer's own settings file, so only when it changed.
	if Settings.reduce_motion != _reduce_motion:
		Settings.reduce_motion = _reduce_motion


func test_a_new_passengers_bar_shows_their_mood_at_once() -> void:
	var card := _card(1.0)
	assert_that(_fill(card).bg_color).is_equal(PassengerCard.MOOD_COLORS[Passenger.Mood.HAPPY])


func test_a_mood_change_blends_the_bar_into_the_new_mood() -> void:
	var card := _card(1.0)
	card.passenger.happiness = Passenger.MAX_HAPPINESS * 0.5
	await await_idle_frame()
	await await_idle_frame()

	# Still on its way while it blends.
	var okay := PassengerCard.MOOD_COLORS[Passenger.Mood.OKAY]
	assert_that(_fill(card).bg_color).is_not_equal(okay)

	await get_tree().create_timer(PassengerCard.MOOD_FADE_SECONDS + 0.1).timeout

	assert_that(_fill(card).bg_color).is_equal(okay)


func test_showing_the_rating_swaps_the_trip_row_for_stars_that_fill_up() -> void:
	_set_reduce_motion(false)
	var card := _card(0.1)
	await await_idle_frame()

	card.show_rating(2.0)
	var stars := card.find_child("RatingStars", true, false) as StarIcon
	var trip := card.find_child("Trip", true, false) as Control
	await get_tree().create_timer(RatingRow.SWAP_SECONDS * 0.5).timeout
	# The row sinks as it fades, and the stars come from above, still empty.
	assert_float(trip.position.y).is_greater(0.0)
	assert_float(trip.modulate.a).is_less(1.0)
	assert_bool(stars.visible).is_true()
	assert_float(stars.fill).is_equal(0.0)
	assert_float(stars.position.y).is_less((trip.size.y - stars.size.y) * 0.5)

	await get_tree().create_timer(RatingRow.SWAP_SECONDS + 0.1).timeout
	# Filling, one star after another.
	assert_float(stars.fill).is_greater(0.0)
	assert_float(stars.fill).is_less(2.0)
	await get_tree().create_timer(2.0 * RatingRow.STAR_FILL_SECONDS + 0.1).timeout

	assert_float(stars.fill).is_equal(2.0)
	assert_int(stars.count).is_equal(5)
	assert_bool(stars.bump).is_true()
	assert_float(stars.modulate.a).is_equal(1.0)
	assert_float(trip.modulate.a).is_equal(0.0)
	var activity := card.find_child("ActivityLabel", true, false) as Label
	assert_str(activity.text).is_equal("Getting off")
	# The top row stays as it was.
	var name_label := card.find_child("NameLabel", true, false) as Label
	assert_str(name_label.text).is_equal(card.passenger.name)
	assert_bool(card.is_rated()).is_true()


func test_reduce_motion_only_crossfades_the_rating_in() -> void:
	_set_reduce_motion(true)
	var card := _card(1.0)
	await await_idle_frame()

	card.show_rating(5.0)
	var stars := card.find_child("RatingStars", true, false) as StarIcon
	var trip := card.find_child("Trip", true, false) as Control
	await get_tree().create_timer(RatingRow.SWAP_SECONDS * 0.5).timeout

	assert_float(trip.position.y).is_equal(0.0)
	assert_float(stars.position.y).is_equal_approx((trip.size.y - stars.size.y) * 0.5, 0.01)
	assert_bool(stars.bump).is_false()


func test_five_stars_cheer_once_the_last_star_fills() -> void:
	_set_reduce_motion(false)
	var card := _card(1.0)
	await await_idle_frame()
	monitor_signals(card)

	card.show_rating(5.0)
	var stars := card.find_child("RatingStars", true, false) as StarIcon
	var activity := card.find_child("ActivityLabel", true, false) as Label
	await assert_signal(card).wait_until(3000).is_emitted("cheered")

	assert_float(stars.fill).is_equal(5.0)
	assert_str(activity.text).is_equal(PassengerCard.FIVE_STAR_TEXT)
	# The stars jump up as they cheer, then settle back.
	await await_idle_frame()
	assert_float(stars.scale.x).is_greater(1.0)
	await get_tree().create_timer(1.0).timeout
	assert_vector(stars.scale).is_equal_approx(Vector2.ONE, Vector2.ONE * 0.01)


func test_fewer_than_five_stars_dont_cheer() -> void:
	_set_reduce_motion(false)
	var card := _card(0.8)
	await await_idle_frame()
	monitor_signals(card)

	card.show_rating(4.0)
	await get_tree().create_timer(2.0).timeout

	await assert_signal(card).wait_until(100).is_not_emitted("cheered")
	var activity := card.find_child("ActivityLabel", true, false) as Label
	assert_str(activity.text).is_equal("Getting off")
	var stars := card.find_child("RatingStars", true, false) as StarIcon
	assert_vector(stars.scale).is_equal(Vector2.ONE)


func test_under_reduce_motion_five_stars_cheer_without_jumping() -> void:
	_set_reduce_motion(true)
	var card := _card(1.0)
	await await_idle_frame()
	monitor_signals(card)

	card.show_rating(5.0)
	await assert_signal(card).wait_until(3000).is_emitted("cheered")
	await await_idle_frame()

	var stars := card.find_child("RatingStars", true, false) as StarIcon
	assert_vector(stars.scale).is_equal(Vector2.ONE)
	var activity := card.find_child("ActivityLabel", true, false) as Label
	assert_str(activity.text).is_equal(PassengerCard.FIVE_STAR_TEXT)


func test_one_star_grumbles_as_the_stars_finish_filling() -> void:
	var card := _card(0.1)
	await await_idle_frame()

	card.show_rating(1.0)
	await await_idle_frame()
	assert_bool(_stinger_playing(card)).is_false()
	await get_tree().create_timer(RatingRow.SWAP_STAGGER + RatingRow.SWAP_SECONDS + 0.3).timeout

	assert_bool(_stinger_playing(card)).is_true()


func test_two_stars_say_nothing() -> void:
	var card := _card(0.3)
	await await_idle_frame()

	card.show_rating(2.0)
	await get_tree().create_timer(1.5).timeout

	assert_bool(_stinger_playing(card)).is_false()


func test_once_rated_the_card_stops_following_the_passenger() -> void:
	var card := _card(1.0)
	await await_idle_frame()
	card.show_rating(5.0)
	card.passenger.happiness = 0.0
	card.passenger.activity = "Something else"
	await get_tree().create_timer(PassengerCard.MOOD_FADE_SECONDS + 0.1).timeout

	assert_that(_fill(card).bg_color).is_equal(PassengerCard.MOOD_COLORS[Passenger.Mood.HAPPY])
	var activity := card.find_child("ActivityLabel", true, false) as Label
	assert_str(activity.text).is_equal("Getting off")


func test_a_big_drop_leaves_a_trail_that_holds_then_shrinks_to_the_bar() -> void:
	var card := _card(0.8)
	await await_idle_frame()
	card.passenger.shock(-30.0)
	await await_idle_frame()
	await await_idle_frame()
	assert_float(_bar(card).value).is_equal_approx(0.5, 0.001)
	assert_float(_trail(card).value).is_equal_approx(0.8, 0.001)

	await get_tree().create_timer(PassengerCard.TRAIL_HOLD_SECONDS * 0.5).timeout
	assert_float(_trail(card).value).is_equal_approx(0.8, 0.001)

	var shrink := 0.3 / PassengerCard.TRAIL_SHRINK_RATE
	await get_tree().create_timer(PassengerCard.TRAIL_HOLD_SECONDS + shrink + 0.2).timeout
	assert_float(_trail(card).value).is_equal_approx(0.5, 0.001)


func test_a_small_drop_leaves_no_trail_and_a_rise_takes_it_along() -> void:
	var card := _card(0.8)
	await await_idle_frame()
	card.passenger.happiness -= 2.0
	await get_tree().create_timer(0.15).timeout
	assert_float(_trail(card).value).is_equal_approx(_bar(card).value, 0.001)
	card.passenger.happiness = 95.0
	await await_idle_frame()
	await await_idle_frame()
	assert_float(_trail(card).value).is_equal_approx(0.95, 0.001)


func test_the_bar_moves_smoothly_rather_than_in_steps() -> void:
	var card := _card(0.5)
	card.passenger.happiness = 50.4
	await await_idle_frame()
	assert_float(_bar(card).value).is_equal_approx(0.504, 0.0001)


func test_chevrons_show_how_fast_and_which_way_happiness_is_heading() -> void:
	var card := _card(0.5)
	var steps := TrendChevrons.STEPS

	card.passenger.trend = steps[steps.size() - 1]
	await await_millis(400)
	assert_int(_chevrons(card).count).is_equal(steps.size())
	assert_bool(_chevrons(card).rising).is_true()
	assert_float(_chevrons(card).modulate.a).is_equal(1.0)

	card.passenger.trend = -steps[0]
	await await_millis(50)
	assert_int(_chevrons(card).count).is_equal(1)
	assert_bool(_chevrons(card).rising).is_false()

	card.passenger.trend = 0.0
	await await_millis(400)
	assert_int(_chevrons(card).count).is_equal(0)


func test_a_chevron_shown_holds_until_the_trend_drops_clearly_under_its_step() -> void:
	var card := _card(0.5)
	var step := TrendChevrons.STEPS[1]
	card.passenger.trend = step
	await await_millis(50)
	assert_int(_chevrons(card).count).is_equal(2)

	card.passenger.trend = step - TrendChevrons.MARGIN * 0.5
	await await_millis(50)
	assert_int(_chevrons(card).count).is_equal(2)

	card.passenger.trend = step - TrendChevrons.MARGIN * 1.5
	await await_millis(50)
	assert_int(_chevrons(card).count).is_equal(1)

	# A turn starts afresh: falling just under the step shows one, not two.
	card.passenger.trend = -(step - TrendChevrons.MARGIN * 0.5)
	await await_millis(50)
	assert_int(_chevrons(card).count).is_equal(1)


func test_a_new_request_is_called_out_in_the_annoyed_stinger() -> void:
	var card := _card(1.0)
	card.passenger.race = Race.Type.BLUE
	await await_idle_frame()
	_hush()
	card.passenger.ask_for(COMMUTER.needs[0])
	await await_idle_frame()
	assert_bool(_stinger_playing(card)).is_true()


func test_a_request_open_when_the_game_was_saved_stays_silent_on_load() -> void:
	var planet: Planet = auto_free(Planet.new())
	planet.name = &"Frost"
	var asking := Passenger.new(COMMUTER, planet, 60.0, 40.0)
	asking.ask_for(COMMUTER.needs[0])
	var types: Dictionary[String, PassengerType] = {COMMUTER.resource_path: COMMUTER}
	var planets: Dictionary[String, Planet] = {"Frost": planet}
	var card: PassengerCard = auto_free(SCENE.instantiate())
	card.passenger = PassengerSave.from_save(PassengerSave.to_save(asking), types, planets)
	card.passenger.race = Race.Type.BLUE
	add_child(card)
	await await_idle_frame()
	_hush()
	# The first tick after loading opens the held request again.
	card.passenger.tick(0.1, false)
	await await_idle_frame()
	assert_object(card.passenger.request).is_not_null()
	assert_bool(_stinger_playing(card)).is_false()


func _card(happiness_fraction: float) -> PassengerCard:
	var planet: Planet = auto_free(Planet.new())
	var passenger := Passenger.new(COMMUTER, planet, 60.0, 40.0)
	passenger.happiness = Passenger.MAX_HAPPINESS * happiness_fraction
	var card: PassengerCard = auto_free(SCENE.instantiate())
	card.passenger = passenger
	add_child(card)
	return card


func _fill(card: PassengerCard) -> StyleBoxFlat:
	var bar := _bar(card)
	return bar.get_theme_stylebox(&"fill") as StyleBoxFlat


func _set_reduce_motion(on: bool) -> void:
	if Settings.reduce_motion != on:
		Settings.reduce_motion = on


func _bar(card: PassengerCard) -> ProgressBar:
	return card.find_child("HappinessBar") as ProgressBar


func _trail(card: PassengerCard) -> ProgressBar:
	return card.find_child("HappinessTrail") as ProgressBar


func _chevrons(card: PassengerCard) -> TrendChevrons:
	return card.find_child("HappinessTrend") as TrendChevrons


# Stops every sound effect, so only what plays next is heard.
func _hush() -> void:
	for node: Node in Audio.get_children():
		if node is AudioStreamPlayer:
			(node as AudioStreamPlayer).stop()


func _stinger_playing(card: PassengerCard, stinger := Voice.Stinger.ANNOYED) -> bool:
	var stingers := VoiceSpeaker.VOICES[card.passenger.race].get_stingers(stinger)
	for node: Node in card.get_children():
		if node is VoiceSpeaker:
			for player: Node in node.get_children():
				var sound := player as AudioStreamPlayer
				if sound and sound.playing and sound.stream in stingers:
					return true
	return false
