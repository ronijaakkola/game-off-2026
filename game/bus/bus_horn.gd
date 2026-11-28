class_name BusHorn
extends Node3D
## The bus's horn, which the Honk upgrade fits ([constant BusTraits.Type.HONK]). A honk
## ([method honk]) sounds, and a thin white ring of its own spreads from the bus on the
## orbit plane, out to as far as the honk is heard, fading as it goes, as a capsule's
## beacon does ([PingRing]). Honks one soon after another each carry a little farther than
## the last ([constant STREAK_REACH]). Each planet within reach that the bus isn't waiting
## at may answer with someone new in its line ([method WaitingPassengers.add], so never
## past what a line holds), and then hears no honk for a while, so honking again gains
## nothing there.

const SOUND := preload("res://game/bus/honk.ogg")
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

## The bus it is on.
@export var bus: FrameshiftBus
## The lines a honk adds to. None, and it only sounds.
@export var waiting: WaitingPassengers
## Where the planets that can hear it are.
@export var star_map: StarMap
## The chance that a planet that hears a honk gets someone new in its line.
@export_range(0.0, 1.0, 0.05) var chance := 0.25

var _rng := RandomNumberGenerator.new()
# The rings still spreading, with the seconds each has spread for and takes in all.
var _rings: Array[PingRing] = []
var _ages: Array[float] = []
var _lengths: Array[float] = []
# Seconds since the last honk, and how many honks in a row came soon after one another.
var _since_honk := INF
var _streak := 0
# Seconds until each planet that heard a honk hears one again.
var _deaf: Dictionary[Planet, float] = {}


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
		else:
			_show_ring(i)


## Whether the bus has a horn: the Honk upgrade is researched.
func is_fitted() -> bool:
	return bus != null and bus.get_stats().get_traits().has(BusTraits.Type.HONK)


## Sounds the horn, if the bus has one, and sends out a ring.
func honk() -> void:
	if not is_fitted():
		return
	Audio.play_sfx(SOUND)
	_streak = mini(_streak + 1, STREAK_MAX) if _since_honk <= STREAK_SECONDS else 0
	_since_honk = 0.0
	var reach := REACH * (1.0 + STREAK_REACH * _streak)
	var ring := PingRing.new(reach, RING_WIDTH)
	ring.top_level = true
	add_child(ring)
	_rings.append(ring)
	_ages.append(0.0)
	_lengths.append(RING_SECONDS * reach / REACH)
	_show_ring(_rings.size() - 1)
	if not waiting or not star_map:
		return
	var held: Planet = bus.get_docked_planet() if bus.is_at_planet() else null
	for planet: Planet in star_map.get_active_planets():
		if planet == held or _deaf.has(planet):
			continue
		if _flat(planet.get_body_global_position()).distance_to(_flat(bus.global_position)) > reach:
			continue
		_deaf[planet] = LISTEN_SECONDS
		if _rng.randf() < chance:
			waiting.add(planet)


# Each ring follows the bus as it spreads, fast at first.
func _show_ring(index: int) -> void:
	_rings[index].global_position = _flat(bus.global_position)
	_rings[index].show_spread(ease(_ages[index] / _lengths[index], 0.35), RING_FADE_FROM)


func _flat(point: Vector3) -> Vector3:
	return Vector3(point.x, 0.0, point.z)
