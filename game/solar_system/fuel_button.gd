class_name FuelButton
extends Button
## A button to hold down to refuel that is also the tank's gauge: a faint fill behind the
## label, as wide as the share of a full tank the bus holds, which grows as fuel flows in.
## It reads "Hold to fuel", with what filling the tank costs at its right by a gold dollar sign,
## or "Hold to fuel (Boss pays)" without a price while someone else pays;
## held, the label morphs into the fuel's percentage, which counts up as the tank fills,
## and back when let go, the cost fading out and in as it does. Off, it reads why instead.
## Low fuel fills in the bus status's low colour, at the same share of a tank. The parent
## pumps while [method is_held] and sets what shows with [method show_fuel].
## The button's own text stays empty: a child label draws it, over the fill. The fill has
## the button's shape, so a full tank fills it exactly. The refuel action's key (F) holds it
## as the pointer does while it shows, and [member hotkey_tag] names the key.

const IDLE_TEXT := "Hold to fuel"
## What it reads while someone else pays, with who: "Hold to fuel (Boss pays)".
const PAID_TEXT := "Hold to fuel (%s)"
## The cost while the fill comes to under a credit: the bill pays whole credits and carries
## the rest over, so it takes off 0, but "$ 0" reads as free.
const UNDER_ONE_TEXT := "<1"
## How opaque the fill is, so the label stays readable over a full tank. Off, it is about a
## third of that, so a button that can't be pressed is quieter than one that can.
const FILL_ALPHA := 0.35
const FILL_ALPHA_OFF := 0.12
## The label's opacity while off: dim, but still over 4.5:1 against the faint fill.
const LABEL_ALPHA_OFF := 0.65
## The dollar sign's size before the cost, in pixels.
const COST_ICON_SIZE := 12.0
## Pixels between the dollar sign and the number, as in a quest's reward.
const COST_GAP := 3.0
## Seconds the cost takes to fade out as the label morphs away, and to fade back in, as long
## as the label's letters take to leave and to arrive.
const COST_OUT_SECONDS := 0.12
const COST_IN_SECONDS := 0.24

## The tag that names the refuel key, which the button dims while off and flashes on a
## press, or none. It stands outside the button, past what clips the button's panel.
@export var hotkey_tag: HotkeyTag

var _held := false:
	set(value):
		_held = value
		if not _held:
			_show_pressed(false)
var _fraction := 1.0
var _cost := 0
# The fill's colour, and the button's corners, which it follows.
var _fill_color := Color.TRANSPARENT
var _corner_radius := 0.0
# How much the cost shows, from 0 to 1.
var _cost_shown := 1.0
var _cost_target := 1.0
var _cost_fade: Tween


func _ready() -> void:
	add_to_group(ButtonFeel.OWN_PRESS)
	# As tall as the button would be with its text, which the label inside doesn't give it.
	var line := get_theme_font(&"font").get_height(get_theme_font_size(&"font_size"))
	var tall := get_theme_stylebox(&"normal").get_minimum_size().y + line
	custom_minimum_size.y = maxf(custom_minimum_size.y, tall)
	var button_style := get_theme_stylebox(&"normal") as StyleBoxFlat
	if button_style:
		_corner_radius = button_style.get_corner_radius(CORNER_TOP_LEFT)
	(%Label as Label).text = IDLE_TEXT
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	resized.connect(_place_cost)
	show_fuel(_fraction, _cost, true, "")


func _notification(what: int) -> void:
	# Hidden while held, as when the dock panel goes, it may never see the release.
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_held = false


## The share of the button's width the fill covers, from 0 to 1.
func get_fill() -> float:
	return _fraction


## Whether the button is held down.
func is_held() -> bool:
	return _held


