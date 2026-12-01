class_name AlienLook
extends RefCounted
## What a passenger looks like in their portrait: one of their [Race]'s head shapes and an
## eye style, for now each picked at random, and their race's skin colour. A hand-written
## passenger can also wear glasses, stubble and an outfit of their own colour
## ([CustomVip]).

## Each race's head shapes. A race's heads share a build, so its shape shows the race as
## well as its colour, and differ in a detail. Blue are tall and smooth with eyes in the
## face; orange are low mounds with no neck; green have a thin neck, with their eyes out on
## the ends of stalks or a bar.
const HEADS: Dictionary[Race.Type, Array] = {
	Race.Type.BLUE:
	[
		preload("res://game/passengers/models/head_dome.glb"),
		preload("res://game/passengers/models/head_bean.glb"),
	],
	Race.Type.ORANGE:
	[
		preload("res://game/passengers/models/head_blob.glb"),
		preload("res://game/passengers/models/head_mound.glb"),
	],
	Race.Type.GREEN:
	[
		preload("res://game/passengers/models/head_stalks.glb"),
		preload("res://game/passengers/models/head_hammer.glb"),
	],
}
const EYE_STYLES: Array[AlienEyeStyle] = [
	preload("res://game/passengers/eye_styles/googly.tres"),
	preload("res://game/passengers/eye_styles/bead.tres"),
]
var head: PackedScene
var eye_style: AlienEyeStyle
var skin_color: Color
## Their glasses' frames, or clear for none.
var glasses_color := Color.TRANSPARENT
## Their glasses' shape.
var glasses_shape := PortraitWear.Shape.ROUND
## What they wear under the head, or clear for the portraits' own.
var outfit_color := Color.TRANSPARENT
## Their stubble, or clear for none.
var stubble_color := Color.TRANSPARENT


## A look in [param race]'s skin colour and one of its head shapes, with every other part
## picked by [param rng].
static func random(rng: RandomNumberGenerator, race: Race.Type) -> AlienLook:
	var look := AlienLook.new()
	var heads := HEADS[race]
	look.head = heads[rng.randi_range(0, heads.size() - 1)] as PackedScene
	look.eye_style = EYE_STYLES[rng.randi_range(0, EYE_STYLES.size() - 1)]
	look.skin_color = Race.SKIN_COLORS[race]
	return look


## The look [method to_save] gave, for a passenger of [param race]. A part it doesn't
## name is the first of its kind.
static func from_save(saved: Dictionary, race: Race.Type) -> AlienLook:
	var look := AlienLook.new()
	var heads := HEADS[race]
	look.head = heads[clampi(int(saved.get("head", 0)), 0, heads.size() - 1)] as PackedScene
	look.eye_style = EYE_STYLES[clampi(int(saved.get("eyes", 0)), 0, EYE_STYLES.size() - 1)]
	look.skin_color = Race.SKIN_COLORS[race]
	look.glasses_color = Color.from_string(saved.get("glasses", ""), Color.TRANSPARENT)
	look.glasses_shape = int(saved.get("glasses_shape", 0)) as PortraitWear.Shape
	look.outfit_color = Color.from_string(saved.get("outfit", ""), Color.TRANSPARENT)
	look.stubble_color = Color.from_string(saved.get("stubble", ""), Color.TRANSPARENT)
	return look


## Which of [param race]'s heads and which eye style it has, for a save game, and any
## glasses, outfit and stubble. The skin colour comes from the race.
func to_save(race: Race.Type) -> Dictionary:
	var saved := {
		"head": maxi(HEADS[race].find(head), 0), "eyes": maxi(EYE_STYLES.find(eye_style), 0)
	}
	if glasses_color.a > 0.0:
		saved["glasses"] = glasses_color.to_html()
		saved["glasses_shape"] = glasses_shape
	if outfit_color.a > 0.0:
		saved["outfit"] = outfit_color.to_html()
	if stubble_color.a > 0.0:
		saved["stubble"] = stubble_color.to_html()
	return saved
