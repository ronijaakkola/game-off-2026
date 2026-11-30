extends GdUnitTestSuite

# Tests run on desktop, where Online must stay offline: these pin that local runs, CI and
# check.py never reach Talo, and that every call is safe offline: Talo logs an error for a call
# before the player is identified, and a logged error fails the test. The online path needs a
# web build, so it's checked by hand (docs/online.md, Trying it out).

var _access_key: String


func before_test() -> void:
	_access_key = Talo.settings.access_key


func after_test() -> void:
	Talo.settings.access_key = _access_key


func test_offline_outside_web_builds_even_with_a_key() -> void:
	Talo.settings.access_key = "a-key"
	assert_bool(Online.is_enabled()).is_false()
	assert_bool(Online.is_identified()).is_false()


func test_calls_are_safe_offline() -> void:
	Talo.settings.access_key = "a-key"
	Online.track("level_completed", {"level": 3})
	Online.add_stat("deaths")
	Online.flush()
	Online.set_player_name("Bob")
	assert_str(Online.get_player_name()).is_empty()
	assert_object(await Online.submit_score("high-scores", 120.0)).is_null()
	assert_array(await Online.get_scores("high-scores")).is_empty()
	await Online.add_stat_now("ending-killed")
	assert_float(await Online.get_stat_total("ending-killed")).is_equal(-1.0)
	assert_that(await EndingVotes.count()).is_equal(Vector2i(-1, -1))
	assert_str(Online.get_config("transmission_title")).is_empty()


func test_developer_mode_is_kept_and_keeps_online_off() -> void:
	Online.set_developer_mode(true)
	var file := ConfigFile.new()
	file.load(Online.PLAYER_PATH)
	assert_bool(file.get_value("player", "developer", false)).is_true()
	assert_bool(Online.is_enabled()).is_false()

	Online.set_developer_mode(false)
	assert_bool(Online.is_developer_mode()).is_false()


# Where Online can't go on, there is nothing to agree to, so the main menu never asks.
func test_no_consent_is_asked_where_online_can_not_go_on() -> void:
	Talo.settings.access_key = "a-key"
	assert_bool(Online.can_go_online()).is_false()
	assert_bool(Online.needs_consent()).is_false()


func test_sharing_alone_does_not_turn_online_on_outside_web_builds() -> void:
	var sharing := Settings.share_gameplay_data
	Talo.settings.access_key = "a-key"
	Settings.share_gameplay_data = true
	assert_bool(Online.is_enabled()).is_false()
	Settings.share_gameplay_data = sharing
