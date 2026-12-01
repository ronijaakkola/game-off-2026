class_name Notice
extends Control
## One notice in the [NoticeStack]: an icon and a line of text on a card, coloured by its
## [enum Kind], with an optional action button and an optional close button on the right.
## Each {name} of [constant ControlIcons.ICONS] in the text shows as its icon.
## The notice is the card's slot in the stack: it is as tall as the card plus the gap under
## it, so shrinking it closes the gap. [method dismiss] fades the card out, then shrinks the
## slot and frees it, even while the game is paused. Under Reduce motion the card only
## fades, and the gap closes at once.
## A call's phone rattles every [constant RING_PAUSE] seconds while it shows, except under
## Reduce motion, and its ringtone plays on a loop until it starts to leave, started on the
## music's next beat, and again on one when the notices come back or the game resumes.
## A call can show its caller ([method show_caller]): a taller card with their photo, their
## name over the line, and a decline button for a call the player may turn down.

## The action button was pressed. The notice dismisses itself after.
signal action_pressed
## The decline button was pressed. The notice dismisses itself after.
signal declined
## The notice started to leave, by its close button, its action, its time running out or
## [method dismiss].
signal dismissed

enum Kind { TUTORIAL, INFO, WARNING, ERROR, CALL }

## Pixels between this card and the one under it.
const GAP := 8.0
## Seconds for the card to rise in, and to fade out.
const ENTER_SECONDS := 0.3
const EXIT_SECONDS := 0.18
## Seconds for the gap to close once the card is gone.
const CLOSE_GAP_SECONDS := 0.25
## How far under its place the card starts and ends, in pixels, and how small.
const RISE := 8.0
const START_SCALE := 0.96
const END_SCALE := 0.97
## Seconds between a call's rattles, and how far the phone tips each way, in radians, on
## each swing of one: wide first, then dying out.
const RING_PAUSE := 1.6
const RING_SWINGS: Array[float] = [0.3, -0.3, 0.24, -0.18, 0.1, 0.0]
const RING_SWING_SECONDS := 0.06
## A call's ringtone, which its import loops, and the seconds it takes to fade once the call
## starts to leave.
const RINGTONE := preload("res://game/solar_system/ringtone.ogg")
const RINGTONE_FADE_SECONDS := 0.15

const DIM := Color(0.957, 0.945, 1, 0.651)
const ICONS: Dictionary[Kind, Texture2D] = {
	Kind.TUTORIAL: preload("res://game/solar_system/icons/circle_help.svg"),
	Kind.INFO: preload("res://game/solar_system/icons/info.svg"),
	Kind.WARNING: preload("res://shared/icons/triangle_alert.svg"),
	Kind.ERROR: preload("res://game/solar_system/icons/circle_alert.svg"),
	Kind.CALL: preload("res://shared/icons/phone_call.svg"),
}
const ICON_COLORS: Dictionary[Kind, Color] = {
	Kind.TUTORIAL: DIM,
	Kind.INFO: DIM,
	Kind.WARNING: Color(0.98, 0.8, 0.38),
	Kind.ERROR: Color(0.949, 0.302, 0.4),
	Kind.CALL: Color(0.812, 0.745, 1),
}
## How much of the call card's colour covers the screen behind it, in place of the glass's own.
const CALL_FILL_OPACITY := 0.85
## A call showing its caller: the name for one the player doesn't know yet, the phone's
## size and the gap after it on the line under the name.
const UNKNOWN_CALLER := "Unknown caller"
const CALLER_ICON_SIZE := 11.0
const CALLER_LINE_GAP := 5
const PANELS: Dictionary[Kind, StringName] = {
	Kind.TUTORIAL: &"NoticePanel",
	Kind.INFO: &"NoticePanel",
	Kind.WARNING: &"WarningNoticePanel",
	Kind.ERROR: &"ErrorNoticePanel",
	Kind.CALL: &"CallNoticePanel",
}

