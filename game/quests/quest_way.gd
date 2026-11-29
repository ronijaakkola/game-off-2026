extends Node
## Points out where the quest whose row the pointer is on in the goal panel
## ([member QuestGiver.pointed]) sends the bus: its planet, in the race colour of the
## passenger who asked, for the trip arc to show the way there from the bus, as a group's
## header in the On board panel does. A quest with no planet, as a hop is, or one already
## done or failed, points out nothing. It follows the quest's planet as it changes, as a
## VIP's tour does once they board.

## The pointer came onto the row of a quest under way that sends the bus to
## [param planet], or left it, with null. [param color] is the race colour of who asked.
signal destination_previewed(planet: Planet, color: Color)

## Whose quests' rows the goal panel shows.
@export var quest_giver: QuestGiver

# The planet last sent in destination_previewed.
var _previewed: Planet


func _process(_delta: float) -> void:
	var quest := quest_giver.pointed if quest_giver else null
	var planet: Planet = null
	if quest and quest.goal and quest.goal.is_active():
		planet = quest.get_planet()
	if planet == _previewed:
		return
	_previewed = planet
	var color := Color.WHITE
	if planet and quest.passenger:
		color = Race.SKIN_COLORS[quest.passenger.race]
	destination_previewed.emit(planet, color)
