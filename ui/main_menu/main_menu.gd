extends Control
## The main scene: the logo over the menus' background, and under it the main menu's
## slanted buttons. With no level in progress Play opens the campaign screen; with one,
## Continue plays it straight away and names it, and Levels opens the campaign screen.
## Settings, Controls and Credits open their screens over the background, the menu's rows
## staggering out as they come in ([MenuScreen]), and the campaign and credits screens pan
## the background to its other half as they open. On the web the [TitleCard] comes first,
## over the background's right half, because browsers start audio only after a click in the
## game; once the player starts, its logo fades, the background pans to the bus, and the
## menu's logo and plates stagger in as the pan settles. Where the game can go online and the
## player hasn't said whether to share their gameplay data, the [DataConsent] dialog asks
## first, over the same picture, and the pan waits for its Start. Once the player has seen
## an ending, the background is that ending's render ([method Campaign.get_ending]).
## The debug panel's Delete save resets the campaign and forgets the tutorial, so the game
## starts as on a first visit, its Reset settings puts every setting back to its default,
## its Voice lab opens the scene for trying the alien voices, and its Mixer opens the scene
## for setting how loud each sound and voice is. Its Fast-forward buttons start a run that
## comes to Level 2 or 3 as a player would, or to the ending with Sol's goals met and the bus
## docked to meet The Boss, from a fresh campaign ([method Campaign.fast_forward]).

## PROTOTYPE: the lab for trying the serve minigames, opened from the debug panel.
const SERVE_LAB_SCENE := "res://game/passengers/serve_minigame_lab_prototype.tscn"
const VOICE_LAB_SCENE := "res://game/transmissions/voice_lab.tscn"
const MIXER_SCENE := "res://ui/mixer/mixer.tscn"
const MUSIC := preload("res://ui/audio/bgm1.tres")
## The ending's song ([EndScreen]), which the menu leaves playing in the menu's place.
const ENDING_MUSIC_PATH := "res://ui/audio/ending.tres"
## The background once the player has seen each ending: the bus at Horizon's black hole, as
## the end screen showed it, over the same two halves as the usual one. Loaded only for the
## ending the player saw.
const ENDING_BACKGROUNDS: Dictionary[Campaign.Ending, String] = {
	Campaign.Ending.KILLED: "res://ui/main_menu/background_killed.jpg",
	Campaign.Ending.SAVED: "res://ui/main_menu/background_saved.jpg",
}

# Survives scene changes, so coming back to the menu doesn't ask for the click again.
static var _music_started := false

# The background before the player has seen an ending.
var _usual_background: Texture2D


func _ready() -> void:
	%QuitButton.visible = not OS.has_feature("web")
	_usual_background = (%Background as TextureRect).texture
	_show_background()
	_show_level_buttons()
	DebugPanel.add_button("Delete save", _debug_delete_save, self)
	DebugPanel.add_button("Reset settings", Settings.reset, self)
	DebugPanel.add_button("Serve games lab", SceneFlow.go_to.bind(SERVE_LAB_SCENE), self)
	DebugPanel.add_button("Voice lab", _debug_voice_lab, self)
	DebugPanel.add_button("Mixer", _debug_mixer, self)
	for level: Level in Campaign.LEVELS.slice(1):
		var text := "Fast-forward to Level %d" % Campaign.number(level)
		DebugPanel.add_button(text, Campaign.fast_forward.bind(level), self)
	DebugPanel.add_button("Fast-forward to ending", Campaign.fast_forward_to_ending, self)
	# The cards come in once the pan has all but settled, and the menu's rows on the way back.
	for screen: MenuScreen in [%CampaignScreen, %CreditsScreen]:
		screen.visibility_changed.connect(_on_panned_screen_visibility_changed)
		screen.enter_delay = MenuBackground.PAN_SECONDS * 0.8
	if OS.has_feature("web") and not _music_started:
		# While the page still shows the game loading, not as the player's click starts
		# the music and the background's pan.
		Audio.warm_up(MUSIC)
		for row: Control in _rows():
			row.modulate.a = 0.0
		(%Background as MenuBackground).show_half(true)
		(%TitleCard as TitleCard).open()
	else:
		_start_music()
		# Deferred, as the grab_focus docs advise for a call from _ready().
		FocusRing.grab.call_deferred(_first_button())


func _start_music() -> void:
	_music_started = true
	var playing := Audio.get_music()
	if playing and playing.resource_path == ENDING_MUSIC_PATH:
		return
	Audio.play_music(MUSIC)


