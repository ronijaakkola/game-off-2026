class_name TransmissionPanel
extends CanvasLayer
## The transmission modal: a [Transmission]'s caller on their screen beside what they say,
## in the middle of the screen over a dimmed, paused game. It holds the game paused while it
## shows, with the pause menu's [method PauseMenu.hold], so the pause menu closing over it
## leaves the game paused, and muffles the music while it shows. It processes always, so
## it animates while paused, and its layer sits over the HUD and under the pause menu.
## It opens in steps: the tube turns on, then the caller says their text a letter at a
## time at a speaking pace, a beat between words and a pause at each comma and full stop,
## talking as they do and falling quiet in the pauses, in their race's [Voice]. Only then do
## the quest, the reward and the buttons fade in one after another. A click on the modal
## before that shows it all at once.
## A caller who sits in the dark and has an [member Transmission.opening] says that first;
## then the text waits while the lights come on over them, and they go on with the rest.
## A transmission with another to follow ([member Transmission.then]) doesn't close when it
## is answered: its text and buttons fade out, and the caller says the next one on the same
## screen.

## The player answered: [param accepted] is true for the primary button.
signal answered(accepted: bool)

const FLASK_ICON := preload("res://shared/icons/flask_conical.svg")
## How wide an answer's icon draws, in pixels.
const ANSWER_ICON_SIZE := 16
## The button colours an answer's icon takes from its label's.
const ICON_COLORS: Array[StringName] = [
	&"icon_normal_color",
	&"icon_hover_color",
	&"icon_pressed_color",
	&"icon_focus_color",
	&"icon_hover_pressed_color",
]
## Seconds the scrim and the modal take to come in, and to go.
const FADE_IN_SECONDS := 0.4
const FADE_OUT_SECONDS := 0.2
## How small the modal starts as it comes in.
const START_SCALE := 0.96
## Seconds after opening before the caller starts talking: once the tube is on, and a beat.
const TALK_DELAY := TransmissionScreen.ON_SECONDS + 0.35
## How much each wait varies either way, as a share of it, so the pace isn't mechanical.
const PACE_JITTER := 0.35
## A pause at least this long stops the talking until the next word starts.
const QUIET_SECONDS := 0.2
## Seconds after the last word before the rest comes in, so the player finishes reading.
const CASCADE_BEAT := 0.4
## Seconds each of the quest, the reward and the buttons takes to come in, and from one
## starting to the next; a skip runs it tighter and with no beat.
const CASCADE_SECONDS := 0.5
const CASCADE_STEP := 0.18
const SKIP_STEP := 0.08
## How far each rises as it comes in, in pixels, in [method _cascaded]'s order: the most for
## what matters most.
const CASCADE_RISE: Array[float] = [8.0, 6.0, 4.0]
## Seconds into closing before the modal fades: once the tube has shut, and a beat on its
## dark screen. And how small the modal ends.
const CLOSE_DELAY := TransmissionScreen.OFF_SECONDS + 0.15
const END_SCALE := 0.98
## Seconds the text waits once the lights are on over the caller, before they go on.
const LIT_BEAT := 0.6
## Seconds an answered transmission's text and buttons take to fade out before the next
## one the caller says, and the beat before they start on it.
const NEXT_FADE_SECONDS := 0.25
const NEXT_BEAT := 0.3
## A reward's colour, as a gain.
const GAIN_COLOR := Color(0.549, 0.851, 0.4)
## How strongly a research reward's chip is tinted in the research points' colour.
const CHIP_TINT := 0.18

var _transmission: Transmission
var _revealed := false
# How many letters of the text are the caller's opening, said in the dark, and whether the
# lights are on over them.
var _opening_letters := 0
var _lit := true
# Whether it is closing, after an answer.
var _answering := false
# The one tween for each thing that moves: the scrim and modal fading in and out, the text,
# and the cascade.
var _fade: Tween
var _typing: Tween
var _cascade: Tween

# The stops a quest asks for after its planet, while it has some.
var _stops: HBoxContainer


func _ready() -> void:
	hide()
	(%Message as RichTextLabel).install_effect(MoneyEffect.new())
	(%Message as RichTextLabel).install_effect(ShoutEffect.new())


# The pause and the muffled music are the modal's while it shows, so they go with it.
func _exit_tree() -> void:
	if visible:
		PauseMenu.release(self)
		Audio.muffle_music(false)


## Whether a transmission shows.
func is_open() -> bool:
	return visible


