class_name PassengerPanel
extends MarginContainer
## The On board panel in the top left corner: how many seats are taken, then a card for each
## passenger in [member cabin], grouped by where they are going ([DestinationGroup]), a VIP
## on a tour in a group of their own on top, as The Boss is, with where they still have the
## player go under their card ([member goals]). The
## groups run in the order their planet first came up among those on board, and each
## group's cards in the order they boarded. A passenger who boards slides in from the left
## at the bottom of their group, or of a new group at the bottom. When the bus stops at
## their destination, each card going there shows the stars its passenger rates the ride;
## once the passenger gets off and the rating has shown for a moment, the card slides back
## out to the left, while the cards below move up to fill the gap, and a group whose last
## card has slid out folds away with that card's place. A card's serve button, held down,
## serves that passenger's request through the cabin ([method Cabin.hold_serve]), and its
## kick button kicks them off the bus, so their card slides out at once, or near their
## destination drops them off there ([member express]), so it rates the ride. A passenger who
## changes their mind mid-ride
## ([signal Passenger.rerouted]) moves to the group for where they now go: their card slides
## out of the old group, then slides back in at the bottom of the new one, its place there
## opening as the old one folds. While
## [member arrivals_held], as in the tutorial while the panel itself comes in, a passenger
## who boards slides in only once it is let go. Without [member kicks_allowed], which
## follows the bus's Airlock, no card offers a kick. The Boss's card offers it too, until
## the player presses it: they stay on, the button goes for good ([member boss_kickable],
## [method PassengerCard.refuse_kick]), and [signal boss_kick_refused] says so.
## The pointer on a group's header points out the planet its passengers are going to, and a
## right click on it glides the camera onto that planet ([method CameraRig.glide_to]).

## The pointer came onto the header of the group going to [param planet], or left it, with
## null. [param color] is the race colour of the group's top passenger.
signal destination_previewed(planet: Planet, color: Color)
## The player tried to kick The Boss off, who stays on.
signal boss_kick_refused

const CARD := preload("res://game/passengers/passenger_card.tscn")
const GROUP := preload("res://game/passengers/destination_group.tscn")
## What the VIP group and The Boss's go by among the groups, which have no planet.
const VIP_KEY := &"vip"
const BOSS_KEY := &"boss"
## Pixels between the board's edge and a card's options, which sit outside it.
const OPTIONS_GAP := 6.0
## What the quick text over the bus says when someone getting off rates the ride five stars.
const FIVE_STARS := "Five stars!"
const FIVE_STARS_ICON := preload("res://shared/icons/star.svg")

## The quick text over the bus, which stamps "Five stars!" as each card's fifth star
## fills.
@export var quick_text: BusQuickText
## The camera a click on a group's header glides onto its planet. Without one, the click
## does nothing.
@export var rig: CameraRig
## The goals The Boss's are among, shown under their card. Without one, nothing shows there.
@export var goals: GoalTracker
## Says who can be dropped off near their destination, whose card then offers it, Airlock
## or not. None, and nobody can.
@export var express: ExpressService
## The cabin whose passengers it shows. The cards for those already on board show at
## once, without sliding in.
@export var cabin: Cabin:
	set(value):
		if cabin:
			cabin.boarded.disconnect(_on_boarded)
			cabin.getting_off.disconnect(_on_getting_off)
			cabin.delivered.disconnect(_on_delivered)
			cabin.kicked.disconnect(_on_kicked)
			cabin.left_behind.disconnect(_on_gone)
		cabin = value
		if cabin:
			cabin.boarded.connect(_on_boarded)
			cabin.getting_off.connect(_on_getting_off)
			cabin.delivered.connect(_on_delivered)
			cabin.kicked.connect(_on_kicked)
			cabin.left_behind.connect(_on_gone)
		if is_node_ready():
			_show_all()

## Where the cards' portraits are rendered. Without one, their photos stay empty.
var portrait_studio: PortraitStudio

## Whether those who board wait to slide in. Letting go slides them in.
var arrivals_held := false:
	set(value):
		arrivals_held = value
		if value:
			return
		var held := _held.duplicate()
		_held.clear()
		for passenger: Passenger in held:
			_on_boarded(passenger)

## The bus's traits: the cards offer the kick while it has an Airlock
## ([constant BusTraits.Type.AIRLOCK]), as [member kicks_allowed] follows.
var traits: BusTraits:
	set(value):
		if traits:
			traits.changed.disconnect(_on_trait_changed)
		traits = value
		if traits:
			traits.changed.connect(_on_trait_changed)
		kicks_allowed = traits != null and traits.has(BusTraits.Type.AIRLOCK)

## Whether the cards offer to kick their passenger off.
var kicks_allowed := false:
	set(value):
		kicks_allowed = value
		for passenger: Passenger in _cards:
			_cards[passenger].kickable = _is_kickable(passenger)

## Whether The Boss's card offers the kick too: until the player has tried it.
var boss_kickable := true

