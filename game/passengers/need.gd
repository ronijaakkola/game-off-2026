class_name Need
extends Resource
## Something a passenger asks for during a ride, such as a snack, a drink or entertainment.
## While the request is open the passenger's happiness heads for 0, until the player serves
## it with the serve button, as [member served_by_drag] has it, or a food [Amenity] on the
## bus does.

## What a passenger's portrait acts out while the need is served.
enum Action { NONE = 0, EAT = 1, DRINK = 2, WATCH = 3 }

## Names the need, so an amenity can say which one it serves.
@export var id: StringName
## The card's line while the request is open.
@export var request_line := "Wants something"
## A snack or a drink: food amenities serve it, and bigger portions make it last longer.
@export var food := false
## What they get, for an amenity's line: "a snack".
@export var item := "something"
## The serve button's text on the card.
@export var serve_label := "Serve"
## The serve button's icon on the card, white so the button tints it.
@export var icon: Texture2D
## Whether the player serves it by dragging the serve button's slider to the right end, as a
## drink is poured, rather than by holding the button.
@export var served_by_drag := false
## What their portrait acts out while it is served, by the player or an amenity.
@export var served_action := Action.NONE
## The card's line while the player's service lasts.
@export var served_line := "Enjoying it"
## Seconds the served activity lasts, before the passenger goes back to idling.
@export_range(0.0, 60.0, 0.5) var served_seconds := 5.0
## Seconds from boarding, or from the end of the last served activity, to the next
## request: a random value between these two.
@export_range(1.0, 600.0, 1.0) var min_interval := 20.0
@export_range(1.0, 600.0, 1.0) var max_interval := 40.0
## The least of an interval someone just on board waits before first asking, as a fraction
## of it: their first wait is a random part of an interval, from this much to all of it.
## At 1 everyone waits a whole interval, and those picked up together ask together.
@export_range(0.0, 1.0, 0.05) var first_wait := 1.0
## How much happiness the passenger loses a second while the request is open and nobody
## serves it.
@export_range(0.5, 20.0, 0.5) var fall_rate := 3.0
