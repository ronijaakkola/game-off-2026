extends Node
## Warns as the bus's temperature climbs to [constant BusStatusPanel.TEMPERATURE_HIGH],
## where the gauge turns amber: a closable warning notice that clears by itself once it is
## back under it, or once the bus overheats. Overheated, an error notice shows until the
## cooldown is over, and then an info notice for [constant COOLED_SECONDS] says the drive
## can charge again. Overheating also scares everyone on board
## ([constant OVERHEAT_SHOCK]) and gives them a line about it on their card for the length
## of the cooldown, and sounds ([constant OVERHEAT_SOUND]). On the way there a siren warns,
## louder as it nears ([HeatSiren]). Past the comfortable
## temperature, it tells the cabin they are uncomfortable, and the portrait studio how much
## they sweat. The first time they become uncomfortable, the heat zone's feature hint points
## at the temperature gauge, offered every frame they are until the hints take it.

const WARNING_TEXT := "The bus is overheating. Steer away from the star."
const OVERHEATED_TEXT := "The bus overheated. Cooling down..."
const COOLED_TEXT := "The bus has now cooled down. You can charge your frameshift drive."
## The scare everyone on board takes when the bus overheats: less than running dry, since
## the cooldown costs time on top.
const OVERHEAT_SHOCK := -5.0
## Seconds the cooled down notice shows.
const COOLED_SECONDS := 6.0
## Plays from the overheating on. Its jingle, 8.86 s in, says the bus is good to go: the
## cooldown ends 8.89 s in by the clock, so a new version keeps the jingle where it is.
const OVERHEAT_SOUND := preload("res://game/solar_system/overheat.ogg")

@export var bus: FrameshiftBus
@export var notices: NoticeStack
@export var cabin: Cabin
@export var portrait_studio: PortraitStudio
@export var hints: FeatureHints
## Holds the temperature gauge the heat zone's hint points at.
@export var bus_bars: BusStatusPanel

# The temperature last frame.
var _last := 0.0
var _warning: Notice
var _overheated: Notice
# Whether the hints took the heat zone's hint, so it isn't offered again.
var _hint_taken := false
# Its own player, not Audio.play_sfx: it pauses with the game, as the cooldown does.
var _player: AudioStreamPlayer


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.stream = OVERHEAT_SOUND
	_player.bus = Audio.BUS_NAMES[Audio.Bus.SFX]
	add_child(_player)
	# Decoded now, so it doesn't start late, behind the cooldown.
	Audio.warm_up(OVERHEAT_SOUND)
	var siren := HeatSiren.new()
	siren.temperature = bus.temperature
	add_child(siren)
	_last = bus.temperature.temperature
	bus.temperature.overheated.connect(_on_overheated)
	hints.set_debug_target(&"heat_zone", bus_bars.get_temperature_gauge)


func _process(_delta: float) -> void:
	var temperature := bus.temperature
	var degrees := temperature.temperature
	var high := degrees >= BusStatusPanel.TEMPERATURE_HIGH
	var cooling := temperature.is_cooling()
	var uncomfortable := temperature.is_uncomfortable()
	if uncomfortable and not cooling and not _hint_taken:
		_hint_taken = hints.offer(&"heat_zone", bus_bars.get_temperature_gauge())
	cabin.uncomfortable = uncomfortable
	portrait_studio.sweat = temperature.get_discomfort()
	if high and _last < BusStatusPanel.TEMPERATURE_HIGH and not cooling:
		_warning = notices.push(WARNING_TEXT, Notice.Kind.WARNING, true)
	elif _warning and (not high or cooling):
		_dismiss(_warning)
		_warning = null
	if cooling and not _overheated:
		_overheated = notices.push(OVERHEATED_TEXT, Notice.Kind.ERROR)
	elif _overheated and not cooling:
		_dismiss(_overheated)
		_overheated = null
		notices.push(COOLED_TEXT, Notice.Kind.INFO, false, COOLED_SECONDS)
	_last = degrees


# The shock first, so anyone it wakes reacts too.
func _on_overheated() -> void:
	_player.volume_linear = Audio.get_clip_volume(OVERHEAT_SOUND)
	_player.play()
	cabin.shock(OVERHEAT_SHOCK)
	cabin.react_to_overheat(bus.temperature.cooldown_time)


func _dismiss(notice: Notice) -> void:
	if is_instance_valid(notice):
		notice.dismiss()