## The caller's voice, which blips along with the text.
func get_voice() -> VoiceSpeaker:
	return %Voice as VoiceSpeaker


## Shows [param transmission] and pauses the game until the player answers it.
func open(transmission: Transmission) -> void:
	_transmission = transmission
	_answering = false
	PauseMenu.hold(self)
	Audio.muffle_music(true)
	_fill(transmission)
	var voice := get_voice()
	voice.begin(transmission.race, transmission.caller_name)
	voice.play_mood(transmission.mood)
	show()
	var still := Settings.reduce_motion
	var modal := %Modal as Control
	modal.pivot_offset = modal.size * 0.5
	modal.scale = Vector2.ONE if still else Vector2.ONE * START_SCALE
	(%Root as Control).modulate.a = 0.0
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	_fade.tween_property(%Root, "modulate:a", 1.0, FADE_IN_SECONDS).set_trans(Tween.TRANS_CUBIC)
	_fade.tween_property(modal, "scale", Vector2.ONE, FADE_IN_SECONDS).set_trans(Tween.TRANS_EXPO)
	(%Screen as TransmissionScreen).turn_on()
	if transmission.promotion:
		# With the picture, or at once when the text shows at once.
		(%PromotionMark as PromotionMark).come_in(0.0 if still else TransmissionScreen.ON_SECONDS)
	else:
		(%PromotionMark as PromotionMark).clear()
	_say_text(TALK_DELAY)


# The caller says the text shown from its start, [param delay] seconds from now, with the
# rest hidden until they have; under Reduce motion it all shows at once.
func _say_text(delay: float) -> void:
	_revealed = false
	for part: Control in _cascaded():
		part.modulate.a = 0.0
	_set_buttons_live(false)
	var message := %Message as RichTextLabel
	message.modulate.a = 1.0
	message.visible_characters = 0
	if _typing:
		_typing.kill()
	if Settings.reduce_motion:
		_reveal(true)
		return
	var voice := get_voice()
	_typing = create_tween()
	_typing.tween_interval(delay)
	var text := message.get_parsed_text()
	for i: int in text.length():
		if i == _opening_letters and not _lit:
			_typing.tween_callback(_light_up)
			_typing.tween_interval(TransmissionScreen.LIGHT_SECONDS + LIT_BEAT)
		var wait := TalkPace.wait_after(text[i])
		_typing.tween_callback(_say.bind(i + 1, wait < QUIET_SECONDS))
		var jitter := randf_range(1.0 - PACE_JITTER, 1.0 + PACE_JITTER)
		_typing.tween_interval(wait * jitter / voice.get_typing_speed())
	_typing.tween_callback(_reveal.bind(false))


# The lights come on over a caller who sat in the dark, and they fall quiet meanwhile.
func _light_up() -> void:
	if _lit:
		return
	_lit = true
	_set_talking(false)
	(%Screen as TransmissionScreen).light_up(_transmission)


# Shows the first [param letters] letters, talking unless a pause comes next.
func _say(letters: int, talking: bool) -> void:
	var message := %Message as RichTextLabel
	message.visible_characters = letters
	_set_talking(talking)
	get_voice().letter(message.get_parsed_text(), letters - 1)


## Shows the whole text at once and fades in the rest, as a click on the modal does.
func skip() -> void:
	if not _revealed:
		get_voice().stop()
		(%PromotionMark as PromotionMark).settle()
		_reveal(true)


## Answers it as the accept button would. Does nothing unless it is open, or once it is
## closing.
func accept() -> void:
	if is_open() and not _answering:
		_answer(true)


## Closes it as the decline button would, as when what it belongs to is skipped. Does
## nothing unless it is open, or once it is closing.
func close() -> void:
	if is_open() and not _answering:
		_answer(false)


func _on_modal_gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and not _revealed:
		skip()
		(%Modal as Control).accept_event()


func _on_accept_button_pressed() -> void:
	_answer(true)


func _on_decline_button_pressed() -> void:
	_answer(false)