func _on_title_card_started() -> void:
	_start_music()
	var gone := (%TitleCard as TitleCard).leave()
	if Online.needs_consent():
		(%DataConsent as DataConsent).open()
	else:
		_come_in(gone)


func _on_data_consent_answered() -> void:
	_come_in(DataConsent.CARD_OUT_SECONDS)


# The background pans to the bus and the menu's rows come in, [param gone] seconds after
# what covered them starts to fade.
func _come_in(gone: float) -> void:
	(%Background as MenuBackground).pan_to(false)
	# As the campaign and credits screens' rows do, the rows wait for the pan to all but settle.
	var delay := gone if Settings.reduce_motion else MenuBackground.PAN_SECONDS * 0.8
	var rows := _rows()
	var tween := create_tween().set_parallel()
	var shift := 0.0 if Settings.reduce_motion else -MenuScreen.SHIFT
	var end := 0.0
	for i: int in rows.size():
		var row: Control = rows[i]
		var rest := row.position.x
		row.position.x = rest + shift
		var start := delay + i * MenuScreen.ENTER_STAGGER
		for property: NodePath in [^"position:x", ^"modulate:a"]:
			var to: float = rest if property == ^"position:x" else 1.0
			(
				tween
				. tween_property(row, property, to, MenuScreen.ENTER_SECONDS)
				. set_delay(start)
				. set_ease(Tween.EASE_OUT)
				. set_trans(Tween.TRANS_EXPO)
			)
		end = start + MenuScreen.ENTER_SECONDS
	tween.tween_callback(FocusRing.grab.bind(_first_button())).set_delay(end)


# Continue, naming the level, and Levels while a level is in progress, else Play.
func _show_level_buttons() -> void:
	var level := Campaign.get_in_progress()
	%ContinueButton.visible = level != null
	%LevelsButton.visible = level != null
	%PlayButton.visible = level == null
	if level:
		%Where.text = level.title


func _first_button() -> Button:
	return %ContinueButton if %ContinueButton.visible else %PlayButton


# The logo and each plate shown, top to bottom, then the galactic transmission, which
# stagger out as a screen opens.
func _rows() -> Array[Control]:
	var rows: Array[Control] = [%LogoMargin]
	for plate: Control in %Items.get_children():
		if plate.visible:
			rows.append(plate)
	rows.append(%GalacticTransmission)
	return rows


func _on_continue_button_pressed() -> void:
	Campaign.play(Campaign.get_in_progress())


func _on_play_button_pressed() -> void:
	%CampaignScreen.open(%Home, _rows)


func _on_levels_button_pressed() -> void:
	%CampaignScreen.open(%Home, _rows)


func _on_settings_button_pressed() -> void:
	%SettingsMenu.open(%Home, _rows)


func _on_controls_button_pressed() -> void:
	%ControlsScreen.open(%Home, _rows)


func _on_credits_button_pressed() -> void:
	%CreditsScreen.open(%Home, _rows)


# Reset from the settings screen: the menu under it shows as on a first visit. Its
# Settings button keeps focus for when the screen closes.
func _on_settings_menu_campaign_reset() -> void:
	_show_level_buttons()
	_show_background()


# The ending's render once the player has seen one, else the usual picture.
func _show_background() -> void:
	var ending := Campaign.get_ending()
	(%Background as TextureRect).texture = (
		_usual_background if ending == Campaign.Ending.NONE else load(ENDING_BACKGROUNDS[ending])
	)


func _on_panned_screen_visibility_changed() -> void:
	# The screens' warm-up frame shows and hides them under the title card, which holds the
	# background on its right half until the player starts.
	if %TitleCard.visible:
		return
	var panned: bool = %CampaignScreen.is_open() or %CreditsScreen.is_open()
	(%Background as MenuBackground).pan_to(panned)


# The debug panel's Delete save: the menu shows as on a first visit, Play focused, and the
# next run has the tutorial.
func _debug_delete_save() -> void:
	Campaign.reset()
	_show_level_buttons()
	_show_background()
	FocusRing.grab(_first_button())


# The debug panel's Voice lab: the scene for trying the alien voices.
func _debug_voice_lab() -> void:
	SceneFlow.go_to(VOICE_LAB_SCENE)


# The debug panel's Mixer: the scene for setting how loud each sound and voice is.
func _debug_mixer() -> void:
	SceneFlow.go_to(MIXER_SCENE)


func _on_quit_button_pressed() -> void:
	# Quits the way the window's close button does, so Talo sends its queued events first.
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
