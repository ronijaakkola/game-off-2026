class_name DataConsent
extends Control
## The data consent dialog: on the web, The Boss asks once whether the player shares their
## anonymous gameplay data. Their live portrait, in the dark as on their first calls, is a
## photo print pinned to the card's corner. The main menu opens it right after the title
## card's click, over the same picture, and the menu comes in once it closes. A scrim dims
## the picture and keeps the menu under it out of reach. One row's checkbox opens ticked,
## and Start keeps focus: Space or a click on the row flips the box, and Start keeps the
## answer ([method Online.answer_consent]) and closes the dialog. Esc and a click outside
## the card do nothing.
## It comes in as the title card's logo fades: the scrim dims the picture, the card grows
## in from nearly full size, and the photo print lands on its corner a beat later, settling
## into its tilt. Start fades the card and the scrim as the menu's pan starts. Under Reduce
## motion they only fade.

## The player pressed Start, with the box ticked or not.
signal answered

## Seconds the scrim takes to dim the picture, and to clear it once answered.
const SCRIM_IN_SECONDS := 0.35
const SCRIM_OUT_SECONDS := 0.3
## Seconds after the scrim starts that the card starts to come in, how long it takes, and
## how big it starts.
const CARD_DELAY := 0.16
const CARD_IN_SECONDS := 0.4
const CARD_START_SCALE := 0.96
## Seconds after the scrim starts that the photo print starts to land, how long it takes,
## and how big and how tilted it starts, before settling at its tilt in the scene.
const PRINT_DELAY := 0.3
const PRINT_SECONDS := 0.35
const PRINT_START_SCALE := 1.1
const PRINT_START_DEGREES := -9.0
## Seconds the card takes to go once answered, and how small it ends.
const CARD_OUT_SECONDS := 0.2
const CARD_END_SCALE := 0.98

var _motion: Tween
# The print's tilt as the scene sets it, where it lands.
var _print_rotation := 0.0
# Open and not yet answered: a second press of Start while it fades out does nothing.
var _asking := false


func _ready() -> void:
	_print_rotation = (%Print as Control).rotation


## Brings the dialog in, the box ticked and Start focused.
func open() -> void:
	(%ShareButton as Button).set_pressed_no_signal(true)
	_show_box(true)
	# Lent only while the dialog shows, so the studio renders nothing the rest of the time.
	var photo := %BossPhoto as CallerPhoto
	photo.studio = %Studio as PortraitStudio
	photo.show_caller(Transmission.from_boss(), true)
	show()
	_asking = true
	_come_in()
	FocusRing.grab(%StartButton as Control)


func _input(event: InputEvent) -> void:
	if not _asking:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_SPACE:
		var share := %ShareButton as Button
		share.button_pressed = not share.button_pressed
		Feedback.click_sound()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()


func _come_in() -> void:
	var scrim := %Scrim as Control
	var card := %Card as Control
	var photo_print := %Print as Control
	var still := Settings.reduce_motion
	for faded: Control in [scrim, card, photo_print]:
		faded.modulate.a = 0.0
	card.scale = Vector2.ONE * (1.0 if still else CARD_START_SCALE)
	photo_print.scale = Vector2.ONE * (1.0 if still else PRINT_START_SCALE)
	photo_print.rotation = _print_rotation if still else deg_to_rad(PRINT_START_DEGREES)
	_restart_motion()
	(
		_motion
		. tween_property(scrim, ^"modulate:a", 1.0, SCRIM_IN_SECONDS)
		. set_ease(Tween.EASE_OUT)
		. set_trans(Tween.TRANS_SINE)
	)
	_motion.tween_property(card, ^"modulate:a", 1.0, CARD_IN_SECONDS).set_delay(CARD_DELAY)
	(
		_motion
		. tween_property(card, ^"scale", Vector2.ONE, CARD_IN_SECONDS)
		. set_delay(CARD_DELAY)
		. set_ease(Tween.EASE_OUT)
		. set_trans(Tween.TRANS_EXPO)
	)
	_motion.tween_property(photo_print, ^"modulate:a", 1.0, PRINT_SECONDS / 2.0).set_delay(
		PRINT_DELAY
	)
	for property: NodePath in [^"scale", ^"rotation"]:
		var to: Variant = Vector2.ONE if property == ^"scale" else _print_rotation
		(
			_motion
			. tween_property(photo_print, property, to, PRINT_SECONDS)
			. set_delay(PRINT_DELAY)
			. set_ease(Tween.EASE_OUT)
			. set_trans(Tween.TRANS_QUART)
		)


# The card goes first and quickest; the scrim clears behind it as the menu pans in.
func _go() -> void:
	var card := %Card as Control
	_restart_motion()
	_motion.tween_property(card, ^"modulate:a", 0.0, CARD_OUT_SECONDS).set_ease(Tween.EASE_OUT)
	if not Settings.reduce_motion:
		(
			_motion
			. tween_property(card, ^"scale", Vector2.ONE * CARD_END_SCALE, CARD_OUT_SECONDS)
			. set_ease(Tween.EASE_OUT)
			. set_trans(Tween.TRANS_QUAD)
		)
	_motion.tween_property(%Scrim as Control, ^"modulate:a", 0.0, SCRIM_OUT_SECONDS)
	_motion.chain().tween_callback(_close)


func _restart_motion() -> void:
	if _motion:
		_motion.kill()
	_motion = create_tween().set_parallel()


func _show_box(ticked: bool) -> void:
	(%Tick as Control).visible = ticked


func _on_share_button_toggled(ticked: bool) -> void:
	_show_box(ticked)


func _on_start_button_pressed() -> void:
	if not _asking:
		return
	_asking = false
	Online.answer_consent((%ShareButton as Button).button_pressed)
	(%StartButton as Button).release_focus()
	_go()
	answered.emit()


func _close() -> void:
	hide()
	(%Studio as PortraitStudio).take_back(%BossPhoto)