func _answer(accepted: bool) -> void:
	if _transmission.then:
		_say_next(_transmission.then)
		return
	_answering = true
	# Closed while the caller still talks, as when what it belongs to is skipped, they stop.
	if not _revealed:
		if _typing:
			_typing.kill()
		get_voice().stop()
		_set_talking(false)
	_set_buttons_live(false)
	Audio.muffle_music(false)
	(%Screen as TransmissionScreen).turn_off()
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade.tween_property(%Root, "modulate:a", 0.0, FADE_OUT_SECONDS).set_delay(CLOSE_DELAY)
	if not Settings.reduce_motion:
		var modal := %Modal as Control
		modal.pivot_offset = modal.size * 0.5
		_fade.tween_property(modal, "scale", Vector2.ONE * END_SCALE, FADE_OUT_SECONDS).set_delay(
			CLOSE_DELAY
		)
	await _fade.finished
	hide()
	(%Screen as TransmissionScreen).clear()
	PauseMenu.release(self)
	answered.emit(accepted)


# The answered transmission's text and buttons fade out, and the caller says [param next]
# on the same screen, in the same voice.
func _say_next(next: Transmission) -> void:
	# A new line for the voice: what the last one's blips covered doesn't hush this one.
	get_voice().begin(_transmission.race, _transmission.caller_name)
	_transmission = next
	_set_buttons_live(false)
	if _typing:
		_typing.kill()
	if _cascade:
		_cascade.kill()
	_cascade = create_tween().set_parallel()
	for part: Control in _cascaded() + [%Message as Control]:
		_cascade.tween_property(part, "modulate:a", 0.0, NEXT_FADE_SECONDS)
	await _cascade.finished
	_fill_words(next)
	_say_text(NEXT_BEAT)


# The text in full, then, after a beat to finish reading, the quest, the reward and the
# buttons fade and rise in one after another. A skip has no beat and a tighter stagger.
# Under Reduce motion they only fade.
func _reveal(skipped: bool) -> void:
	_revealed = true
	if _typing:
		_typing.kill()
	_light_up()
	(%Message as RichTextLabel).visible_characters = -1
	_set_talking(false)
	if _cascade:
		_cascade.kill()
	var still := Settings.reduce_motion
	if not still:
		# Each part rises back to where its container put it, so the containers lay out
		# the shown text first: a skip in the frame the modal opened has no layout yet.
		await get_tree().process_frame
	_cascade = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	var delay := 0.0 if skipped else CASCADE_BEAT
	var parts := _cascaded()
	for i: int in parts.size():
		var part := parts[i]
		if not part.visible:
			continue
		_cascade.tween_property(part, "modulate:a", 1.0, CASCADE_SECONDS).set_delay(delay)
		if not still:
			var rest := part.position.y
			part.position.y = rest + CASCADE_RISE[i]
			_cascade.tween_property(part, "position:y", rest, CASCADE_SECONDS).set_delay(delay)
		if part == %Buttons:
			_cascade.tween_callback(_set_buttons_live.bind(true)).set_delay(delay)
		delay += SKIP_STEP if skipped else CASCADE_STEP


# What fades in after the text, in order.
func _cascaded() -> Array[Control]:
	return [%Quest, %Reward, %Buttons]


func _set_talking(value: bool) -> void:
	(%Screen as TransmissionScreen).talking = value


# Buttons take no clicks until they show, so a click that skips the text can't land on
# one. A click on one then reaches the modal and skips instead.
func _set_buttons_live(live: bool) -> void:
	for button: Button in [%AcceptButton, %DeclineButton]:
		button.mouse_filter = Control.MOUSE_FILTER_STOP if live else Control.MOUSE_FILTER_IGNORE
		button.focus_mode = Control.FOCUS_ALL if live else Control.FOCUS_NONE


func _fill(transmission: Transmission) -> void:
	(%Screen as TransmissionScreen).show_caller(transmission)
	(%CallerName as Label).text = transmission.caller_name
	(%Destination as Control).visible = transmission.destination != null
	(%DestinationIcon as PlanetIcon).planet = transmission.destination
	(%DestinationLabel as Label).text = _planet_name(transmission.destination)
	_fill_words(transmission)


## [param text] without Godot's moving effects under Reduce motion, which they don't heed
## on their own; the words inside them stay.
static func held_still(text: String) -> String:
	if not Settings.reduce_motion:
		return text
	var moving := RegEx.create_from_string("\\[/?(wave|shake|tornado|rainbow|pulse)( [^\\]]*)?\\]")
	return moving.sub(text, "", true)