# From 1 while it shows to 0 once its gap has closed.
var _open := 1.0
var _kind := Kind.INFO
# What it says, as given, control icons still as their {name}.
var _text := ""
# What the action button reads, and the credits it costs, or 0 for none.
var _action := ""
var _action_price := 0
# Seconds until it closes by itself, or 0 for never.
var _seconds := 0.0
var _leaving := false
# Pushed while the stack was hidden: it comes in once the stack shows.
var _postponed := false
var _held := false
# The card's rise and fade, and the gap closing.
var _motion: Tween
var _gap: Tween
# Counts down to dismissing it, when it closes by itself.
var _life: Tween
# Has the caller say the line, for one that talks ([method talk]).
var _talk: NoticeTalk
var _talker: Transmission
# A call's phone rattling, on a loop.
var _ring: Tween
# A call's ringtone, and its fade as the call leaves.
var _ringtone: AudioStreamPlayer
var _ringtone_fade: Tween
# The wait for the music's beat before the ringtone starts.
var _ringtone_start: Tween


func _notification(what: int) -> void:
	# The music plays through a pause, so the ringtone comes back on its beat.
	if what == NOTIFICATION_UNPAUSED and _ringtone and not _held and not _leaving:
		_ringtone.stop()
		_ring_on_beat()


func _ready() -> void:
	var card := %Card as Control
	card.resized.connect(_fit)
	resized.connect(_fit)
	(%ActionButton as Button).pressed.connect(_on_action_pressed)
	(%DeclineButton as Button).pressed.connect(_on_decline_pressed)
	(%CloseButton as Button).pressed.connect(dismiss)
	if _talk:
		# A wrapping line starts narrow and tall, and the card, in no container, grows to
		# hold it and would stay that tall: it shrinks back as the line finds its width.
		(%Label as Control).resized.connect(card.reset_size)
	_fit()


## Sets what it says and does: its [param kind], its [param text], whether it has a close
## button, an action button reading [param action] (none when empty), and the
## [param seconds] after which it closes by itself (never when 0). Call it before it enters
## the tree.
func setup(kind: Kind, text: String, closable: bool, seconds: float, action: String) -> void:
	var icon := %Icon as TextureRect
	icon.texture = ICONS[kind]
	icon.self_modulate = ICON_COLORS[kind]
	var card := %Card as PanelContainer
	card.theme_type_variation = PANELS[kind]
	if kind == Kind.CALL:
		var glass := card.material.duplicate() as ShaderMaterial
		glass.set_shader_parameter(&"fill_opacity", CALL_FILL_OPACITY)
		card.material = glass
	(%Glow as Control).visible = kind == Kind.CALL
	_text = text
	ControlIcons.write(%Label as RichTextLabel, text)
	(%CloseButton as Button).visible = closable
	show_action(action)
	_kind = kind
	_seconds = seconds


## Has the action button read [param action], or takes it away when empty, keeping any
## price [method price_action] gave it.
func show_action(action: String) -> void:
	_action = action
	_write_action()


## Has the action button show [param credits] after its label, by a gold dollar sign, as
## what pressing it costs: "Tow $100".
func price_action(credits: int) -> void:
	_action_price = credits
	_write_action()


func _write_action() -> void:
	var button := %ActionButton as InlineIconButton
	button.clear_line()
	button.add_text(_action)
	if _action_price > 0:
		button.add_text(" ")
		button.add_icon(CreditsCounter.DOLLAR, CreditsCounter.COLOR, "$")
		button.add_text(CreditsCounter.group_digits(_action_price))
	button.visible = not _action.is_empty()
	# Without a button the text keeps the card's full padding on the right.
	(%End as Control).visible = _action.is_empty() and not (%CloseButton as Button).visible


