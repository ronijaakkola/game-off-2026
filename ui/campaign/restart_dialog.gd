class_name RestartDialog
extends Control
## Asks before a level starts over: restarting the level in progress, or playing a finished
## one again while another is in progress. It says what is lost and, past Level 1, what
## carries over. Cancel or Esc closes it; Restart level (or Play again) closes it and
## [signal confirmed]. It covers the screen with a dark scrim and takes the focus while open.
## It fades in as its card grows from [constant OPEN_SCALE], as the research screen does;
## Cancel fades it out as the card shrinks a little, and a confirm hides it at once, since
## the scene changes under it. Under Reduce motion it only fades.

## The player confirmed.
signal confirmed

## Seconds it takes to fade in, and its card to grow from [constant OPEN_SCALE].
const FADE_IN_SECONDS := 0.2
const OPEN_SECONDS := 0.25
const OPEN_SCALE := 0.97
## Seconds it takes to fade out, as its card shrinks to [constant CLOSE_SCALE].
const CLOSE_SECONDS := 0.15
const CLOSE_SCALE := 0.98

var _opener: Control
# Whether it waits for an answer: not once it is on its way out.
var _asking := false
var _fade: Tween


## Asks whether to start [param level] over, where the run is now in [param in_progress]:
## the same level is a restart, another a replay that ends that run.
func ask(level: Level, in_progress: Level) -> void:
	var number := Campaign.number(level)
	var replay := in_progress != null and in_progress != level
	if replay:
		(%Title as Label).text = "Play Level %d again?" % number
		(%Lost as Label).text = "Your run in Level %d ends." % Campaign.number(in_progress)
		(%ConfirmButton as Button).text = "Play again"
	else:
		(%Title as Label).text = "Restart Level %d?" % number
		(%Lost as Label).text = "Your progress in this run of Level %d is lost." % number
		(%ConfirmButton as Button).text = "Restart level"
	(%KeptRow as Control).visible = number > 1
	var earlier := "Level 1"
	if number == 3:
		earlier = "Levels 1 and 2"
	elif number > 3:
		earlier = "Levels 1 to %d" % (number - 1)
	(%Kept as Label).text = "Everything you earned in %s carries over." % earlier
	_opener = get_viewport().gui_get_focus_owner()
	_asking = true
	show()
	_come_in()
	FocusRing.grab(%CancelButton as Control)


func _come_in() -> void:
	# The card's container covers the screen, so its middle is the card's.
	var center := %Center as Control
	center.pivot_offset = center.size * 0.5
	center.scale = Vector2.ONE
	modulate.a = 0.0
	_restart_fade()
	_fade.tween_property(self, ^"modulate:a", 1.0, FADE_IN_SECONDS).set_ease(Tween.EASE_OUT)
	if not Settings.reduce_motion:
		center.scale = Vector2.ONE * OPEN_SCALE
		(
			_fade
			. tween_property(center, ^"scale", Vector2.ONE, OPEN_SECONDS)
			. set_trans(Tween.TRANS_QUART)
			. set_ease(Tween.EASE_OUT)
		)


# Gives the focus back at once, and hides at once too unless [param faded].
func _close(faded: bool) -> void:
	if not _asking:
		return
	_asking = false
	if is_instance_valid(_opener):
		FocusRing.grab(_opener)
	if not faded:
		if _fade:
			_fade.kill()
		hide()
		return
	_restart_fade()
	_fade.tween_property(self, ^"modulate:a", 0.0, CLOSE_SECONDS).set_ease(Tween.EASE_OUT)
	if not Settings.reduce_motion:
		(
			_fade
			. tween_property(%Center as Control, ^"scale", Vector2.ONE * CLOSE_SCALE, CLOSE_SECONDS)
			. set_trans(Tween.TRANS_QUAD)
			. set_ease(Tween.EASE_OUT)
		)
	_fade.chain().tween_callback(hide)


func _restart_fade() -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel()


func _on_cancel_button_pressed() -> void:
	_close(true)


func _on_confirm_button_pressed() -> void:
	# Still on screen as it fades out after Cancel, it has its answer already.
	if not _asking:
		return
	_close(false)
	confirmed.emit()


func _notification(what: int) -> void:
	# Hidden by its owner or with it, as the pause menu closing does, it is no longer
	# asking, and doesn't come back when its owner next shows.
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_asking = false
		if _fade:
			_fade.kill()
		hide()


func _unhandled_input(event: InputEvent) -> void:
	if _asking and is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_close(true)
