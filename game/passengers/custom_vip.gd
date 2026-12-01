class_name CustomVip
extends Resource
## A hand-written [Vip]: who they are, what they say as they call, and what they look like.
## Whatever is left empty is rolled as any VIP's is, and so are where they wait and the
## stops of their tour. Their skin is gold whatever their race. [VipCalls] draws one now and
## then in place of a rolled VIP, at most one accepted in a star system.

## What goes before their name ("Admiral"), or empty for one of the VIPs' titles.
@export var title := ""
## Their name without the title, or empty for an ordinary one.
@export var name := ""
## What they say as they call, in BBCode as any transmission's text, or empty for their
## title's line ([constant VipTourQuest.TITLE_LINES]). [code]{pick_up}[/code] becomes the
## planet they wait at and [code]{stops}[/code] their stops in order ("Giant, Ember and
## Moon").
@export_multiline var text := ""
## What they say as the bus makes each stop of their tour, in order, as a notice with their
## photo: in BBCode as [member text] is, or empty for a stop they say nothing at.
@export var stop_lines: Array[String] = []

@export_group("Looks")
## Their race, whose head shapes they have and whose voice they talk in, or -1 for a rolled
## one.
@export_enum("Rolled:-1", "Blue:0", "Orange:1", "Green:2") var race := -1
## Which of their race's heads they have ([constant AlienLook.HEADS]), or -1 for a rolled
## one.
@export_range(-1, 1) var head := -1
## Their eyes ([constant AlienLook.EYE_STYLES]), or -1 for rolled ones.
@export_enum("Rolled:-1", "Googly:0", "Bead:1") var eyes := -1
## Their glasses' frames, or clear for none.
@export var glasses_color := Color.TRANSPARENT
@export var glasses_shape := PortraitWear.Shape.ROUND
## What they wear under the head, or clear for the portraits' own.
@export var outfit_color := Color.TRANSPARENT
## Their stubble, or clear for none.
@export var stubble_color := Color.TRANSPARENT


## Makes [param vip], rolled as any VIP, this one: their title, name and looks, each
## that is set, and the lines they say on their tour. [param rng] rolls a look of their own
## race when it changes theirs.
func dress(vip: Passenger, rng: RandomNumberGenerator) -> void:
	var rolled := vip.name.split(" ", true, 1)
	vip.name = "%s %s" % [title if title else rolled[0], name if name else rolled[-1]]
	if race >= 0 and race != vip.race:
		vip.race = race as Race.Type
		vip.look = AlienLook.random(rng, vip.race)
	var heads := AlienLook.HEADS[vip.race]
	if head >= 0:
		vip.look.head = heads[mini(head, heads.size() - 1)] as PackedScene
	if eyes >= 0:
		vip.look.eye_style = AlienLook.EYE_STYLES[eyes]
	vip.look.glasses_color = glasses_color
	vip.look.glasses_shape = glasses_shape
	vip.look.outfit_color = outfit_color
	vip.look.stubble_color = stubble_color
	if vip.tour:
		vip.tour.lines = stop_lines.duplicate()
	Vip.dress(vip)