## Shows who calls, on a call [method setup] made: [param caller]'s photo, rendered in
## [param studio], and name over the line, or their outline and "Unknown caller", or the
## caller's own [member Transmission.unknown_name], when the player doesn't [param known]
## them yet, and with [param declinable] a decline button
## left of the action. Call it before it enters the tree.
func show_caller(
	caller: Transmission, known: bool, declinable: bool, studio: PortraitStudio
) -> void:
	(%Card as PanelContainer).theme_type_variation = &"CallerNoticePanel"
	var photo := %CallerPhoto as CallerPhoto
	photo.studio = studio
	photo.show_caller(caller, known)
	photo.show()
	var caller_name := %CallerName as Label
	var unknown := caller.unknown_name if caller.unknown_name else UNKNOWN_CALLER
	caller_name.text = caller.caller_name if known else unknown
	caller_name.show()
	(%Line as HBoxContainer).add_theme_constant_override(&"separation", CALLER_LINE_GAP)
	(%Icon as Control).custom_minimum_size = Vector2.ONE * CALLER_ICON_SIZE
	(%Label as RichTextLabel).theme_type_variation = &"DimRichTextLabel"
	(%DeclineButton as Button).visible = declinable


## Has the caller [method show_caller] showed say the line as it comes in, typing out in
## their voice while their photo bobs ([NoticeTalk]), as a lighter transmission, with no
## icon before it. The line is BBCode, with the tags a transmission's text has, and wraps
## onto more lines when it is long, the card growing with it. Its
## countdown to closing by itself starts once they have said it all. Call it after
## [method show_caller] and before it enters the tree.
func talk(caller: Transmission) -> void:
	(%IconNudge as Control).hide()
	var line := %Label as RichTextLabel
	line.theme_type_variation = &"BodyRichTextLabel"
	# Moving letters may reach past the line's own box.
	line.clip_contents = false
	line.bbcode_enabled = true
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.install_effect(MoneyEffect.new())
	line.install_effect(ShoutEffect.new())
	line.text = TransmissionPanel.held_still(_text)
	_talker = caller
	_talk = NoticeTalk.new()
	add_child(_talk)


## Dismisses it the first time [param trigger] fires, such as a tutorial once the player
## does what it says or a warning once its cause is gone. Returns the notice, so it chains
## onto [method NoticeStack.push]. The connection goes with the notice when it is freed.
func close_on(trigger: Signal) -> Notice:
	trigger.connect(_dismiss_on_trigger, CONNECT_ONE_SHOT)
	return self


# Takes whatever the trigger sends.
func _dismiss_on_trigger(..._args: Array) -> void:
	dismiss()


## The text it shows, each control icon still written as its {name}, or for a line said,
## the line without its tags.
func get_text() -> String:
	if _talk:
		return (%Label as RichTextLabel).get_parsed_text()
	return _text


## Whether it has started to leave.
func is_leaving() -> bool:
	return _leaving


## Keeps it out of sight until [method hold] lets it go, for a notice pushed while the
## stack is hidden.
func postpone() -> void:
	_postponed = true
	(%Card as Control).modulate.a = 0.0


## With [param held], stops its countdown and the phone while the stack is hidden; without,
## carries on, or brings it in if it was postponed.
func hold(held: bool) -> void:
	_held = held
	if not held and _postponed:
		_postponed = false
		enter()
		return
	if _ringtone and not _leaving:
		# The music carries on while it is held, so it comes back on the beat, not where it left.
		if _ringtone_start:
			_ringtone_start.kill()
		_ringtone.stop()
		if not held:
			_ring_on_beat()
	if _talk:
		_talk.hold(held)
	for tween: Tween in [_life, _ring]:
		if not tween or not tween.is_valid():
			continue
		if held:
			tween.pause()
		else:
			tween.play()


## Rises the card into place from just under it, fading in.
func enter() -> void:
	var card := %Card as Control
	card.modulate.a = 0.0
	if not Settings.reduce_motion:
		card.position.y = RISE
		card.scale = Vector2.ONE * START_SCALE
	_motion = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_motion.tween_property(card, ^"modulate:a", 1.0, ENTER_SECONDS)
	_motion.tween_property(card, ^"position:y", 0.0, ENTER_SECONDS)
	_motion.tween_property(card, ^"scale", Vector2.ONE, ENTER_SECONDS)
	if _talk:
		var done := _start_life if _seconds > 0.0 else func() -> void: pass
		_talk.start(%Label as RichTextLabel, %CallerPhoto as CallerPhoto, _talker, done)
	elif _seconds > 0.0:
		_start_life()
	if _kind == Kind.CALL:
		_start_ringtone()
		if not Settings.reduce_motion:
			_start_ring()


