class_name FuelGauge
extends MarginContainer
## The bus bar's fuel gauge: a pump, "Fuel" and the percentage over a pale cyan bar. At
## [constant BusStatusPanel.FUEL_LOW] of a full tank or less, the bar and the percentage
## turn amber, the pump gives way to an amber warning triangle and an amber [GaugeAlarm]
## shows round the gauge, the bar flashing with its frame. Empty, all of it is red
## ([method BusStatusPanel.fuel_color]).

const FUEL_ICON := preload("res://shared/icons/fuel.svg")
const WARNING_ICON := preload("res://shared/icons/triangle_alert.svg")
# The gauge's own bottom margin already leaves room under the bar, so the frame's bottom
# tucks in by a pixel.
const FRAME_BOTTOM := -1.0
# How much the bar lightens at the flash.
const BAR_LIGHTEN := 0.35

## The share of a full tank the bus holds, from 0 to 1.
var fraction := 1.0:
	set(value):
		fraction = value
		_show()

## Nonsense to show in place of the percentage, as near a black hole
## ([member BusTemperature.interference]), or empty for the percentage.
var noise := "":
	set(value):
		noise = value
		_show()

# The bar's fill, a copy of the scene's, so its colour can change.
var _fill: StyleBoxFlat
var _alarm := GaugeAlarm.new(FRAME_BOTTOM)
var _color := BusStatusPanel.FUEL_COLOR


func _ready() -> void:
	var bar := %FuelBar as ProgressBar
	_fill = (bar.get_theme_stylebox(&"fill") as StyleBoxFlat).duplicate() as StyleBoxFlat
	bar.add_theme_stylebox_override(&"fill", _fill)
	_show()


# Warning, the frame flashes and rings spread, so they change every frame.
func _process(delta: float) -> void:
	if not _is_warning():
		return
	_alarm.advance(delta)
	_fill.bg_color = _color.lightened(BAR_LIGHTEN * _alarm.get_flash())
	queue_redraw()


func _draw() -> void:
	if _is_warning():
		_alarm.draw(self, size)


func _show() -> void:
	if not is_node_ready():
		return
	(%FuelBar as ProgressBar).value = fraction
	var amount := %FuelAmount as Label
	var text := noise if noise else "%d%%" % ceili(fraction * 100.0)
	if amount.text != text:
		amount.text = text
	var color := BusStatusPanel.fuel_color(fraction)
	if color == _color:
		return
	var was_warning := _is_warning()
	_color = color
	_alarm.color = color
	if not was_warning:
		_alarm.restart()
	var warning := _is_warning()
	var icon := %FuelIcon as TextureRect
	icon.texture = WARNING_ICON if warning else FUEL_ICON
	icon.self_modulate = color
	_fill.bg_color = color
	if warning:
		amount.add_theme_color_override(&"font_color", color)
	else:
		amount.remove_theme_color_override(&"font_color")
	queue_redraw()


func _is_warning() -> bool:
	return _color != BusStatusPanel.FUEL_COLOR