var _cards: Dictionary[Passenger, PassengerCard] = {}
# By where they are going: a planet, null for nowhere, or one of the keys below.
var _groups: Dictionary[Variant, DestinationGroup] = {}
var _seats_shown := Vector2i(-1, -1)
# Who boarded while arrivals were held, in order.
var _held: Array[Passenger] = []
# The planet last sent in destination_previewed.
var _previewed: Planet


func _ready() -> void:
	_show_all()


func _process(_delta: float) -> void:
	# An empty list would still leave its gap under the header.
	(%Cards as Control).visible = (%Cards as Control).get_child_count() > 0
	_preview()
	if not cabin:
		return
	var shown := Vector2i(Seating.count(cabin.get_passengers(), cabin.seats), cabin.seats)
	if shown != _seats_shown:
		_seats_shown = shown
		(%SeatLabel as Label).text = "%d/%d" % [shown.x, shown.y]
	for passenger: Passenger in _cards:
		var card: PassengerCard = _cards[passenger]
		card.docked = cabin.docked and not cabin.parking
		card.comfort = cabin.get_comfort(passenger)
		var dropping := express != null and express.can_drop(passenger)
		card.drop_off_at = _place_name(passenger.destination) if dropping else ""
		card.kickable = dropping or _is_kickable(passenger)


# Tells the parent when the planet whose group's header the pointer is on changes. A group
# going to no planet, or folding away, points out nothing.
func _preview() -> void:
	var pointed: Planet = null
	for group: DestinationGroup in _groups.values():
		if group.planet and group.is_header_hovered():
			pointed = group.planet
	if pointed != _previewed:
		_previewed = pointed
		destination_previewed.emit(pointed, _get_lead_color(pointed))


# The race colour of the top passenger going to [param planet]: the first among the cards,
# which run in the order the group shows them, or white with nobody.
func _get_lead_color(planet: Planet) -> Color:
	for passenger: Passenger in _cards:
		if is_same(_get_key(passenger), planet):
			return Race.SKIN_COLORS[passenger.race]
	return Color.WHITE


func _show_all() -> void:
	for group: Node in %Cards.get_children():
		group.queue_free()
	for passenger: Passenger in _cards:
		_forget(passenger)
	_cards.clear()
	_groups.clear()
	if cabin:
		for passenger: Passenger in cabin.get_passengers():
			_add_card(passenger)
	_show_counts()


## [param passenger]'s card, or null.
func get_card(passenger: Passenger) -> PassengerCard:
	return _cards.get(passenger)


func _on_boarded(passenger: Passenger) -> void:
	if arrivals_held:
		_held.append(passenger)
		return
	var new_group := not _groups.has(_get_key(passenger))
	_add_card(passenger).slide_in()
	if new_group:
		_groups[_get_key(passenger)].fade_in()
	_show_counts()


func _add_card(passenger: Passenger) -> PassengerCard:
	var card := CARD.instantiate() as PassengerCard
	card.portrait_studio = portrait_studio
	var board := $Board as Control
	card.options_gap = board.get_theme_stylebox(&"panel").content_margin_right + OPTIONS_GAP
	card.passenger = passenger
	card.kickable = _is_kickable(passenger)
	card.serve_held.connect(func(held: bool) -> void: cabin.hold_serve(passenger, held))
	# PROTOTYPE: a serve minigame's move serves that much more of their open request.
	card.serve_fed.connect(_on_serve_fed.bind(passenger))
	card.kick_pressed.connect(_on_kick_pressed.bind(passenger))
	card.cheered.connect(_on_card_cheered.bind(card))
	var on_rerouted := _on_rerouted.bind(passenger)
	if not passenger.rerouted.is_connected(on_rerouted):
		passenger.rerouted.connect(on_rerouted)
	_cards[passenger] = card
	_group_for(_get_key(passenger)).add_card(card)
	return card


# Which group [param passenger]'s card is in: their destination's, null for the castaway
# on a hop, who is going to no planet, or the VIP group's or The Boss's key, which have no
# planet either.
func _get_key(passenger: Passenger) -> Variant:
	if BossPassenger.is_boss(passenger):
		return BOSS_KEY
	return VIP_KEY if passenger.tour else passenger.destination


# The group [param key] names, made at the bottom if there is none yet, or for the VIP
# group and The Boss's, on top.
func _group_for(key: Variant) -> DestinationGroup:
	var group: DestinationGroup = _groups.get(key)
	if group:
		return group
	group = GROUP.instantiate() as DestinationGroup
	group.planet = key if key is Planet else null
	group.vip = key is StringName and key == VIP_KEY
	if key is StringName and key == BOSS_KEY:
		group.title = BossPassenger.NAME
		group.goals = goals
	group.emptied.connect(_on_group_emptied.bind(group))
	group.header_clicked.connect(_on_header_clicked.bind(group))
	group.folded.connect(group.queue_free)
	_groups[key] = group
	%Cards.add_child(group)
	if key is StringName:
		%Cards.move_child(group, 0)
	return group


