class_name BusKey
extends Button
## A physical key in the bus bar: a cap that sits proud in a dark well and sinks while it is
## pressed. Disabled, the cap is dim. It draws itself; the button's own text and styles stay
## empty. A small key shows its [member symbol] on the cap; [FrameshiftKey] adds a label and
## an outline. A key worked from the keyboard ([member action]) names that key on a
## [HotkeyTag] over its top right corner, which stays put as the cap sinks. Its owner passes
## the key's presses on ([method press_hotkey], [method release_hotkey]): the cap sinks
## while the key is held, as under the pointer, and the tag flashes faintly.

# The well around the cap, and how far the cap sits above its sunk place.
const WELL_PAD := 3.0
const RAISE := 3.0
const CAP_HEIGHT := 35.0
const CAP_RADIUS := 8
const WELL_COLOR := Color(0.043, 0.035, 0.125)
const SIDE_COLOR := Color(0.133, 0.118, 0.239)
const FACE_COLOR := Color(0.227, 0.208, 0.361)
const FACE_RAISED_COLOR := Color(0.271, 0.247, 0.431)
const EDGE_COLOR := Color(1.0, 1.0, 1.0, 0.3)
const SYMBOL_SIZE := 16.0
const SYMBOL_COLOR := Color(0.957, 0.945, 1.0)
# How far the hotkey tag reaches past the key's top right corner.
const TAG_OVERHANG := Vector2(3.0, 5.0)

## The icon in the middle of the cap, which sinks with it, or none for a blank cap.
@export var symbol: Texture2D
## The input action that works the key, whose keyboard key the tag names, or none for a
## key with no tag. The key's owner acts on the action.
@export var action: StringName

var _face := StyleBoxFlat.new()
# The cap's lit top edge: the face drawn a pixel higher in a lighter colour, under it.
var _edge := StyleBoxFlat.new()
var _side := StyleBoxFlat.new()
var _well := StyleBoxFlat.new()
# Made in _ready(), so a key that never enters the tree leaves no node behind.
var _tag: HotkeyTag
# Whether the key's hotkey is held, which keeps the cap down.
var _hotkey_held := false


func _ready() -> void:
	# Never takes keyboard focus, so a click doesn't leave Space or Enter pressing it.
	focus_mode = FOCUS_NONE
	# The cap sinks, so the button itself doesn't dip.
	add_to_group(ButtonFeel.OWN_PRESS)
	_well.bg_color = WELL_COLOR
	_well.set_corner_radius_all(12)
	_side.set_corner_radius_all(CAP_RADIUS)
	_face.set_corner_radius_all(CAP_RADIUS)
	_edge.set_corner_radius_all(CAP_RADIUS)
	_tag = HotkeyTag.new()
	_tag.action = action
	add_child(_tag)
	_place_tag()
	resized.connect(_place_tag)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


## The key's hotkey went down: the cap sinks and the key acts, as under the pointer, and
## the tag flashes.
func press_hotkey() -> void:
	_hotkey_held = true
	# The signal clicks too: every button's button_down does ([ButtonSounds]).
	button_down.emit()
	_tag.flash()


## The key's hotkey was let go: the cap comes back up.
func release_hotkey() -> void:
	_hotkey_held = false
	button_up.emit()


func _draw() -> void:
	var face := _draw_cap()
	if symbol:
		var at := face.position + ((face.size - Vector2.ONE * SYMBOL_SIZE) / 2.0).floor()
		draw_texture_rect(symbol, Rect2(at, Vector2.ONE * SYMBOL_SIZE), false, SYMBOL_COLOR)


# Draws the well and the cap, and returns the cap's face.
func _draw_cap() -> Rect2:
	var down := _is_down()
	var width := size.x - WELL_PAD * 2.0
	_well.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
	_side.bg_color = _side_color()
	_side.draw(get_canvas_item(), Rect2(WELL_PAD, WELL_PAD + RAISE, width, CAP_HEIGHT))
	var face := Rect2(WELL_PAD, WELL_PAD + (RAISE if down else 0.0), width, CAP_HEIGHT)
	_face.bg_color = _face_color(down)
	_edge.bg_color = _face.bg_color.blend(EDGE_COLOR)
	_edge.draw(get_canvas_item(), face)
	_face.draw(
		get_canvas_item(), Rect2(face.position + Vector2(0.0, 1.0), face.size - Vector2(0.0, 1.0))
	)
	return face


# The hotkey tag over the key's top right corner, on the well, so it never moves with the
# cap.
func _place_tag() -> void:
	_tag.position = Vector2(size.x + TAG_OVERHANG.x - _tag.size.x, -TAG_OVERHANG.y)


func _is_down() -> bool:
	return is_pressed() or _hotkey_held


func _side_color() -> Color:
	return SIDE_COLOR


func _face_color(down: bool) -> Color:
	return FACE_COLOR if disabled or down else FACE_RAISED_COLOR
