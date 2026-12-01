class_name BusPanel
extends SidePanel
## The open bus's panel down the right side of the screen: a row for each of the bus's
## stats, with its value and, once upgrades change it, how much they add in all ("+20%"),
## kept up to date as they change. Under them, the traits the bus has, by name, or "None
## yet.", which come and go as upgrades unlock them. It slides in when it opens and back out
## when it closes
## ([SidePanel]). Its close button only asks; the parent closes it.

## The close button was pressed.
signal close_pressed

## What upgrades add, in the green of the credits' gain.
const BONUS_COLOR := Color(0.55, 0.85, 0.4, 1)
## What modifiers take away, in the red of low fuel.
const PENALTY_COLOR := Color(0.95, 0.3, 0.4, 1)
## Each stat's name in its row, by [enum BusStats.Type]. A stat missing here shows its
## type's name.
const STAT_NAMES := {
	BusStats.Type.MAX_SPEED: "Top speed",
	BusStats.Type.FUEL_CAPACITY: "Fuel tank",
	BusStats.Type.SEATS: "Seats",
	BusStats.Type.PORTION_SIZE: "Portion size",
	BusStats.Type.PUMP_SPEED: "Pump speed",
	BusStats.Type.SERVING_SPEED: "Serving speed",
	BusStats.Type.CHARGE_TIME: "Charge time",
	BusStats.Type.HEATING: "Heating",
	BusStats.Type.FUEL_BURN: "Fuel burn",
}
## How each stat's value shows, by type. A stat missing here shows two decimals.
const VALUE_FORMATS := {
	BusStats.Type.FUEL_CAPACITY: "%.0f",
	BusStats.Type.PORTION_SIZE: "%.1fx",
	BusStats.Type.PUMP_SPEED: "%.1fx",
	BusStats.Type.SERVING_SPEED: "%.1fx",
	BusStats.Type.CHARGE_TIME: "%.1f s",
	BusStats.Type.HEATING: "%.1fx",
	BusStats.Type.FUEL_BURN: "%.1fx",
}
## The stats a modifier improves by taking away, whose drops show in the bonus colour.
const LOWER_IS_BETTER: Array[BusStats.Type] = [
	BusStats.Type.CHARGE_TIME, BusStats.Type.HEATING, BusStats.Type.FUEL_BURN
]
## Each trait's name in its row, by [enum BusTraits.Type]. A trait missing here shows its
## type's name.
const TRAIT_NAMES := {
	BusTraits.Type.FUEL_FORECAST: "Fuel forecast",
	BusTraits.Type.WAITING_MARKERS: "Waiting markers",
	BusTraits.Type.PILLOWS: "Pillows",
	BusTraits.Type.SLEEPING_PODS: "Sleeping pods",
	BusTraits.Type.GAMING_SYSTEM: "Arcade cabinet",
	BusTraits.Type.ENTERTAINMENT_SYSTEM: "In-flight movies",
	BusTraits.Type.FOOD_DISPENSER: "Food dispenser",
	BusTraits.Type.SERVING_ROBOTS: "Waiter droids",
	BusTraits.Type.STATION_CAMERAS: "Station cameras",
	BusTraits.Type.WAITING_LOUNGE: "Station waiting lounge",
	BusTraits.Type.TIP_JAR: "Tip jar",
	BusTraits.Type.FREE_COFFEE: "Free station coffee",
	BusTraits.Type.TIMETABLES: "Timetables",
	BusTraits.Type.WARM_DRIVE: "Warm drive",
	BusTraits.Type.PIT_CREW: "Pit crew",
	BusTraits.Type.RESERVE_TANK: "Reserve tank",
	BusTraits.Type.SOLAR_FUEL: "Solar fuel",
	BusTraits.Type.GATE_TUNING: "Gate tuning",
	BusTraits.Type.DESTINATION_SIGN: "Destination sign",
	BusTraits.Type.HAPPINESS_SURVEY: "Passenger happiness survey",
	BusTraits.Type.BUSINESS_CLASS: "Business class",
	BusTraits.Type.REMOTE_TERMINAL: "Remote terminal",
	BusTraits.Type.RESEARCH_GRANT: "Research grant",
	BusTraits.Type.HONK: "Honk",
	BusTraits.Type.BUSINESS_HORN: "Golden horn",
	BusTraits.Type.LOYALTY_PROGRAM: "Loyalty program",
	BusTraits.Type.EXPRESS_SERVICE: "Express service",
	BusTraits.Type.TIME_DILATION: "Time dilation cabin",
	BusTraits.Type.HEAT_SHIELD: "Heat shielding",
	BusTraits.Type.ASTEROID_SURFING: "Asteroid surfing",
	BusTraits.Type.AIRLOCK: "Airlock",
	BusTraits.Type.GATE_MOVER: "Relocation permit",
}

