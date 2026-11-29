class_name TowSound
extends FlightSound
## The tow ship's flying sound, played as the bus's is ([FlightSound]): it fades in as
## [member ship] shifts in and fades out as it shifts out again.

## The tow ship whose flight it follows, in place of [member FlightSound.bus].
@export var ship: TowShip


func _should_play() -> bool:
	return ship != null and ship.can_process() and ship.is_flying()
