class_name TemperatureReadout
extends MarginContainer
## The bus bar's temperature gauge: a thermometer, "Temperature" ("Temp" when the bus
## status shortens it) and the degrees over the [TemperatureGauge] bar. From
## [constant BusStatusPanel.TEMPERATURE_HIGH] the thermometer gives way to a warning
## triangle, the triangle and the degrees turn amber and an amber [GaugeAlarm] shows round
## the gauge. While the bus cools down after overheating, all of it is red.

const THERMOMETER_ICON := preload("res://game/bus/icons/thermometer.svg")
const WARNING_ICON := preload("res://shared/icons/triangle_alert.svg")
# The gauge's own bottom margin already leaves room under the bar, so the frame's bottom
# tucks in by a pixel.
const FRAME_BOTTOM := -1.0

## The temperature now, in degrees.
var degrees := 21.0:
	set(value):
		degrees = value
		_show()
## The top of the comfortable band, in degrees.
var comfortable := 32.0:
	set(value):
		comfortable = value
		_show()
## Whether the bus cools down after overheating.
var cooling := false:
	set(value):
		cooling = value
		_show()
## Nonsense to show in place of the degrees, as near a black hole
## ([member BusTemperature.interference]), or empty for the degrees.
var noise := "":
	set(value):
		noise = value
		_show()

var _alarm := GaugeAlarm.new(FRAME_BOTTOM)
var _color := BusStatusPanel.TEMPERATURE_COLOR


func _ready() -> void:
	_show()


# Warning, the frame flashes and rings spread, so they change every frame.
func _process(delta: float) -> void:
	if not _is_warning():
		return
	_alarm.advance(delta)
	queue_redraw()


func _draw() -> void:
	if _is_warning():
		_alarm.draw(self, size)


func _show() -> void:
	if not is_node_ready():
		return
	var gauge := %TemperatureBar as TemperatureGauge
	gauge.band_high = comfortable
	gauge.degrees = degrees
	var amount := %TemperatureAmount as Label
	var text := noise if noise else "%d°" % roundi(degrees)
	if amount.text != text:
		amount.text = text
	var color := BusStatusPanel.TEMPERATURE_COLOR
	if cooling:
		color = BusStatusPanel.ERROR_COLOR
	elif degrees >= BusStatusPanel.TEMPERATURE_HIGH:
		color = BusStatusPanel.WARNING_COLOR
	if color == _color:
		return
	var was_warning := _is_warning()
	_color = color
	_alarm.color = color
	if not was_warning:
		_alarm.restart()
	var warning := _is_warning()
	var icon := %TemperatureIcon as TextureRect
	icon.texture = WARNING_ICON if warning else THERMOMETER_ICON
	icon.self_modulate = color
	if warning:
		amount.add_theme_color_override(&"font_color", color)
	else:
		amount.remove_theme_color_override(&"font_color")
	queue_redraw()


func _is_warning() -> bool:
	return _color != BusStatusPanel.TEMPERATURE_COLOR
