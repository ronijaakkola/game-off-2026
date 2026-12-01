class_name HotkeyTag
extends Control
## The name of the keyboard key that works a button ("Space", "F"), on a small flat tag in
## a tooltip card's dark with a light border. It reads the key from [member action], so it
## names the key that is bound, and hides with no action. Its owner places it, or with a
## [member target] it keeps its middle on that control's top right corner, and its owner
## calls [method flash] when the key is pressed. It draws itself and takes no clicks.

const HEIGHT := 14.0
const PAD := 4.0
const RADIUS := 4
const COLOR := Color(0.0431, 0.0353, 0.1255)
const BORDER_COLOR := Color(1.0, 1.0, 1.0, 0.25)
const TEXT_COLOR := Color(0.957, 0.945, 1.0)
const FONT: FontFile = preload("res://ui/fonts/baloo_2.ttf")
const FONT_SIZE := 9
const FONT_WEIGHT := 800
# A press lights the tag at once, this far toward white and with its border this strong,
# and it fades back over FLASH_SECONDS.
const FLASH_LIGHTEN := 0.08
const FLASH_BORDER := 0.4
const FLASH_SECONDS := 0.3

## The input action whose first keyboard key the tag names.
@export var action: StringName:
	set(value):
		action = value
		_read_key()

## The control whose top right corner the tag keeps its middle on, showing while it shows:
## for a tag that can't be that control's child, as past a panel that clips. Unset, the
## tag stays where its owner puts it.
@export var target: Control
## How far the tag's middle sits from the target's corner, in pixels.
@export var target_offset := Vector2.ZERO

# The border is a filled box in the border's colour with the fill drawn a pixel inside it,
# as a bus key's lit edge is: a StyleBox's own 1 px border breaks up into uneven pixels
# when the tag lands between pixels or the window scales it.
var _box := StyleBoxFlat.new()
var _fill := StyleBoxFlat.new()
var _font := FontVariation.new()
var _text := ""
# How lit the tag is by a press, from 1 as it lands down to 0.
var _lit := 0.0:
	set(value):
		_lit = value
		queue_redraw()
var _flash: Tween


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_box.set_corner_radius_all(RADIUS)
	_fill.set_corner_radius_all(RADIUS - 1)
	_font.base_font = FONT
	_font.variation_opentype = {
		TextServerManager.get_primary_interface().name_to_tag("wght"): FONT_WEIGHT
	}
	# With no action yet, it is hidden.
	_read_key()


func _ready() -> void:
	set_process(target != null)


# On the target's corner wherever it has moved to, as its panel slides.
func _process(_delta: float) -> void:
	visible = _text != "" and target.is_visible_in_tree()
	var corner := target.get_global_transform() * Vector2(target.size.x, 0.0)
	global_position = (corner + target_offset - size * 0.5).round()


## Lights the tag faintly and lets it fade, as its key is pressed. A new press starts over.
func flash() -> void:
	if _flash:
		_flash.kill()
	_flash = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_flash.tween_property(self, "_lit", 0.0, FLASH_SECONDS).from(1.0)


func _draw() -> void:
	_fill.bg_color = COLOR.lerp(Color.WHITE, FLASH_LIGHTEN * _lit)
	_box.bg_color = COLOR.lerp(Color.WHITE, lerpf(BORDER_COLOR.a, FLASH_BORDER, _lit))
	_box.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
	_fill.draw(get_canvas_item(), Rect2(Vector2.ONE, size - Vector2.ONE * 2.0))
	var middle := (_font.get_ascent(FONT_SIZE) - _font.get_descent(FONT_SIZE)) * 0.5
	var at := Vector2(PAD, size.y * 0.5 + middle)
	draw_string(_font, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, TEXT_COLOR)


# Names the action's first keyboard key, "Space" or "E", and takes the size that fits it.
func _read_key() -> void:
	_text = ""
	if action:
		for event: InputEvent in InputMap.action_get_events(action):
			var key := event as InputEventKey
			if key:
				_text = OS.get_keycode_string(key.keycode)
				break
	visible = _text != ""
	var width := _font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	size = Vector2(ceilf(width) + PAD * 2.0, HEIGHT)
	queue_redraw()