# What [param transmission] says and asks, and its buttons: all but who calls.
func _fill_words(transmission: Transmission) -> void:
	var message := %Message as RichTextLabel
	_lit = not (transmission.shadowed and transmission.opening)
	_opening_letters = 0
	message.text = held_still(transmission.text)
	if not _lit:
		message.text = held_still(transmission.opening)
		_opening_letters = message.get_parsed_text().length()
		message.text = held_still(transmission.opening + " " + transmission.text)
	(%Quest as Control).visible = transmission.is_quest()
	(%QuestLabel as Label).text = transmission.quest
	(%FlagIconNudge as Control).visible = transmission.quest_flag
	(%QuestPlanetIcon as PlanetIcon).planet = transmission.quest_planet
	var about := _planet_name(transmission.quest_planet) + " " + transmission.quest_condition
	(%QuestPlanetLabel as Label).text = about.strip_edges()
	(%QuestPlanet as Control).visible = transmission.quest_planet != null
	_fill_stops(transmission.quest_stops)
	_fill_reward(transmission)
	(%AcceptButton as Button).text = transmission.accept_text
	(%DeclineButton as Button).text = transmission.decline_text
	(%DeclineButton as Button).visible = transmission.decline_text != ""
	# After the look, so each icon takes its button's label colour.
	_set_icon(%AcceptButton as Button, transmission.accept_icon)
	_set_icon(%DeclineButton as Button, transmission.decline_icon)


# [param button] shows [param icon] before its label, in its label's colour, or none.
func _set_icon(button: Button, icon: Texture2D) -> void:
	button.icon = icon
	button.add_theme_constant_override(&"icon_max_width", ANSWER_ICON_SIZE)
	for state: StringName in ICON_COLORS:
		button.add_theme_color_override(state, button.get_theme_color(&"font_color"))


# After the quest's planet, "then" and the icon of each of [param stops] in order, as a
# VIP's tour, each nudged down onto the text's line as the quest's planet's is, the first
# twice as far from "then" as they are from each other. Nothing with none.
func _fill_stops(stops: Array[Planet]) -> void:
	if _stops:
		_stops.queue_free()
		_stops = null
	if stops.is_empty():
		return
	_stops = HBoxContainer.new()
	_stops.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stops.add_theme_constant_override(&"separation", 4)
	var then := Label.new()
	then.theme_type_variation = &"TinyLabel"
	then.add_theme_color_override(
		&"font_color", (%QuestLabel as Label).get_theme_color(&"font_color")
	)
	then.text = "then"
	_stops.add_child(then)
	var first := %QuestPlanetIconNudge as MarginContainer
	for stop: Planet in stops:
		var nudge := MarginContainer.new()
		nudge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nudge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nudge.add_theme_constant_override(&"margin_top", first.get_theme_constant(&"margin_top"))
		if _stops.get_child_count() == 1:
			nudge.add_theme_constant_override(&"margin_left", 4)
		var icon := PlanetIcon.new()
		icon.custom_minimum_size = (%QuestPlanetIcon as Control).custom_minimum_size
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.planet = stop
		nudge.add_child(icon)
		_stops.add_child(nudge)
	(%QuestPlanet as Control).add_sibling(_stops)


func _fill_reward(transmission: Transmission) -> void:
	(%Reward as Control).visible = transmission.has_reward()
	(%Credits as Control).visible = transmission.reward_credits > 0
	(%CreditsLabel as Label).text = str(transmission.reward_credits)
	var chips := %ResearchChips as Control
	for chip: Node in chips.get_children():
		chips.remove_child(chip)
		chip.queue_free()
	chips.visible = transmission.reward_research > 0
	if chips.visible:
		chips.add_child(_research_chip(transmission.reward_research))
	(%GadgetReward as Control).visible = transmission.reward_gadget != null


# A chip tinted in the research points' colour, with their flask and the points.
func _research_chip(points: int) -> Control:
	var color := ResearchCounter.COLOR
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color, CHIP_TINT)
	style.set_corner_radius_all(6)
	style.content_margin_left = 4.0
	style.content_margin_right = 6.0
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.custom_minimum_size.y = 20.0
	chip.add_theme_stylebox_override(&"panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	chip.add_child(row)
	var flask := TextureRect.new()
	flask.texture = FLASK_ICON
	flask.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flask.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flask.custom_minimum_size = Vector2(12, 12)
	flask.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	flask.self_modulate = color
	row.add_child(flask)
	var label := Label.new()
	label.theme_type_variation = &"StrongLabel"
	label.add_theme_color_override(&"font_color", GAIN_COLOR)
	label.text = str(points)
	row.add_child(label)
	return chip


func _planet_name(planet: Planet) -> String:
	if not planet:
		return ""
	return planet.display_name if planet.display_name else String(planet.name)
