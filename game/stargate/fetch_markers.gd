class_name FetchMarkers
extends Node
## Where the things The Boss has the player fetch wait ([FetchGoal]): a picture of each,
## on a pick-up marker's card ([PickUpMarker]), over its planet ([PickUpMarkers]), until it
## is fetched. The pointer on the planet opens the card to the thing's name over
## [constant LINE]. A planet where someone waits to be picked up keeps their marker, and
## the thing's shows once they are gone. The star chart flags the thing's star instead
## ([StarFlags]).

## The picture of each thing, by [member FetchGoal.thing].
const PICTURES: Dictionary[String, Texture2D] = {
	BossPickUp.BRIEFCASE: preload("res://game/stargate/items/briefcase.png"),
	BossPickUp.BOWTIE: preload("res://game/stargate/items/bowtie.png"),
}
## The line under the thing's name on the open card.
const LINE := "The Boss left it here"

## The goals whose things are shown.
@export var goals: GoalTracker
@export var pick_up_markers: PickUpMarkers

# The marker this put over each thing's planet.
var _markers: Dictionary[FetchGoal, Control] = {}


func _process(_delta: float) -> void:
	var fetches := _get_fetches()
	for fetch: FetchGoal in _markers.keys():
		if fetch not in fetches:
			_remove(fetch)
	for fetch: FetchGoal in fetches:
		# Anyone waiting there to be picked up has the planet's marker first.
		if not pick_up_markers.has_marker(fetch.planet):
			pick_up_markers.show_item(
				fetch.planet, PICTURES[fetch.thing], fetch.thing.capitalize(), LINE
			)
			_markers[fetch] = pick_up_markers.get_marker(fetch.planet)


# What is still to fetch.
func _get_fetches() -> Array[FetchGoal]:
	var fetches: Array[FetchGoal] = []
	for goal: Goal in goals.get_goals():
		if goal is FetchGoal and not goal.is_met():
			fetches.append(goal as FetchGoal)
	return fetches


# The marker of [param fetch], fetched or no longer asked for, goes.
func _remove(fetch: FetchGoal) -> void:
	var planet := fetch.planet
	if _markers[fetch] == pick_up_markers.get_marker(planet):
		pick_up_markers.remove_marker(planet)
	_markers.erase(fetch)