# Not while the camera is locked, as through the map's zoom out, or follows an open planet
# or the bus.
func _on_header_clicked(group: DestinationGroup) -> void:
	if group.planet and rig and not rig.locked and not rig.is_focused():
		rig.glide_to(group.planet.get_body())


func _on_group_emptied(group: DestinationGroup) -> void:
	# Not by find_key(): it gives null for a group already dropped, and null is the key of
	# those going to no planet.
	for key: Variant in _groups:
		if _groups[key] == group:
			_groups.erase(key)
			break
	group.fold_away()


# With [param keep_emptied], a group nobody is going to keeps its last count: it is about
# to fold away.
func _show_counts(keep_emptied := false) -> void:
	for key: Variant in _groups:
		var count := 0
		for passenger: Passenger in _cards:
			if is_same(_get_key(passenger), key):
				count += 1
		if count > 0 or not keep_emptied:
			_groups[key].show_count(count)


func _on_getting_off(passenger: Passenger) -> void:
	var card: PassengerCard = _cards.get(passenger)
	if card:
		card.show_rating(passenger.get_rating())


# A card's last star has filled on five: a stamp over the bus too, where the player looks
# as it docks, one for each, and the passenger sounds happy as theirs lands.
func _on_card_cheered(card: PassengerCard) -> void:
	var wait := 0.0
	if quick_text:
		wait = quick_text.stamp(FIVE_STARS, FIVE_STARS_ICON, BusQuickText.Kind.REMARK)
	card.speak(Voice.Stinger.HAPPY, wait)


func _on_delivered(passenger: Passenger, _payout: int) -> void:
	_held.erase(passenger)
	var card: PassengerCard = _cards.get(passenger)
	if card:
		_cards.erase(passenger)
		_forget(passenger)
		# Does nothing when getting_off already showed it, as at every stop. It covers a card
		# that missed getting_off, such as one made after the stop began; the rating can't
		# have changed, since happiness stops when a passenger leaves their seat.
		card.show_rating(passenger.get_rating())
		card.leave()
		_show_counts()


func _on_trait_changed(type: BusTraits.Type) -> void:
	if type == BusTraits.Type.AIRLOCK:
		kicks_allowed = traits.has(type)


func _is_kickable(passenger: Passenger) -> bool:
	return kicks_allowed and (boss_kickable or not BossPassenger.is_boss(passenger))


# Near their destination with the Express service, the option drops them off; else it kicks.
func _on_kick_pressed(passenger: Passenger) -> void:
	if express and express.drop(passenger):
		return
	if BossPassenger.is_boss(passenger):
		if _is_kickable(passenger):
			boss_kickable = false
			_cards[passenger].refuse_kick()
			boss_kick_refused.emit()
	elif _is_kickable(passenger):
		cabin.kick(passenger)


func _place_name(planet: Planet) -> String:
	return planet.display_name if planet.display_name else String(planet.name)


func _on_kicked(passenger: Passenger, _made_room: bool) -> void:
	_on_gone(passenger)


func _on_gone(passenger: Passenger) -> void:
	_held.erase(passenger)
	var card: PassengerCard = _cards.get(passenger)
	if card:
		_cards.erase(passenger)
		_forget(passenger)
		card.leave()
		_show_counts()


# [param passenger] goes somewhere else now: their card leaves its group and, once it has
# slid out, a new one slides in at the bottom of the group for where they go, so the new
# place opens as the old one folds.
func _on_rerouted(passenger: Passenger) -> void:
	var old: PassengerCard = _cards.get(passenger)
	# A VIP stays in their own group from one stop of their tour to the next.
	if not old or passenger.tour:
		return
	_cards.erase(passenger)
	var new_group := not _groups.has(passenger.destination)
	var card := _add_card(passenger)
	card.tuck()
	if new_group:
		_groups[passenger.destination].tuck()
	old.slid_out.connect(_on_reroute_slid_out.bind(passenger, card, new_group))
	old.leave()
	_show_counts(true)


# Unless [param card] stopped being [param passenger]'s meanwhile, as when they were kicked.
func _on_reroute_slid_out(passenger: Passenger, card: PassengerCard, new_group: bool) -> void:
	if _cards.get(passenger) != card:
		return
	card.slide_in()
	if new_group and _groups.has(passenger.destination):
		_groups[passenger.destination].fade_in()


# Stops following [param passenger] once they have no card here.
func _forget(passenger: Passenger) -> void:
	var on_rerouted := _on_rerouted.bind(passenger)
	if passenger.rerouted.is_connected(on_rerouted):
		passenger.rerouted.disconnect(on_rerouted)


# PROTOTYPE: the player's move in a serve minigame served amount more of passenger's open
# request, as a fraction of all of it.
func _on_serve_fed(amount: float, passenger: Passenger) -> void:
	if passenger in cabin.get_passengers():
		passenger.feed(amount, cabin.portion)
