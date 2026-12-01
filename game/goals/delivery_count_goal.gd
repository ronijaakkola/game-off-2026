class_name DeliveryCountGoal
extends Goal
## A milestone: deliver [member target] passengers, counted from when the goal is added,
## or only those of [member type] when it has one, and only those who weren't late when
## [member on_time]. Kicked passengers don't count.

var target: int
var delivered := 0
## The only kind of passenger it counts, or null for everyone.
var type: PassengerType
## Whether only those delivered on time count.
var on_time := false
## Whether the text says "any", for a goal without [member type] where other kinds of passenger
## turn up, so the player can tell it counts them too.
var any := false


func _init(count: int, of_type: PassengerType = null, in_time := false) -> void:
	target = maxi(count, 1)
	type = of_type
	on_time = in_time


func get_text() -> String:
	var noun := "passenger" if target == 1 else "passengers"
	var text := "Deliver %s%d %s" % ["any " if any else "", target, noun]
	if type:
		text = "Deliver %d %s %s" % [target, _in_sentence(type.display_name), noun]
	return text + (" on time" if on_time else "")


# A type's name as it reads mid-sentence: lower case, apart from an acronym such as VIP.
static func _in_sentence(display_name: String) -> String:
	if display_name == display_name.to_upper():
		return display_name
	return display_name.to_lower()


func get_progress() -> float:
	return minf(float(delivered) / target, 1.0)


func to_save() -> Dictionary:
	var saved := super()
	saved["delivered"] = delivered
	return saved


func load_save(saved: Dictionary) -> void:
	delivered = int(saved.get("delivered", delivered))
	super(saved)


func put_completed() -> bool:
	delivered = target
	return super()


func _on_delivered(passenger: Passenger) -> void:
	if type and passenger.type != type:
		return
	if on_time and passenger.ride.get_late_seconds() > 0.0:
		return
	delivered += 1
	if delivered >= target:
		_complete()
	else:
		changed.emit()
