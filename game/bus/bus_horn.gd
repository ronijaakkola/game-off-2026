class_name BusHorn
extends Node3D
## The bus's horn, which the Honk upgrade fits ([constant BusTraits.Type.HONK]). A honk
## ([method honk]) sounds, and a thin white ring of its own spreads from the bus on the
## orbit plane, out to as far as the honk is heard, fading as it goes, as a capsule's
## beacon does ([PingRing]). Honks one soon after another each carry a little farther than
## the last ([constant STREAK_REACH]). Each planet within reach, the one the bus is docked
## at too, may answer with someone new in its line ([method WaitingPassengers.add], so
## never past what a line holds), and then hears no honk for a while, so honking again
## gains nothing there. A planet that answers sends a small ring of its own, and the quick
## text over the bus says how many came ([constant ANSWER_TEXT]). With the Golden horn
## ([constant BusTraits.Type.BUSINESS_HORN]), every planet that hears it gets someone new,
## and they may be a business passenger ([member business_chance]). From the
## moment The Boss's call is answered ([method BossPickUp.is_under_way]) it brings nobody,
## and through a jump, with the star chart open or at the headquarters ([BusGadgetWindow])
## it doesn't sound at all.

## It sounded.
signal honked

## What the quick text over the bus says when a honk brings someone, one or more.
const ANSWER_TEXT := "+1 passenger"
const ANSWER_TEXT_MANY := "+%d passengers"
const ANSWER_ICON := preload("res://shared/icons/user.svg")
## How far from the bus a planet hears a honk, which is how far its ring spreads.
const REACH := 2.0
## A honk within [constant STREAK_SECONDS] of the last carries this share of
## [constant REACH] farther than it did, up to [constant STREAK_MAX] honks on.
const STREAK_SECONDS := 1.1
const STREAK_REACH := 0.1
const STREAK_MAX := 5
## How thick a ring's line is at its full size, and the seconds one takes to spread
## [constant REACH]; a ring that goes farther takes as much longer.
const RING_WIDTH := 0.02
const RING_SECONDS := 1.1
## The share of its way out from which a ring fades, so it is seen as far as it is heard.
const RING_FADE_FROM := 0.8
## Seconds a planet that heard a honk hears no other.
const LISTEN_SECONDS := 20.0
## How far past its rim the ring of a planet that answered spreads, and the seconds it takes.
const ANSWER_REACH := 0.7
const ANSWER_SECONDS := 0.9

## The bus it is on.
@export var bus: FrameshiftBus
## The lines a honk adds to. None, and it only sounds.
@export var waiting: WaitingPassengers
## Where the planets that can hear it are.
@export var star_map: StarMap
## The quick text over the bus, which says how many a honk brought. None, and it says
## nothing.
@export var quick_text: BusQuickText
## Once its call is answered, a honk brings nobody. None, and it always can.
@export var boss_pick_up: BossPickUp
## It doesn't sound through a jump, nor with the star chart open. None, and it can.
@export var system_jump: SystemJump
@export var star_chart: StarChart
## The chance that a planet that hears a honk gets someone new in its line. With the
## Golden horn, it always does.
@export_range(0.0, 1.0, 0.05) var chance := 0.25
## With the Golden horn, the chance that someone a honk brings is a business passenger,
## where one could turn up at all. Otherwise they are whoever the line would have had.
@export_range(0.0, 1.0, 0.05) var business_chance := 0.5

var _rng := RandomNumberGenerator.new()
var _sound: HornSound
# The rings still spreading, with the seconds each has spread for and takes in all, and the
# planet each spreads from, or null for one that spreads from the bus.
var _rings: Array[PingRing] = []
var _ages: Array[float] = []
var _lengths: Array[float] = []
var _sources: Array[Planet] = []
# Seconds since the last honk, and how many honks in a row came soon after one another.
var _since_honk := INF
var _streak := 0
# Seconds until each planet that heard a honk hears one again.
var _deaf: Dictionary[Planet, float] = {}


func _ready() -> void:
	_sound = HornSound.new()
	add_child(_sound)


func _process(delta: float) -> void:
	_since_honk += delta
	for planet: Planet in _deaf.keys():
		_deaf[planet] -= delta
		if _deaf[planet] <= 0.0:
			_deaf.erase(planet)
	for i: int in range(_rings.size() - 1, -1, -1):
		_ages[i] += delta
		if _ages[i] >= _lengths[i]:
			_rings[i].queue_free()
			_rings.remove_at(i)
			_ages.remove_at(i)
			_lengths.remove_at(i)
			_sources.remove_at(i)
		else:
			_show_ring(i)


## Whether the bus has a horn: the Honk upgrade is researched.
func is_fitted() -> bool:
	return bus != null and bus.get_stats().get_traits().has(BusTraits.Type.HONK)


## Whether it can sound now: fitted, and the bus's gadgets may work ([BusGadgetWindow]).
func is_ready() -> bool:
	return is_fitted() and BusGadgetWindow.is_open(system_jump, star_chart, star_map)


## Sounds the horn, if it is ready, until [method release], and sends out a ring.
func honk() -> void:
	if not is_ready():
		return
	_sound.press()
	honked.emit()
	_streak = mini(_streak + 1, STREAK_MAX) if _since_honk <= STREAK_SECONDS else 0
	_since_honk = 0.0
	var reach := REACH * (1.0 + STREAK_REACH * _streak)
	_send_ring(reach, RING_SECONDS * reach / REACH, null)
	if not waiting or not star_map or (boss_pick_up and boss_pick_up.is_under_way()):
		return
	var came := 0
	var business_horn := bus.get_stats().get_traits().has(BusTraits.Type.BUSINESS_HORN)
	for planet: Planet in star_map.get_active_planets():
		if _deaf.has(planet):
			continue
		if _flat(planet.get_body_global_position()).distance_to(_flat(bus.global_position)) > reach:
			continue
		_deaf[planet] = LISTEN_SECONDS
		if not business_horn and _rng.randf() >= chance:
			continue
		var before := waiting.count_at(planet)
		waiting.add(planet, business_horn and _rng.randf() < business_chance)
		if waiting.count_at(planet) > before:
			came += 1
			_send_ring(planet.get_body_radius() + ANSWER_REACH, ANSWER_SECONDS, planet)
	if came > 0 and quick_text:
		var text := ANSWER_TEXT if came == 1 else ANSWER_TEXT_MANY % came
		quick_text.show_text(text, ANSWER_ICON, BusQuickText.Kind.GAIN)


## Lets the horn go, so its tail rings out.
func release() -> void:
	_sound.release()


# Sends a ring out to [param reach] over [param seconds], from [param source], or from the
# bus with null.
func _send_ring(reach: float, seconds: float, source: Planet) -> void:
	var ring := PingRing.new(reach, RING_WIDTH)
	ring.top_level = true
	add_child(ring)
	_rings.append(ring)
	_ages.append(0.0)
	_lengths.append(seconds)
	_sources.append(source)
	_show_ring(_rings.size() - 1)


# Each ring follows what it spreads from, fast at first.
func _show_ring(index: int) -> void:
	var source := _sources[index]
	var at := source.get_body_global_position() if source else bus.global_position
	_rings[index].global_position = _flat(at)
	_rings[index].show_spread(ease(_ages[index] / _lengths[index], 0.35), RING_FADE_FROM)


func _flat(point: Vector3) -> Vector3:
	return Vector3(point.x, 0.0, point.z)