## Starts its countdown to closing by itself over from the whole time, for a notice whose
## cause came up again. Does nothing for one that never closes by itself, one not yet in,
## whose countdown starts as it comes in, or one leaving. Held, it stays held.
func prolong() -> void:
	if _leaving or not _life or not _life.is_valid():
		return
	var held := not _life.is_running()
	_life.kill()
	_start_life()
	if held:
		_life.pause()


func _start_life() -> void:
	_life = create_tween()
	_life.tween_interval(_seconds)
	_life.tween_callback(dismiss)


## Fades the card out, sinking it a little, then closes its gap and frees it. From wherever
## the card is, so it can leave while still coming in. Does nothing once it is leaving.
func dismiss() -> void:
	if _leaving:
		return
	_leaving = true
	# It finishes leaving even if the game pauses, as it does when an Answer opens a
	# transmission.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# One that never came in stays out: showing the stack mustn't bring it back.
	_postponed = false
	if _life:
		_life.kill()
	if _talk:
		_talk.stop()
	(%Card as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stop_ringtone()
	dismissed.emit()
	var card := %Card as Control
	var still := Settings.reduce_motion
	if _motion:
		_motion.kill()
	_motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.tween_property(card, ^"modulate:a", 0.0, EXIT_SECONDS)
	if not still:
		_motion.tween_property(card, ^"position:y", RISE * 0.75, EXIT_SECONDS)
		_motion.tween_property(card, ^"scale", Vector2.ONE * END_SCALE, EXIT_SECONDS)
	_motion.chain().tween_callback(_close_gap.bind(still))


# Rattles the phone, wide then dying out, round its middle, then rests; again and again.
func _start_ring() -> void:
	var icon := %Icon as Control
	icon.pivot_offset = icon.custom_minimum_size / 2.0
	_ring = create_tween().set_loops()
	_ring.tween_interval(RING_PAUSE)
	for swing: float in RING_SWINGS:
		_ring.tween_property(icon, ^"rotation", swing, RING_SWING_SECONDS).set_trans(
			Tween.TRANS_SINE
		)


# Its own player, not Audio.play_sfx: the ringtone has to stop when the call does.
func _start_ringtone() -> void:
	_ringtone = AudioStreamPlayer.new()
	_ringtone.stream = RINGTONE
	_ringtone.bus = Audio.BUS_NAMES[Audio.Bus.SFX]
	_ringtone.volume_linear = Audio.get_clip_volume(RINGTONE)
	add_child(_ringtone)
	_ring_on_beat()


# Starts the ringtone on the music's next beat. Its loop is whole beats long, so it then
# stays in time with the music.
func _ring_on_beat() -> void:
	var wait := Audio.seconds_to_beat()
	if wait <= 0.0:
		_ringtone.play()
		return
	_ringtone_start = create_tween()
	_ringtone_start.tween_interval(wait)
	_ringtone_start.tween_callback(_ringtone.play)


func _stop_ringtone() -> void:
	if not _ringtone:
		return
	if _ringtone_start:
		_ringtone_start.kill()
	_ringtone_fade = create_tween()
	_ringtone_fade.tween_property(_ringtone, ^"volume_linear", 0.0, RINGTONE_FADE_SECONDS)
	_ringtone_fade.tween_callback(_ringtone.stop)


func _close_gap(still: bool) -> void:
	if still:
		queue_free()
		return
	_gap = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_gap.tween_method(_set_open, _open, 0.0, CLOSE_GAP_SECONDS)
	_gap.tween_callback(queue_free)


func _set_open(open: float) -> void:
	_open = open
	_fit()


# Sizes the slot to the card and its gap, and centres the card in it, scaling from its
# bottom middle.
func _fit() -> void:
	var card := %Card as Control
	custom_minimum_size = Vector2(card.size.x, (card.size.y + GAP) * _open)
	card.position.x = (size.x - card.size.x) / 2.0
	card.pivot_offset = Vector2(card.size.x / 2.0, card.size.y)


func _on_action_pressed() -> void:
	action_pressed.emit()
	dismiss()


func _on_decline_pressed() -> void:
	declined.emit()
	dismiss()