## Shows [param fraction] of a full tank in the fill and, while held, as the label, and
## [param cost], the credits to fill the tank, while not, or [param payer] in its place, as
## "Boss pays", while someone else pays. With [param can_fuel] false the button is off,
## lets go and reads [param reason], or what it reads idle, dim, when the reason is empty.
func show_fuel(fraction: float, cost: int, can_fuel: bool, reason: String, payer := "") -> void:
	_fraction = clampf(fraction, 0.0, 1.0)
	_cost = cost
	disabled = not can_fuel
	if not can_fuel:
		_held = false
	var color := BusStatusPanel.fuel_color(_fraction)
	_fill_color = Color(color, FILL_ALPHA_OFF if disabled else FILL_ALPHA)
	queue_redraw()
	var label := %Label as MorphLabel
	label.modulate.a = LABEL_ALPHA_OFF if disabled else 1.0
	if hotkey_tag:
		hotkey_tag.modulate.a = label.modulate.a
	var idle := PAID_TEXT % payer if payer else IDLE_TEXT
	var wanted := reason if reason else idle
	if can_fuel:
		wanted = "%d%%" % ceili(_fraction * 100.0) if _held else idle
	var cost_text := CreditsCounter.group_digits(_cost) if _cost > 0 else UNDER_ONE_TEXT
	(%CostLabel as Label).text = cost_text
	_fade_cost(wanted == IDLE_TEXT)
	_place_cost()
	if label.is_morphing() or wanted == label.text:
		return
	# Into or out of the percentage, or to a reason, it morphs; the count itself just ticks.
	if label.text.ends_with("%") and wanted.ends_with("%"):
		label.text = wanted
	else:
		label.morph_to(wanted)


# The refuel action (F) holds the button as the pointer does, whatever has focus, while it
# shows and is on. Not while text is typed, as in the dev console.
func _input(event: InputEvent) -> void:
	if not event.is_action(&"refuel") or event.is_echo():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	if event.is_pressed():
		if disabled or not is_visible_in_tree():
			return
		button_down.emit()
		_show_pressed(true)
		if hotkey_tag:
			hotkey_tag.flash()
	elif _held:
		button_up.emit()
	else:
		return
	get_viewport().set_input_as_handled()


# The arrow keys pan the camera, and would move the focus on too, which lets go of the
# button: held, it keeps the focus, so fuel flows while they pan.
func _gui_input(event: InputEvent) -> void:
	if not _held:
		return
	for action: StringName in [&"ui_left", &"ui_right", &"ui_up", &"ui_down"]:
		if event.is_action(action):
			accept_event()
			return


# Over the button's own drawing and under the label, which is a child.
func _draw() -> void:
	RoundedFill.draw(self, Rect2(Vector2.ZERO, size), _corner_radius, _fraction, _fill_color)


# Fades the cost in with [param shown], or out, unless it is already heading there.
func _fade_cost(shown: bool) -> void:
	var target := 1.0 if shown else 0.0
	if target == _cost_target:
		return
	_cost_target = target
	if _cost_fade:
		_cost_fade.kill()
	if not is_visible_in_tree():
		_set_cost_shown(target)
		return
	_cost_fade = create_tween()
	var seconds := COST_IN_SECONDS if shown else COST_OUT_SECONDS
	_cost_fade.tween_method(_set_cost_shown, _cost_shown, target, seconds)


func _set_cost_shown(value: float) -> void:
	_cost_shown = value
	_place_cost()


# The cost at the right, inside the button's padding, while the label stays centred: the
# number as tall as the button, as the label is, so it sits on the same line, and the
# dollar sign just before it, centred on its digits rather than on the line.
func _place_cost() -> void:
	var number := %CostLabel as Label
	var icon := %DollarIcon as Control
	number.size = Vector2(number.get_combined_minimum_size().x, size.y)
	icon.size = Vector2.ONE * COST_ICON_SIZE
	var right := size.x - get_theme_stylebox(&"normal").get_margin(SIDE_RIGHT)
	number.position = Vector2(roundf(right - number.size.x), 0.0)
	var font := number.get_theme_font(&"font")
	var font_size := number.get_theme_font_size(&"font_size")
	var middle := InlineIconButton.get_digits_middle(font, font_size, size.y)
	var icon_x := number.position.x - COST_GAP - icon.size.x
	icon.position = Vector2(icon_x, middle - icon.size.y * 0.5)
	var cost := %Cost as Control
	cost.size = size
	cost.modulate.a = _cost_shown * (LABEL_ALPHA_OFF if disabled else 1.0)


# Held by its key the button isn't pressed, so it wears its pressed look by hand.
func _show_pressed(pressed_look: bool) -> void:
	for style: StringName in [&"normal", &"hover"]:
		if pressed_look:
			add_theme_stylebox_override(style, get_theme_stylebox(&"pressed"))
		else:
			remove_theme_stylebox_override(style)


func _on_button_down() -> void:
	_held = true


func _on_button_up() -> void:
	_held = false
