class_name PlaytesterGrid
extends VBoxContainer
## The credits' playtesters: a [PlaytesterCard] for each name, in rows as even as they go
## with at most [constant COLUMNS] each, a shorter row centred under the rest. The names
## show in a new order each time, one that keeps two of a race from standing next to each
## other.
## The cards come up into their places from under the screen's bottom edge one after
## another, left to right and row by row, and drop back out in the opposite order
## ([method cascade]). Each row's portraits stand in a [PlaytesterStudio] of their own.

const CARD := preload("res://ui/credits/playtester_card.tscn")
const STUDIO := preload("res://ui/credits/playtester_studio.tscn")
## Who tested the game.
const NAMES: Array[String] = [
	"Katja",
	"Henna",
	"Simo",
	"Mikko N.",
	"Alicja",
	"Emil",
	"Mikko R.",
	"Valtteri",
	"Jarkko",
	"Juha-Pekka",
	"Veikko",
	"Teemu",
]
## The most cards in a row.
const COLUMNS := 7
## How many orders [method _spread] tries.
const SPREAD_TRIES := 200
## Pixels between two cards in a row.
const CARD_GAP := 36
## Coming in: seconds a card takes, the wait before the first, and how long after the card
## to its left and the row above each starts.
const ENTER_SECONDS := 0.35
const ENTER_DELAY := 0.22
const ENTER_CARD := 0.03
const ENTER_ROW := 0.08
## Dropping out, last card first: the same.
const LEAVE_SECONDS := 0.22
const LEAVE_CARD := 0.02
const LEAVE_ROW := 0.05
## How far under the screen's bottom edge a card's top starts, in pixels, so its tilted
## corners are under it too.
const UNDER := 12.0

# Each row's cards, left to right.
var _rows: Array[Array] = []
var _studios: Array[PlaytesterStudio] = []
var _shown := false


func _ready() -> void:
	show_names(NAMES)


## Shows a card for each of [param names] in place of the ones it has, all out of sight.
func show_names(names: Array[String]) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_rows.clear()
	_studios.clear()
	if names.is_empty():
		return
	var row_count := ceili(names.size() / float(COLUMNS))
	var sizes: Array[int] = []
	for r: int in row_count:
		sizes.append(names.size() / row_count + (1 if r < names.size() % row_count else 0))
	var testers := _spread(Playtester.cast(names), sizes)
	var start := 0
	for count: int in sizes:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override(&"separation", CARD_GAP)
		add_child(row)
		var cards: Array[PlaytesterCard] = []
		for tester: Playtester in testers.slice(start, start + count):
			var card := CARD.instantiate() as PlaytesterCard
			row.add_child(card)
			card.setup(tester)
			card.rise(1.0, 0.0)
			cards.append(card)
		start += count
		var studio := STUDIO.instantiate() as PlaytesterStudio
		add_child(studio)
		studio.shoot(cards)
		studio.set_shown(_shown)
		_rows.append(cards)
		_studios.append(studio)


# [param testers] in a random order for rows of [param sizes], the one of
# [constant SPREAD_TRIES] with the fewest pairs of one race side by side or one over the other.
static func _spread(testers: Array[Playtester], sizes: Array[int]) -> Array[Playtester]:
	var best := testers
	var fewest := -1
	for attempt: int in SPREAD_TRIES:
		var order := testers.duplicate()
		order.shuffle()
		var pairs := 0
		var start := 0
		var above := 0
		for count: int in sizes:
			for i: int in range(start, start + count):
				if i > start and order[i].race == order[i - 1].race:
					pairs += 1
				# A row as long as the one over it stands right under it.
				if count == above and order[i].race == order[i - count].race:
					pairs += 1
			start += count
			above = count
		if fewest < 0 or pairs < fewest:
			best = order
			fewest = pairs
		if pairs == 0:
			break
	return best


## Renders the portraits while [param shown].
func set_shown(shown: bool) -> void:
	_shown = shown
	for studio: PlaytesterStudio in _studios:
		studio.set_shown(shown)


## Puts every card out of sight at once.
func put_away() -> void:
	for cards: Array in _rows:
		for card: PlaytesterCard in cards:
			card.rise(1.0, 0.0)


## Brings the cards in when [param entering], or else drops them out, each from where it
## is, as part of [param motion]. [param floor_y] is the screen's bottom edge, where they
## come from and go to. Returns when the last one ends.
func cascade(motion: Tween, entering: bool, floor_y: float) -> float:
	var end := 0.0
	for r: int in _rows.size():
		var cards: Array = _rows[r]
		for c: int in cards.size():
			var card := cards[c] as PlaytesterCard
			var drop := floor_y - card.global_position.y + UNDER
			var start := ENTER_DELAY + r * ENTER_ROW + c * ENTER_CARD
			if not entering:
				start = (_rows.size() - 1 - r) * LEAVE_ROW + (cards.size() - 1 - c) * LEAVE_CARD
			var seconds := ENTER_SECONDS if entering else LEAVE_SECONDS
			(
				motion
				. tween_method(card.rise.bind(drop), card.away, 0.0 if entering else 1.0, seconds)
				. set_delay(start)
				. set_ease(Tween.EASE_OUT if entering else Tween.EASE_IN)
				. set_trans(Tween.TRANS_EXPO if entering else Tween.TRANS_CUBIC)
			)
			end = maxf(end, start + seconds)
	return end
