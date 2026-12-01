class_name BusStatusPanel
extends VBoxContainer
## The bus's status on the bottom edge of the screen, in two bars. The route bar on top
## ([RouteBar]) shows what the bus is doing and the route ahead. The bus bar under it shows
## its fuel, its temperature, the Shield key once the bus has a shield ([member shield]),
## the Honk key once it has a horn ([member horn]) and the Frameshift key ([FrameshiftKey]).
## E, R and Space work them too. With a course set and the bus waiting, holding the Frameshift key
## charges the drive and the key fills as it does; let go, the charge drains. Docked with
## the drive warm, the fill shows the warmth left, and holding fills it from there. The key
## pops up by itself as the bus leaves. While the bus flies under its own power the key is
## Stop, except while it brakes in to dock, and it is off otherwise. It reads [member bus]
## every frame. It stays anchored to the bottom edge as the route bar opens and closes.
## While the bus's route is locked ([member FrameshiftBus.route_locked]), it never stops the
## bus. Pressed while off for want of a route, it brings a hint to set one
## ([constant NO_ROUTE]). Near a black hole the fuel and temperature readouts scramble
## ([member BusTemperature.interference]).

## Heading for trouble, as a warning notice's amber: low fuel, a hot bus.
const WARNING_COLOR := Color(0.98, 0.8, 0.38, 1.0)
## Trouble come, as an error notice's red: out of fuel, overheated, a route the fuel won't
## reach the end of.
const ERROR_COLOR := Color(0.95, 0.3, 0.4, 1.0)
const FUEL_COLOR := Color(0.6, 0.95, 1.0, 1.0)
## At or under this share of a full tank, the fuel gauges warn ([method fuel_color]).
const FUEL_LOW := 0.25
const TEMPERATURE_COLOR := Color(0.549, 0.851, 0.4, 1.0)
## Degrees from which the temperature gauge ([TemperatureReadout]) warns in WARNING_COLOR
## and a warning shows. Overheated, it warns in ERROR_COLOR until it has cooled down.
const TEMPERATURE_HIGH := 45.0
## What a scrambled readout shows in place of its number, and seconds each one holds.
const FUEL_NOISE: Array[String] = ["ERR", "---", "NaN%", "999%", "-12%", "0%"]
const TEMPERATURE_NOISE: Array[String] = ["ERR", "---", "NaN°", "-273°", "9999°", "0°"]
const SCRAMBLE_STEP := 0.09
## The temperature gauge's label, and its short form beside both the Shield and Honk keys.
const TEMPERATURE := "Temperature"
const TEMPERATURE_SHORT := "Temp"
## What the Shield key's tooltip says, and says once the bus surfs the rocks too.
const SHIELD_TIP := "While up, less heat and no knocks from rocks. Flying burns more fuel."
const SHIELD_SURF_TIP := "While up, less heat and no rocks reach the bus. Flying burns more fuel."
## The hint a press on the Frameshift key brings while it waits for a route, and seconds it
## shows after the last press.
const NO_ROUTE := "Set a route first. Right click {mouse_right} a planet or a point in space."
const NO_ROUTE_SECONDS := 3.0

## The bus whose status it shows.
@export var bus: FrameshiftBus:
	set(value):
		bus = value
		if is_node_ready():
			(%RouteBar as RouteBar).bus = bus

## Where the hint to set a route shows. Without one, a press on the off key does nothing.
@export var notices: NoticeStack
## The bus's horn, which the Honk key sounds. Without one, the key never shows.
@export var horn: BusHorn
## The bus's shield, which the Shield key raises and lowers. Without one, the key never
## shows.
@export var shield: BusShield

# Whether the bus waited to leave last frame, to pop the key up the moment it does.
var _was_waiting := false
# Seconds until the scrambled readouts change, and what each shows now in place of its
# number, with where its bar stands from 0 to 1: empty while it reads true.
var _scramble_left := 0.0
var _fuel_noise := ""
var _fuel_noise_share := 0.0
var _temperature_noise := ""
var _temperature_noise_share := 0.0


## The colour a gauge of the tank shows at [param fraction] of a full tank: the fuel's own,
## WARNING_COLOR at [constant FUEL_LOW] or less and ERROR_COLOR once it is empty.
static func fuel_color(fraction: float) -> Color:
	if fraction <= 0.0:
		return ERROR_COLOR
	if fraction <= FUEL_LOW:
		return WARNING_COLOR
	return FUEL_COLOR


func _ready() -> void:
	(%RouteBar as RouteBar).bus = bus
	(%FrameshiftKey as FrameshiftKey).gui_input.connect(_on_frameshift_key_gui_input)
	_show()


func _process(delta: float) -> void:
	_scramble(delta)
	_show()
	# Anchored to the bottom, it grows up as the route bar opens, and shrinks back down.
	# Any room left over sits above the bars (alignment end), so the bus bar never lifts
	# off the bottom edge.
	offset_top = offset_bottom - get_combined_minimum_size().y


## The Frameshift key, for a guide card to point at.
func get_frameshift_key() -> Control:
	return %FrameshiftKey


## The route bar, for a guide card to point at.
func get_route_bar() -> Control:
	return %RouteBar


## The temperature gauge, its name and degrees with its bar, for a guide card to point at.
func get_temperature_gauge() -> Control:
	return %TemperatureColumn


