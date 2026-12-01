class_name ResearchLayouts
extends RefCounted
## The layouts of the research trees a save has keyed its upgrades by, and where an upgrade
## a save keys by an older layout sits now. A key is "tree/row/column", the tree's file name.

## Which layout of the research trees a save keys its upgrades by. A save from before the
## trees were first laid out again keys them by the first layout, saved as no number.
const CURRENT := 8
## Where each upgrade the first layout kept somewhere else sits now, or "" for one that is
## gone, by its key then.
const FIRST_LAYOUT_PLACES: Dictionary[String, String] = {
	"blue_tree/0/0": "blue_tree/0/2",
	"blue_tree/1/1": "blue_tree/1/0",
	"blue_tree/1/2": "",
	"blue_tree/2/0": "blue_tree/2/2",
	"blue_tree/3/1": "",
	"blue_tree/3/2": "blue_tree/3/1",
	"blue_tree/3/4": "",
	"blue_tree/4/0": "blue_tree/4/2",
	"green_tree/2/3": "green_tree/3/3",
	"green_tree/3/2": "green_tree/4/2",
	"green_tree/3/4": "",
	"green_tree/4/1": "green_tree/4/0",
	"green_tree/4/3": "green_tree/4/4",
	"orange_tree/0/0": "orange_tree/0/2",
	"orange_tree/0/1": "orange_tree/0/0",
	"orange_tree/0/3": "orange_tree/0/4",
	"orange_tree/1/2": "orange_tree/1/1",
	"orange_tree/1/4": "orange_tree/1/3",
	"orange_tree/2/0": "orange_tree/2/2",
	"orange_tree/2/2": "orange_tree/2/1",
	"orange_tree/2/3": "orange_tree/2/4",
	"orange_tree/3/1": "orange_tree/3/0",
	"orange_tree/3/3": "",
	"orange_tree/3/4": "orange_tree/3/3",
	"orange_tree/4/0": "orange_tree/4/2",
	"orange_tree/4/2": "orange_tree/4/0",
	"orange_tree/5/1": "orange_tree/5/2",
}
## Where each upgrade the second layout kept somewhere else sits now, by its key then:
## the Warp gate moved to the green tree's last row, Slingshot took its place, Research
## grant took the Express service's, and the Express service moved to the orange tree.
const SECOND_LAYOUT_PLACES: Dictionary[String, String] = {
	"blue_tree/4/3": "blue_tree/5/2",
	"blue_tree/5/2": "green_tree/5/2",
	"green_tree/4/4": "orange_tree/4/1",
	"green_tree/5/2": "green_tree/4/4",
}
## Where each upgrade the third layout kept somewhere else sits now, or "" for one that is
## gone, by its key then: Asteroid shielding is gone, its rocks now Heat shielding's, and
## Slingshot moved under Heat shielding.
const THIRD_LAYOUT_PLACES: Dictionary[String, String] = {
	"blue_tree/4/1": "",
	"blue_tree/5/2": "blue_tree/4/0",
}
## Where each upgrade the fourth layout kept somewhere else sits now, or "" for one that is
## gone, by its key then: Karaoke is gone, Sleeping pods rose a row, and the Airlock and
## the Express service under it moved to the comfort tree's left edge.
const FOURTH_LAYOUT_PLACES: Dictionary[String, String] = {
	"orange_tree/3/0": "orange_tree/2/0",
	"orange_tree/3/1": "orange_tree/3/0",
	"orange_tree/4/0": "",
	"orange_tree/4/1": "orange_tree/4/0",
}
## Where each upgrade the fifth layout kept somewhere else sits now, by its key then:
## Efficient burn and the Reserve tank swapped places, and so did Slingshot and Asteroid
## surfing.
const FIFTH_LAYOUT_PLACES: Dictionary[String, String] = {
	"blue_tree/3/1": "blue_tree/3/4",
	"blue_tree/3/4": "blue_tree/3/1",
	"blue_tree/4/0": "blue_tree/5/2",
	"blue_tree/5/2": "blue_tree/4/0",
}
## Where each upgrade the sixth layout kept somewhere else sits now, or "" for one that is
## gone, by its key then: Honk and the Passenger happiness survey swapped places, the Remote
## terminal moved to the right, Bigger portions I and II a column left and the Snack
## cart and the Food dispenser one right; the Bottomless complaints box and the Research
## grant are gone, the Business horn in the box's place.
const SIXTH_LAYOUT_PLACES: Dictionary[String, String] = {
	"green_tree/2/0": "green_tree/3/0",
	"green_tree/3/0": "green_tree/2/0",
	"green_tree/4/0": "",
	"green_tree/4/2": "green_tree/4/4",
	"green_tree/4/4": "",
	"orange_tree/0/4": "orange_tree/0/3",
	"orange_tree/1/3": "orange_tree/1/4",
	"orange_tree/2/4": "orange_tree/2/3",
	"orange_tree/3/3": "orange_tree/3/4",
}
## Where each upgrade the seventh layout kept somewhere else sits now, by its key then:
## Speed I moved a column left and Quick charge one right, so the line from Speed I to the
## Warm drive no longer crosses Quick charge.
const SEVENTH_LAYOUT_PLACES: Dictionary[String, String] = {
	"blue_tree/0/2": "blue_tree/0/1",
	"blue_tree/1/1": "blue_tree/1/2",
}
## Each layout's places, the first layout's first.
const PLACES: Array[Dictionary] = [
	FIRST_LAYOUT_PLACES,
	SECOND_LAYOUT_PLACES,
	THIRD_LAYOUT_PLACES,
	FOURTH_LAYOUT_PLACES,
	FIFTH_LAYOUT_PLACES,
	SIXTH_LAYOUT_PLACES,
	SEVENTH_LAYOUT_PLACES,
]


## Where the upgrade [param key] names in the layout [param layout] sits now, or "" where it
## is gone.
static func place_now(key: String, layout: int) -> String:
	var found := key
	for old: int in range(maxi(layout, 1), CURRENT):
		found = PLACES[old - 1].get(found, found)
	return found
