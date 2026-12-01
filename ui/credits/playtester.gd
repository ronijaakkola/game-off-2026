class_name Playtester
extends RefCounted
## One of the people who tested the game, as the credits show them: their name over a
## passenger's portrait. The list's looks are dealt out ([method cast]), so the portraits
## differ as much as the looks allow, and what each does, its mood and how its print is
## tilted are drawn from the name. The same list always gives each name the same portrait.

## What a portrait may do: nothing, eat, drink or dance, nothing as likely as the rest
## together. None watches anything: a face lit by a screen that isn't there looks odd.
enum Doing { NOTHING, EAT, DRINK, DANCE }

const DOINGS: Array[Doing] = [
	Doing.NOTHING, Doing.NOTHING, Doing.NOTHING, Doing.EAT, Doing.DRINK, Doing.DANCE
]
## The print's tilt, in degrees either way.
const TILT := Vector2(0.5, 2.0)

var display_name := ""
var race := Race.Type.BLUE
var look: AlienLook
var doing := Doing.NOTHING
## Whether they beam now and then, as a content passenger does; the rest look neutral.
var content := false
## How far the print is tilted, in degrees, counter-clockwise.
var tilt := 0.0
## Places the lights in the print's backdrop.
var backdrop_seed := 0.0


## The playtesters called [param names], in that order. Every race, head and eye style
## goes to one of them before any goes to a second, dealt in the order of the names' hashes,
## so where a name stands in the list changes nothing.
static func cast(names: Array[String]) -> Array[Playtester]:
	var testers: Array[Playtester] = []
	var seeds: Array[int] = []
	var deal: Array[int] = []
	# How many of each name there are so far, so two of a name differ.
	var seen := {}
	for tester_name: String in names:
		var earlier: int = seen.get(tester_name, 0)
		seen[tester_name] = earlier + 1
		deal.append(testers.size())
		seeds.append(tester_name.hash() + earlier)
		testers.append(_drawn(tester_name, seeds.back()))
	deal.sort_custom(func(a: int, b: int) -> bool: return seeds[a] < seeds[b])
	var races := Race.Type.values()
	var heads := races.size() * 2
	for i: int in deal.size():
		var tester := testers[deal[i]]
		tester.race = races[i % races.size()] as Race.Type
		var saved := {"head": i / races.size() % 2, "eyes": i / heads % 2}
		tester.look = AlienLook.from_save(saved, tester.race)
	return testers


# The playtester called [param tester_name], with everything but their race and look, drawn
# from [param name_seed].
static func _drawn(tester_name: String, name_seed: int) -> Playtester:
	var rng := RandomNumberGenerator.new()
	rng.seed = name_seed
	var tester := Playtester.new()
	tester.display_name = tester_name
	tester.doing = DOINGS[rng.randi_range(0, DOINGS.size() - 1)]
	tester.content = rng.randf() < 0.5
	tester.tilt = rng.randf_range(TILT.x, TILT.y) * (1.0 if rng.randf() < 0.5 else -1.0)
	tester.backdrop_seed = rng.randf_range(0.0, 100.0)
	return tester


## A portrait of them, not yet in the tree, doing what they do.
func new_portrait() -> AlienPortrait:
	var portrait := PortraitStudio.new_portrait(look, null)
	portrait.content = content
	portrait.dancing = doing == Doing.DANCE
	match doing:
		Doing.EAT:
			portrait.action = Need.Action.EAT
		Doing.DRINK:
			portrait.action = Need.Action.DRINK
	return portrait