func _show() -> void:
	if not bus:
		return
	var charging := bus.state == FrameshiftBus.State.CHARGING
	var key := %FrameshiftKey as FrameshiftKey
	var flying := bus.state == FrameshiftBus.State.FLYING
	# Not while braking in to dock, so a press meant to leave from there doesn't clear the
	# route.
	var can_stop := (
		flying
		and not bus.is_stopping()
		and not bus.is_towing()
		and not bus.is_docking()
		and not bus.route_locked
	)
	key.disabled = not (charging or can_stop or RouteBar.is_ready(bus))
	key.stop = can_stop
	if _was_waiting and flying:
		key.release()
	_was_waiting = charging or RouteBar.is_ready(bus)
	# A charge that hasn't moved yet still latches the key.
	key.charge = maxf(bus.get_charge_progress(), 0.02) if charging else 0.0
	key.warmth = bus.get_warmth()
	(%HonkKey as BusKey).visible = horn != null and horn.is_fitted()
	(%HonkKey as BusKey).disabled = horn == null or not horn.is_ready()
	# A key hidden while it is down never says it was let go.
	if horn and not (%HonkKey as BusKey).is_visible_in_tree():
		horn.release()
	var shield_key := %ShieldKey as ShieldKey
	shield_key.visible = shield != null and shield.is_fitted()
	if shield_key.visible:
		shield_key.up = shield.is_up()
		shield_key.disabled = not (shield_key.up or shield.is_ready())
		var tip := %ShieldTooltip as Tooltip
		var sentence := SHIELD_SURF_TIP if shield.surfs_rocks() else SHIELD_TIP
		if tip.sentence != sentence:
			tip.sentence = sentence
	# With both small keys the full word no longer fits beside a fuel gauge as wide.
	var both := (%HonkKey as BusKey).visible and shield_key.visible
	var label := %TemperatureLabel as Label
	var text := TEMPERATURE_SHORT if both else TEMPERATURE
	if label.text != text:
		label.text = text
	var fuel := %FuelGauge as FuelGauge
	fuel.noise = _fuel_noise
	fuel.fraction = _fuel_noise_share if _fuel_noise else bus.get_fuel_tank().get_fraction()
	_show_temperature()


# Near a black hole ([member BusTemperature.interference]) each readout shows nonsense in
# place of its number, more of the time the nearer the bus is, changing every
# SCRAMBLE_STEP. Under Reduce motion it holds on ERR with its bar where it truly stands.
func _scramble(delta: float) -> void:
	var interference := bus.temperature.interference if bus else 0.0
	if interference <= 0.0:
		_fuel_noise = ""
		_temperature_noise = ""
		return
	if Settings.reduce_motion:
		_fuel_noise = FUEL_NOISE[0]
		_fuel_noise_share = bus.get_fuel_tank().get_fraction()
		_temperature_noise = TEMPERATURE_NOISE[0]
		_temperature_noise_share = -1.0
		return
	_scramble_left -= delta
	if _scramble_left > 0.0:
		return
	_scramble_left = SCRAMBLE_STEP
	_fuel_noise = FUEL_NOISE.pick_random() if randf() < interference else ""
	_fuel_noise_share = randf()
	_temperature_noise = TEMPERATURE_NOISE.pick_random() if randf() < interference else ""
	_temperature_noise_share = randf()


func _show_temperature() -> void:
	var temperature := bus.temperature
	var readout := %TemperatureBox as TemperatureReadout
	readout.comfortable = temperature.comfortable_temperature
	var degrees := temperature.temperature
	if _temperature_noise and _temperature_noise_share >= 0.0:
		var gauge := %TemperatureBar as TemperatureGauge
		degrees = lerpf(gauge.minimum, gauge.maximum, _temperature_noise_share)
	readout.noise = _temperature_noise
	readout.degrees = degrees
	readout.cooling = temperature.is_cooling()


# Each bus key's action (Space, E, R) works its key as a click does, whatever has focus, so
# it needn't be clicked first. _input, not _unhandled_input: a focused button would take
# Space as its own press. Not while text is typed, as in the dev console, or while the key
# hides.
func _input(event: InputEvent) -> void:
	var key := _key_for(event)
	if not key or event.is_echo():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	if event.is_pressed():
		if not key.is_visible_in_tree():
			return
		if key.disabled:
			if key == %FrameshiftKey:
				_hint_no_route()
			return
		key.press_hotkey()
	else:
		# Even once the key has hidden, so a cap held down never stays down.
		key.release_hotkey()
	get_viewport().set_input_as_handled()


# The bus key whose action the event is, or null.
func _key_for(event: InputEvent) -> BusKey:
	for key: BusKey in [%ShieldKey, %HonkKey, %FrameshiftKey]:
		if event.is_action(key.action):
			return key
	return null


# A disabled button still hears the click, though it never presses.
func _on_frameshift_key_gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		if (%FrameshiftKey as FrameshiftKey).disabled:
			_hint_no_route()


# Only while the key is off for want of a route alone: not cooling down, held by the
# tutorial, or busy flying.
func _hint_no_route() -> void:
	if not notices or not bus or bus.last_stop or bus.grounded:
		return
	if bus.state not in [FrameshiftBus.State.DOCKED, FrameshiftBus.State.HOLDING]:
		return
	if bus.temperature.is_cooling():
		return
	notices.tell(NO_ROUTE, Notice.Kind.TUTORIAL, NO_ROUTE_SECONDS)


# Stop acts at once. Otherwise the drive charges while the key stays down.
func _on_frameshift_key_button_down() -> void:
	if not bus:
		return
	if (%FrameshiftKey as FrameshiftKey).stop:
		bus.cancel_course()
	else:
		bus.frameshift_held = true


func _on_frameshift_key_button_up() -> void:
	if bus:
		bus.frameshift_held = false


func _on_honk_key_button_down() -> void:
	if horn:
		horn.honk()


func _on_honk_key_button_up() -> void:
	if horn:
		horn.release()


func _on_shield_key_button_down() -> void:
	if shield:
		shield.toggle()
