class_name RequestServing
extends RefCounted
## How the [Cabin] serves each passenger's open request: from the station over
## [constant STATION_SECONDS] while the bus waits at a planet, else from the amenity serving
## it, or the first food amenity with room once one has, so the others asking wait their
## turn, and from the player's hand while they hold its serve button. Someone waiting for an
## amenity to have room shows it. A hold ends with the request it served, so the next one
## never starts filling by itself.

## Who serves a request: the player's hand, an amenity on the bus, or the station.
enum Server { NONE = 0, PLAYER = 1, AMENITY = 2, STATION = 3 }

## Seconds the station takes to serve a request while the bus is docked, and the card's
## line meanwhile, with [code]%s[/code] for the need's [member Need.item].
const STATION_SECONDS := 1.2
const STATION_LINE := "Station serves %s"

# The amenity serving each passenger's request now.
var _served_by: Dictionary[Passenger, Amenity] = {}
# The passengers whose serve button the player holds.
var _hands: Dictionary[Passenger, bool] = {}


## The player holds [param passenger]'s serve button down, with [param held] true, or lets
## go, with it false.
func hold(passenger: Passenger, held: bool) -> void:
	if held:
		_hands[passenger] = true
	else:
		_hands.erase(passenger)


## [param passenger] left the bus: nothing serves them any more.
func forget(passenger: Passenger) -> void:
	_served_by.erase(passenger)
	_hands.erase(passenger)


## Feeds [param passenger]'s open request for [param delta] seconds: from the station while
## [param at_station], else from one of [param amenities], and by [param hand_rate] of a
## request a second while the player holds it. Served food lasts [param portion] times the
## need's time. Returns who fed it: the station before the player's hand, and that before
## an amenity, where more than one did.
func serve(
	passenger: Passenger,
	delta: float,
	at_station: bool,
	amenities: Array[Amenity],
	hand_rate: float,
	portion: float,
) -> Server:
	var request := passenger.request
	var amenity: Amenity = _served_by.get(passenger)
	if not request or amenity not in amenities:
		_served_by.erase(passenger)
		amenity = null
	if not request:
		_hands.erase(passenger)
		return Server.NONE
	var waiting_for: Amenity = null
	if at_station:
		_served_by.erase(passenger)
		amenity = null
	elif not amenity and request.food:
		for fitted: Amenity in amenities:
			if _users(fitted) < fitted.capacity:
				amenity = fitted
				_served_by[passenger] = fitted
				break
			if not waiting_for:
				waiting_for = fitted
	var rate := 0.0
	if at_station:
		rate += 1.0 / STATION_SECONDS
		passenger.show_request(STATION_LINE % request.item)
	elif amenity:
		rate += 1.0 / amenity.seconds
		passenger.show_request(amenity.get_line(request))
	elif waiting_for:
		passenger.show_request(waiting_for.waiting_line)
	else:
		passenger.show_request("")
	var server := Server.STATION if at_station else Server.AMENITY if amenity else Server.NONE
	if _hands.has(passenger):
		rate += hand_rate
		if not at_station:
			server = Server.PLAYER
	if rate > 0.0:
		passenger.feed(rate * delta, portion)
	if not passenger.request:
		forget(passenger)
	return server


# How many requests [param amenity] serves now.
func _users(amenity: Amenity) -> int:
	return _served_by.values().count(amenity)
