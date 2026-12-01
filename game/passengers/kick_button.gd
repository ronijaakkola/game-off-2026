class_name KickButton
extends Button
## A passenger card's one option, at the end of its name row: pressed, it kicks the
## passenger off the bus, or near their destination with the Express service drops them off
## there ([method show_drop_off]), and its tooltip says which. It fades in and out
## ([method reveal]), keeps its room while hidden, so the name never shifts, and takes the
## pointer only once it shows. A passenger who won't be kicked has it shake and go
## ([method refuse]).

## Seconds it takes to fade in, or out. A fade is no motion, so Reduce motion keeps it.
const FADE_SECONDS := 0.18
## A refused kick: it shakes its head [constant REFUSE_SHAKES] times, up to
## [constant REFUSE_ANGLE] radians each way and less each time, over
## [constant REFUSE_SHAKE_SECONDS], then shrinks to [constant REFUSE_SCALE] while it fades
## out over [constant REFUSE_LEAVE_SECONDS]. Under Reduce motion it only fades.
const REFUSE_SHAKES := 3
const REFUSE_ANGLE := 0.3
const REFUSE_SHAKE_SECONDS := 0.3
const REFUSE_SCALE := 0.8
const REFUSE_LEAVE_SECONDS := 0.2
const TOOLTIP := preload("res://ui/tooltip/tooltip.tscn")
const KICK_TITLE := "Kick off the bus"
const KICK_TEXT := "They pay nothing and rate nothing."
## The drop-off's title, with [code]%s[/code] for the planet, and what it does.
const DROP_TITLE := "Drop off at %s"
const DROP_TEXT := "They get off here and pay as at their stop, without the bus docking."

# How far it has faded in: 0 gone, 1 shown.
var _reveal := 0.0
# Whether it is out, or on its way out.
var _open := false
var _fade: Tween
# Whether a refused kick plays, which nothing else fades meanwhile.
var _refusing := false
var _tooltip: Tooltip
# The planet a press drops the passenger off at, or "" for a kick.
var _drop_at := ""


func _ready() -> void:
	_tooltip = TOOLTIP.instantiate() as Tooltip
	_tooltip.target = self
	_tooltip.title = KICK_TITLE
	_tooltip.sentence = KICK_TEXT
	_tooltip.side = Tooltip.Side.RIGHT
	add_child(_tooltip)
	_place()


func _process(_delta: float) -> void:
	_place()


## Fades it in, or out, when [param open] changes.
func reveal(open: bool) -> void:
	if open == _open or _refusing:
		return
	_open = open
	if _fade:
		_fade.kill()
	var target := 1.0 if open else 0.0
	_fade = create_tween()
	(
		_fade
		. tween_property(self, ^"_reveal", target, FADE_SECONDS * absf(target - _reveal))
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)


## The passenger won't be kicked: it shakes and goes, whatever [method reveal] asks
## meanwhile, and takes no press while it does.
func refuse() -> void:
	_refusing = true
	_open = false
	disabled = true
	if _fade:
		_fade.kill()
	pivot_offset = size / 2.0
	_fade = create_tween()
	if not Settings.reduce_motion:
		var swing := REFUSE_SHAKE_SECONDS / (REFUSE_SHAKES * 2.0)
		for i: int in REFUSE_SHAKES:
			var angle := REFUSE_ANGLE * (1.0 - float(i) / REFUSE_SHAKES)
			_fade.tween_property(self, ^"rotation", angle, swing).set_trans(Tween.TRANS_SINE)
			_fade.tween_property(self, ^"rotation", -angle, swing).set_trans(Tween.TRANS_SINE)
		_fade.tween_property(self, ^"rotation", 0.0, swing / 2.0)
		(
			_fade
			. parallel()
			. tween_property(self, ^"scale", Vector2.ONE * REFUSE_SCALE, REFUSE_LEAVE_SECONDS)
			. set_trans(Tween.TRANS_CUBIC)
			. set_ease(Tween.EASE_OUT)
		)
		_fade.parallel()
	(
		_fade
		. tween_property(self, ^"_reveal", 0.0, REFUSE_LEAVE_SECONDS)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)
	_fade.tween_callback(_end_refusal)


func _end_refusal() -> void:
	_refusing = false
	rotation = 0.0
	scale = Vector2.ONE


## Says a press drops the passenger off at [param planet_name], or with "" kicks them off.
func show_drop_off(planet_name: String) -> void:
	if planet_name == _drop_at:
		return
	_drop_at = planet_name
	_tooltip.title = DROP_TITLE % planet_name if planet_name else KICK_TITLE
	_tooltip.sentence = DROP_TEXT if planet_name else KICK_TEXT


# Faded by _reveal, taking the pointer only once it mostly shows.
func _place() -> void:
	modulate.a = _reveal
	mouse_filter = Control.MOUSE_FILTER_STOP if _reveal > 0.5 else Control.MOUSE_FILTER_IGNORE
