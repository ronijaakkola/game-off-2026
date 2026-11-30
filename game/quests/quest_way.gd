extends Node
## Points out where the quest whose row the pointer is on in the goal panel
## ([member QuestGiver.pointed]) sends the bus, in the race colour of the passenger who
## asked, for the trip arc to show the way there from the bus, as a group's header in the
## On board panel does: the planet [method Quest.get_way] gives, which for a warp is the
## nearest gate's, or with none, a hop's hop location in open space ([HopGoal]). A quest
## that sends the bus nowhere it can point to, as a sauna does, or one already done or
## failed, points out nothing. It follows that place as it changes, as a VIP's tour does
## once they board, or a warp's as another gate comes nearer.

## The pointer came onto the row of a quest under way that sends the bus to
## [param planet], or left it, with null. [param color] is the race colour of who asked.
signal destination_previewed(planet: Planet, color: Color)
## The pointer came onto the row of a quest under way that sends the bus to [param spot], a
## place in open space in global space. Leaving it sends destination_previewed with null.
signal spot_previewed(spot: Vector3, color: Color)

## Whose quests' rows the goal panel shows.
@export var quest_giver: QuestGiver

# The planet last sent in destination_previewed, or the spot last sent in spot_previewed
# while _in_space.
var _previewed: Planet
var _previewed_spot := Vector3.ZERO
var _in_space := false


func _process(_delta: float) -> void:
	var quest := quest_giver.pointed if quest_giver else null
	var planet: Planet = null
	var hop: HopGoal = null
	if quest and quest.goal and quest.goal.is_active() and quest_giver.bus:
		planet = quest.get_way(quest_giver.bus)
		hop = quest.goal as HopGoal if not planet else null
	var spot := hop.get_spot() if hop else Vector3.ZERO
	var same_spot := _in_space and spot.is_equal_approx(_previewed_spot)
	if planet == _previewed and (hop != null) == _in_space and (not hop or same_spot):
		return
	_previewed = planet
	_previewed_spot = spot
	_in_space = hop != null
	var color := Color.WHITE
	if quest and quest.passenger:
		color = Race.SKIN_COLORS[quest.passenger.race]
	if hop:
		spot_previewed.emit(spot, color)
	else:
		destination_previewed.emit(planet, color)
