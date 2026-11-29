class_name DestinationGroup
extends VBoxContainer
## The On board panel's passengers going to one planet: a header with the planet's icon,
## its name, a rule and how many on board are going there, then their cards. The VIP group
## has no planet: a gold star and "VIP", and under a VIP's card the stops of their
## tour ([TourStrip]). Under The Boss's card, where they still have the player go
## ([BossGoalRows]). The header
## holds the gap above the group, and each card the gap above itself, so the header opens
## with the group's first card ([method fade_in]) and, as the last card's place folds,
## [method fold_away] folds it with it, gap and all, and the groups below move up smoothly.
## The header takes the pointer, so the panel can tell when it is on it
## ([method is_header_hovered]), and a right click on a planet's header says so
## ([signal header_clicked]); the cards are left alone for serving.

## The group's last card has slid out, so nobody on board is going to [member planet].
signal emptied
## The group has folded away after [method fold_away]. It can be freed.
signal folded
## The player right-clicked the header of the group going to [member planet].
signal header_clicked

## What the VIP group's header says, and its star.
const VIP_TEXT := "VIP"
const STAR := preload("res://shared/icons/star.svg")
const STAR_SIZE := 10.0
## What the header says for passengers going to no planet: the castaway on a hop or a bump
## ([HopQuest], [BumpQuest]). Its icon is then the [HopIcon].
const NOWHERE_TEXT := "Going nowhere"

## The planet its passengers are going to, or null for those going to none.
var planet: Planet:
	set(value):
		planet = value
		if is_node_ready():
			_show_planet()
## Whether it is the VIP group, which has no planet. Set it before it is in the tree.
var vip := false
## What the header says in place of a planet's name, with no icon, as for The Boss, or
## empty. Set it before it is in the tree.
var title := ""
## The goals The Boss's card shows theirs from, under it, or none. Set it before a card
## is added.
var goals: GoalTracker

var _star: TextureRect
var _fold := 1.0
# How many of its cards have slid out and are folding away.
var _folding := 0
# The header's fade, and its place opening or folding.
var _motion: Tween
var _gap: Tween


func _ready() -> void:
	var header := %Header as Control
	header.mouse_entered.connect(_on_header_entered)
	header.gui_input.connect(_on_header_gui_input)
	_show_planet()
	_fit_slot()


func _process(_delta: float) -> void:
	_fit_slot()


## Adds [param card] at the bottom of the group, and frees it once it has left.
func add_card(card: PassengerCard) -> void:
	card.slid_out.connect(_on_card_slid_out)
	card.left.connect(_on_card_left.bind(card))
	%GroupCards.add_child(card)
	if card.passenger and card.passenger.tour:
		var strip := TourStrip.new()
		strip.passenger = card.passenger
		card.slid_out.connect(strip.queue_free)
		add_child(strip)
		strip.fade_in()
	if goals and BossPassenger.is_boss(card.passenger):
		var rows := BossGoalRows.new()
		rows.goals = goals
		card.slid_out.connect(rows.queue_free)
		add_child(rows)


## Whether the pointer is on the header.
func is_header_hovered() -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	var header := %Header as Control
	return hovered != null and (hovered == header or header.is_ancestor_of(hovered))


## Shows [param count] passengers on board going to [member planet].
func show_count(count: int) -> void:
	(%CountLabel as Label).text = str(count)


## Folds the header's place shut and hides the header, until [method fade_in].
func tuck() -> void:
	_kill_motion()
	(%Header as Control).modulate.a = 0.0
	_set_fold(0.0)


## Opens the header's place and fades the header in, in step with the group's first card.
## Under Reduce motion its place is open at once.
func fade_in() -> void:
	_kill_motion()
	var header := %Header as Control
	header.modulate.a = 0.0
	_motion = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_motion.tween_property(header, ^"modulate:a", 1.0, PassengerCard.ENTER_SECONDS)
	if Settings.reduce_motion:
		_set_fold(1.0)
		return
	_set_fold(0.0)
	_gap = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_gap.tween_method(_set_fold, 0.0, 1.0, PassengerCard.FOLD_SECONDS)


## Fades the header out while folding its height away, gap included, then emits
## [signal folded]. Under Reduce motion its place closes at once.
func fold_away() -> void:
	_kill_motion()
	if Settings.reduce_motion:
		_set_fold(0.0)
		folded.emit()
		return
	_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.tween_property(%Header, ^"modulate:a", 0.0, PassengerCard.EXIT_SECONDS)
	_gap = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_gap.tween_method(_set_fold, _fold, 0.0, PassengerCard.FOLD_SECONDS)
	_gap.tween_callback(folded.emit)


func _kill_motion() -> void:
	for tween: Tween in [_motion, _gap]:
		if tween:
			tween.kill()


func _show_planet() -> void:
	(%DestinationPlanetIcon as PlanetIcon).planet = planet
	(%HopIcon as Control).visible = planet == null and not vip and title.is_empty()
	var label := %PlanetLabel as Label
	if vip:
		label.text = VIP_TEXT
		label.add_theme_color_override(&"font_color", Vip.GOLD)
		(%CountLabel as Control).hide()
		if not _star:
			_star = TextureRect.new()
			_star.texture = STAR
			_star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_star.custom_minimum_size = Vector2.ONE * STAR_SIZE
			_star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_star.self_modulate = Vip.GOLD
			_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			(%DestinationPlanetIcon as Control).add_sibling(_star)
	elif not title.is_empty():
		label.text = title
	elif not planet:
		label.text = NOWHERE_TEXT
	elif planet.display_name:
		label.text = planet.display_name
	else:
		label.text = planet.name


func _on_header_entered() -> void:
	if planet:
		Feedback.hover_sound()


func _on_header_gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if not planet or not click or click.button_index != MOUSE_BUTTON_RIGHT:
		return
	# Never on to the map, where a right click sets the bus's course.
	(%Header as Control).accept_event()
	if not click.pressed:
		return
	Feedback.click_sound()
	header_clicked.emit()


func _on_card_slid_out() -> void:
	_folding += 1
	if _folding == %GroupCards.get_child_count():
		emptied.emit()


func _on_card_left(card: PassengerCard) -> void:
	_folding -= 1
	%GroupCards.remove_child(card)
	card.queue_free()


func _set_fold(value: float) -> void:
	_fold = value
	_fit_slot()


# The slot is as tall as the header, times the fold, and the header fills its width.
func _fit_slot() -> void:
	var slot := %HeaderSlot as Control
	var header := %Header as Control
	var needed := header.get_combined_minimum_size()
	header.size = Vector2(slot.size.x, needed.y)
	# Whole pixels, so a header opening as another folds add up to one header throughout.
	var fitted := Vector2(0.0, roundf(needed.y * _fold))
	if slot.custom_minimum_size != fitted:
		slot.custom_minimum_size = fitted
