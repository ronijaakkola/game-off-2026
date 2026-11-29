class_name RatingRow
extends Control
## A passenger card's bottom row: their happiness bar ([member trip]) while they ride, and
## the stars they rate the ride ([member stars]) once they get off. [method reveal] swaps
## them: the bar sinks and fades out while empty stars drop in from above and fade in, a
## little behind it, then the stars fill up to the rating one after another, each swelling
## as it fills. Five stars then cheer: they flash white and settle to gold while the row
## jumps up in size from its left end and springs back, and [signal cheered] lets the
## card cheer along. Under Reduce motion the row only crossfades, and the stars only
## change colour.

## The stars have filled up to [param rating].
signal filled(rating: float)
## The stars filled to five and cheered.
signal cheered

## Seconds the swap takes, and how far behind the bar the stars come.
const SWAP_SECONDS := 0.3
const SWAP_STAGGER := 0.1
## How far the bar sinks and the stars drop, in pixels. Reduce motion only fades them.
const SWAP_PIXELS := 6.0
## Seconds each star takes to fill once the stars are in.
const STAR_FILL_SECONDS := 0.18
## How big the row jumps on five stars, and the seconds it takes to get there and to spring
## back.
const CHEER_SCALE := 1.6
const CHEER_UP_SECONDS := 0.12
const CHEER_BACK_SECONDS := 0.4
## Seconds the stars take to settle from the flash's white to their gold.
const FLASH_SECONDS := 0.35

## The happiness bar's row, and the stars that take its place.
@export var trip: Control
@export var stars: StarIcon

# The swap and the fill, then the cheer.
var _play: Tween


## Swaps the bar for [param rating] stars out of [constant Passenger.MAX_STARS], and
## cheers once they fill to five.
func reveal(rating: float) -> void:
	var still := Settings.reduce_motion
	var drop := 0.0 if still else SWAP_PIXELS
	var rest_y := (trip.size.y - stars.size.y) * 0.5
	stars.fill = 0.0
	stars.bump = not still
	stars.modulate.a = 0.0
	stars.position.y = rest_y - drop
	stars.visible = true
	if _play:
		_play.kill()
	_play = create_tween().set_parallel()
	_play.tween_property(trip, ^"modulate:a", 0.0, SWAP_SECONDS)
	(
		_play
		. tween_property(trip, ^"position:y", drop, SWAP_SECONDS)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	_play.tween_property(stars, ^"modulate:a", 1.0, SWAP_SECONDS).set_delay(SWAP_STAGGER)
	(
		_play
		. tween_property(stars, ^"position:y", rest_y, SWAP_SECONDS)
		. set_delay(SWAP_STAGGER)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	var filled := clampf(rating, 0.0, stars.count)
	_play.chain().tween_property(stars, ^"fill", filled, rating * STAR_FILL_SECONDS)
	_play.chain().tween_callback(_on_filled.bind(filled))


func _on_filled(rating: float) -> void:
	filled.emit(rating)
	if rating >= Passenger.MAX_STARS:
		_cheer()


# The stars flash and settle to gold, and the row jumps from its left end and springs
# back.
func _cheer() -> void:
	# First, so the card cheers in the stars' gold, not the flash's white.
	cheered.emit()
	var gold := stars.color
	stars.color = Color.WHITE
	_play = create_tween().set_parallel()
	_play.tween_property(stars, ^"color", gold, FLASH_SECONDS)
	if Settings.reduce_motion:
		return
	# From its left end, so it grows away from the portrait.
	stars.pivot_offset = Vector2(0.0, stars.size.y * 0.5)
	(
		_play
		. tween_property(stars, ^"scale", Vector2.ONE * CHEER_SCALE, CHEER_UP_SECONDS)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	(
		_play
		. tween_property(stars, ^"scale", Vector2.ONE, CHEER_BACK_SECONDS)
		. set_delay(CHEER_UP_SECONDS)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)
