class_name ChoicePanel
extends CanvasLayer
## Two callers on the line at once, each with one answer: a wide modal with the first
## caller's screen ([TransmissionScreen]), name and words on the left, the second's
## mirrored on the right, and under each their own button, held to choose ([HoldButton]),
## since neither can be undone. [method open] shows it and pauses the game until one is
## held to the end; [signal chosen] says which once it has closed. It fades in growing a
## little as a transmission does, and the two tubes turn on together; under Reduce motion
## it only fades. The music is muffled while it shows.

## The player held the first caller's button to the end, or the second's.
signal chosen(first: bool)

## Seconds it takes to fade in, and out once an answer is held.
const FADE_IN_SECONDS := 0.4
const FADE_OUT_SECONDS := 0.2
## How big it starts as it fades in, and ends as it fades out.
const START_SCALE := 0.96
const END_SCALE := 0.98
## Seconds after the tubes start to turn off that it fades out.
const CLOSE_DELAY := TransmissionScreen.OFF_SECONDS + 0.15

var _fade: Tween
var _closing := false


func _ready() -> void:
	hide()
	(%FirstButton as HoldButton).confirmed.connect(_choose.bind(true))
	(%SecondButton as HoldButton).confirmed.connect(_choose.bind(false))
	for line: RichTextLabel in [%FirstLine, %SecondLine]:
		line.install_effect(MoneyEffect.new())
		line.install_effect(ShoutEffect.new())


# The pause and the muffled music are the modal's while it shows, so they go with it.
func _exit_tree() -> void:
	if visible:
		PauseMenu.release(self)
		Audio.muffle_music(false)


## Whether it shows.
func is_open() -> bool:
	return visible


## Shows [param first] on the left and [param second] on the right, each saying their
## [member Transmission.text], and pauses the game. Each one's button reads their
## [member Transmission.accept_text], over the line of [param notes] that is theirs.
func open(first: Transmission, second: Transmission, notes: Array[String]) -> void:
	_closing = false
	PauseMenu.hold(self)
	Audio.muffle_music(true)
	_fill(first, %FirstScreen, %FirstName, %FirstLine, %FirstLabel, %FirstNote, notes[0])
	_fill(second, %SecondScreen, %SecondName, %SecondLine, %SecondLabel, %SecondNote, notes[1])
	_set_buttons_live(true)
	show()
	var modal := %Modal as Control
	modal.pivot_offset = modal.size * 0.5
	modal.scale = Vector2.ONE if Settings.reduce_motion else Vector2.ONE * START_SCALE
	(%Root as Control).modulate.a = 0.0
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	_fade.tween_property(%Root, "modulate:a", 1.0, FADE_IN_SECONDS).set_trans(Tween.TRANS_CUBIC)
	_fade.tween_property(modal, "scale", Vector2.ONE, FADE_IN_SECONDS).set_trans(Tween.TRANS_EXPO)
	for screen: TransmissionScreen in [%FirstScreen, %SecondScreen]:
		screen.turn_on()
		screen.talking = true


## Chooses as holding the first caller's button to the end would, or the second's. Does
## nothing unless it is open, or once it is closing.
func choose(first: bool) -> void:
	_choose(first)


func _fill(
	caller: Transmission,
	screen: TransmissionScreen,
	named: Label,
	line: RichTextLabel,
	label: Label,
	note: Label,
	note_text: String
) -> void:
	screen.show_caller(caller)
	named.text = caller.caller_name
	line.text = TransmissionPanel.held_still(caller.text)
	label.text = caller.accept_text
	note.text = note_text


# The tubes turn off, it fades out, and the game runs again: then it says which was chosen.
func _choose(first: bool) -> void:
	if not is_open() or _closing:
		return
	_closing = true
	_set_buttons_live(false)
	Audio.muffle_music(false)
	for screen: TransmissionScreen in [%FirstScreen, %SecondScreen]:
		screen.talking = false
		screen.turn_off()
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade.tween_property(%Root, "modulate:a", 0.0, FADE_OUT_SECONDS).set_delay(CLOSE_DELAY)
	if not Settings.reduce_motion:
		var modal := %Modal as Control
		modal.pivot_offset = modal.size * 0.5
		var shrink := _fade.tween_property(
			modal, "scale", Vector2.ONE * END_SCALE, FADE_OUT_SECONDS
		)
		shrink.set_delay(CLOSE_DELAY)
	await _fade.finished
	hide()
	for screen: TransmissionScreen in [%FirstScreen, %SecondScreen]:
		screen.clear()
	PauseMenu.release(self)
	chosen.emit(first)


func _set_buttons_live(live: bool) -> void:
	for button: Button in [%FirstButton, %SecondButton]:
		button.mouse_filter = Control.MOUSE_FILTER_STOP if live else Control.MOUSE_FILTER_IGNORE
		button.focus_mode = Control.FOCUS_ALL if live else Control.FOCUS_NONE
