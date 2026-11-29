class_name InlineIconButton
extends Button
## A button whose label mixes words with icons, as "Tow $100" with a gold dollar sign for
## the credits. Build the line with [method clear_line], [method add_text] and
## [method add_icon]; the button draws it centred in its font, each icon centred on the
## digits rather than on the line ([method get_digits_middle]), and grows to fit it. Off,
## the whole line dims as the button's own text would, each icon keeping its tint. Leave
## [member Button.text] and [member Button.icon] empty.

## How tall the digits of the UI's font (Baloo 2) are, as a share of its size. Their
## middle sits under the middle of the line, so an icon centred on the line looks high.
const DIGIT_HEIGHT := 0.7

## An icon's size in the line, in pixels.
@export var icon_size := 12.0
## Pixels after an icon, before the words that follow it.
@export var icon_gap := 3.0

# Each part of the line in order: a String, or an [icon, tint, alt text] Array.
var _parts: Array = []
# The minimum size the scene gave the button, which fitting the line never goes under.
var _floor := Vector2.ZERO


## The height in a box [param height] tall at which the middle of [param font]'s digits
## sit, at [param font_size], with the line centred in the box as a Label centres it.
static func get_digits_middle(font: Font, font_size: int, height: float) -> float:
	var baseline := (height - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
	return baseline - DIGIT_HEIGHT * font_size * 0.5


func _ready() -> void:
	_floor = custom_minimum_size
	_fit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_fit()


## Empties the line.
func clear_line() -> void:
	_parts.clear()
	_changed()


## Adds [param words] to the end of the line.
func add_text(words: String) -> void:
	_parts.append(words)
	_changed()


## Adds [param texture] to the end of the line, tinted [param tint]. [param alt] is what it
## stands for in [method get_line_text], such as "$" for the dollar sign.
func add_icon(texture: Texture2D, tint: Color, alt := "") -> void:
	_parts.append([texture, tint, alt])
	_changed()


## The line as text, each icon as its alt text: "Tow $100".
func get_line_text() -> String:
	var line := ""
	for part: Variant in _parts:
		line += part if part is String else String((part as Array)[2])
	return line


func _changed() -> void:
	accessibility_name = get_line_text()
	if is_node_ready():
		_fit()
	queue_redraw()


# Over the button's own drawing: the words on one baseline, the icons on the digits.
func _draw() -> void:
	var font := get_theme_font(&"font")
	var font_size := get_theme_font_size(&"font_size")
	var color := get_theme_color(&"font_disabled_color" if disabled else &"font_color")
	var x := roundf((size.x - _line_width(font, font_size)) * 0.5)
	var baseline := (size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
	var icon_top := get_digits_middle(font, font_size, size.y) - icon_size * 0.5
	for part: Variant in _parts:
		if part is String:
			var words: String = part
			draw_string(font, Vector2(x, baseline), words, 0, -1, font_size, color)
			x += font.get_string_size(words, 0, -1, font_size).x
			continue
		var icon := part as Array
		var tint := icon[1] as Color
		var rect := Rect2(x, icon_top, icon_size, icon_size)
		draw_texture_rect(icon[0] as Texture2D, rect, false, Color(tint, tint.a * color.a))
		x += icon_size + icon_gap


func _line_width(font: Font, font_size: int) -> float:
	var width := 0.0
	for part: Variant in _parts:
		if part is String:
			width += font.get_string_size(part, 0, -1, font_size).x
		else:
			width += icon_size + icon_gap
	return width


# As big as the line with the button's padding, and never smaller than the scene made it.
func _fit() -> void:
	var font := get_theme_font(&"font")
	var font_size := get_theme_font_size(&"font_size")
	var line := Vector2(_line_width(font, font_size), font.get_height(font_size))
	var padding := get_theme_stylebox(&"normal").get_minimum_size()
	custom_minimum_size = _floor.max(line + padding)
