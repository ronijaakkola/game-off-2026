class_name ExpressService
extends Node
## The Express service upgrade ([constant BusTraits.Type.EXPRESS_SERVICE]): while the bus
## flies within [constant REACH] of a passenger's destination, off its surface, their card's
## option drops them off there ([method drop]) instead of kicking them, Airlock or not. They
## get off at once and pay and rate as at their stop ([method Cabin.drop_off]); nobody else
## takes a shock or counts a stop, so the bus flies on to the next without docking. Not The
## Boss, nor a VIP on their tour, nor anyone going nowhere, nor anyone whose quest is under
## way: dropped off, it would fail before the cost of failing it could land.

## How far off the destination's surface the bus can drop someone off, in units.
const REACH := 4.0

## The bus whose trait it follows and whose place it measures.
@export var bus: FrameshiftBus
## The cabin it drops passengers off from.
@export var cabin: Cabin
## Says whose quest is under way. None, and nobody's is.
@export var quest_giver: QuestGiver


## Whether [param passenger] can be dropped off now.
func can_drop(passenger: Passenger) -> bool:
	if bus == null or not bus.get_stats().get_traits().has(BusTraits.Type.EXPRESS_SERVICE):
		return false
	if bus.state != FrameshiftBus.State.FLYING or bus.is_towing():
		return false
	var planet := passenger.destination
	if planet == null or passenger.tour or BossPassenger.is_boss(passenger):
		return false
	if _is_on_quest(passenger) or passenger not in cabin.get_passengers():
		return false
	var gap := RouteStop.flat(planet.get_body_global_position() - bus.global_position).length()
	return gap <= planet.radius + REACH


## Drops [param passenger] off at their destination, when [method can_drop]. False, and
## nothing happens, otherwise.
func drop(passenger: Passenger) -> bool:
	return can_drop(passenger) and cabin.drop_off(passenger)


func _is_on_quest(passenger: Passenger) -> bool:
	if quest_giver == null:
		return false
	var quest := quest_giver.get_quest()
	if quest == null or quest.passenger != passenger:
		return false
	return quest.goal == null or quest.goal.is_active()