## The width of each row's delta slot, wide enough for "+100%".
const BONUS_WIDTH := 44.0

var _bus: FrameshiftBus
var _open := false
# Each stat's value and bonus labels, by type.
var _value_labels: Dictionary[BusStats.Type, Label] = {}
var _bonus_labels: Dictionary[BusStats.Type, Label] = {}
# Each trait's row, shown while the bus has it, by type.
var _trait_labels: Dictionary[BusTraits.Type, Label] = {}


## Shows [param bus]'s stats and slides in, unless already open.
func open(bus: FrameshiftBus) -> void:
	if bus != _bus:
		_watch(bus)
	_open = true
	_show_stats()
	_show_traits()
	slide_in()


## Slides out past the right edge, then hides: fast with [param swapped], when another
## panel takes its place.
func close(swapped := false) -> void:
	_open = false
	slide_out(swapped)


## Whether it is open: from [method open] until [method close], while it slides out too.
func is_open() -> bool:
	return _open


# Makes a row for each of the bus's stats and traits, and follows their changes.
func _watch(bus: FrameshiftBus) -> void:
	if _bus:
		for type: BusStats.Type in _value_labels:
			_bus.get_stats().get_stat(type).changed.disconnect(_show_stats)
		_bus.get_stats().get_traits().changed.disconnect(_on_trait_changed)
	_bus = bus
	_make_trait_rows()
	bus.get_stats().get_traits().changed.connect(_on_trait_changed)
	var rows := %StatRows as Control
	for row: Node in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
	_value_labels.clear()
	_bonus_labels.clear()
	for value: int in BusStats.Type.values():
		var type := value as BusStats.Type
		rows.add_child(_make_row(type))
		bus.get_stats().get_stat(type).changed.connect(_show_stats)


func _make_row(type: BusStats.Type) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 12)
	var name_label := _make_label("NameLabel")
	name_label.text = STAT_NAMES.get(type, String(BusStats.Type.find_key(type)).capitalize())
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var value_label := _make_label("ValueLabel")
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	var bonus_label := _make_label("BonusLabel")
	bonus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bonus_label.custom_minimum_size.x = BONUS_WIDTH
	row.add_child(bonus_label)
	_value_labels[type] = value_label
	_bonus_labels[type] = bonus_label
	return row


# A row for each trait, in the order of [enum BusTraits.Type], after "None yet.".
func _make_trait_rows() -> void:
	var rows := %TraitRows as Control
	for label: Label in _trait_labels.values():
		rows.remove_child(label)
		label.queue_free()
	_trait_labels.clear()
	# By name, since a trait taken out leaves its number unused.
	for key: String in BusTraits.Type.keys():
		var type := BusTraits.Type[key] as BusTraits.Type
		var label := _make_label("TraitLabel")
		label.text = TRAIT_NAMES.get(type, key.capitalize())
		rows.add_child(label)
		_trait_labels[type] = label


func _make_label(label_name: String) -> Label:
	var label := Label.new()
	label.name = label_name
	label.theme_type_variation = &"SmallLabel"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _show_stats() -> void:
	for type: BusStats.Type in _value_labels:
		var stat := _bus.get_stats().get_stat(type)
		_value_labels[type].text = _value_text(type, stat)
		var bonus := _bonus_labels[type]
		bonus.text = _bonus_text(type, stat)
		var worse := bonus.text.begins_with("-") != (type in LOWER_IS_BETTER)
		var color := PENALTY_COLOR if worse else BONUS_COLOR
		bonus.add_theme_color_override(&"font_color", color)


func _show_traits() -> void:
	var traits := _bus.get_stats().get_traits()
	var any := false
	for type: BusTraits.Type in _trait_labels:
		_trait_labels[type].visible = traits.has(type)
		any = any or traits.has(type)
	(%NoTraitsLabel as Control).visible = not any


func _value_text(type: BusStats.Type, stat: Stat) -> String:
	if type == BusStats.Type.SEATS:
		return str(_bus.get_stats().get_seats())
	return (VALUE_FORMATS.get(type, "%.2f") as String) % stat.get_value()


# How much the modifiers add to the base in all: whole seats for the seats ("+1"), a whole
# percent for the rest. Nothing when they add up to none either way.
func _bonus_text(type: BusStats.Type, stat: Stat) -> String:
	if type == BusStats.Type.SEATS:
		var seats := _bus.get_stats().get_seats() - roundi(stat.base)
		return "%+d" % seats if seats != 0 else ""
	if stat.base == 0.0:
		return ""
	var percent := roundi((stat.get_value() / stat.base - 1.0) * 100.0)
	return "%+d%%" % percent if percent != 0 else ""


func _on_trait_changed(_type: BusTraits.Type) -> void:
	_show_traits()


func _on_close_button_pressed() -> void:
	close_pressed.emit()
