extends MenuScreen
## The credits screen: the people who made the game, each a card with their portrait
## ([CreatorCard]), and under them the people who tested it ([PlaytesterGrid]). The main menu
## opens it over itself ([MenuScreen]). The Playtesters button at the bottom scrolls the
## team up off the top and rides up under the title, where it turns into Team, and the
## playtesters' cards follow it up from under the bottom edge; Team reverses it. A change
## started midway turns everything round from where it is. Under Reduce motion the two
## cross-fade in place. The portraits stand in studios that render only while they show.

const CHEVRON_DOWN := preload("res://ui/icons/chevron_down.svg")
const CHEVRON_UP := preload("res://ui/icons/chevron_up.svg")
## Seconds the team and the button take to scroll.
const SCROLL_SECONDS := 0.4
## Seconds the scroll back down waits, so the playtesters' cards drop out of its way first.
const SCROLL_BACK_WAIT := 0.18
## How far through its scroll the team has faded out.
const TEAM_GONE := 0.6
## Pixels between the button and the screen's bottom edge while the team shows.
const BUTTON_MARGIN := 24.0

var _playtesters_open := false
# How far the screen has scrolled, from 0 at the team to 1 at the playtesters.
var _scroll := 0.0
var _scrolling: Tween


func _ready() -> void:
	super._ready()
	var cards: Array[CreatorCard] = []
	for card: CreatorCard in %Cards.get_children():
		cards.append(card)
	(%Studio as CreatorStudio).shoot(cards)
	(%PlaytestersButton as Button).pressed.connect(_on_playtesters_button_pressed)
	resized.connect(_lay_out)
	(%Column as Control).item_rect_changed.connect(_lay_out)
	visibility_changed.connect(_on_shown_changed)
	_lay_out.call_deferred()
	_render_what_shows()


# The team's cards or the playtesters, whichever shows, between the header and the button.
func _items() -> Array[Control]:
	var items: Array[Control] = [%Header]
	if _playtesters_open:
		items.append_array([%PlaytestersButton, %Heading, %Grid])
	else:
		for card: Control in %Cards.get_children():
			items.append(card)
		items.append(%PlaytestersButton)
	return items


func _on_playtesters_button_pressed() -> void:
	_playtesters_open = not _playtesters_open
	_render_what_shows()
	if _scrolling:
		_scrolling.kill()
	_scrolling = create_tween().set_parallel()
	var to := 1.0 if _playtesters_open else 0.0
	(
		_scrolling
		. tween_method(_scroll_to, _scroll, to, SCROLL_SECONDS)
		. set_delay(0.0 if _playtesters_open else SCROLL_BACK_WAIT)
		. set_ease(Tween.EASE_IN_OUT)
		. set_trans(Tween.TRANS_CUBIC)
	)
	var done := (%Grid as PlaytesterGrid).cascade(_scrolling, _playtesters_open, size.y)
	_scrolling.tween_callback(_render_what_shows).set_delay(
		maxf(done, SCROLL_BACK_WAIT + SCROLL_SECONDS)
	)


# Each showing starts at the team.
func _on_shown_changed() -> void:
	if not is_visible_in_tree():
		if _scrolling:
			_scrolling.kill()
		_playtesters_open = false
		(%Grid as PlaytesterGrid).put_away()
		# Back from the playtesters fades these out, and only puts them back once the menu's
		# rows have returned, which opening the screen again before then would skip.
		settle([%Heading, %Grid])
		_scroll_to(0.0)
	_render_what_shows()


# The team's portraits render while any of the team shows, and the playtesters' while any of
# them does: both while the screen scrolls from one to the other.
func _render_what_shows() -> void:
	var shown := is_visible_in_tree()
	(%Studio as CreatorStudio).set_shown(shown and (_scroll < 1.0 or not _playtesters_open))
	(%Grid as PlaytesterGrid).set_shown(shown and (_scroll > 0.0 or _playtesters_open))


# Puts the playtesters' part under the header, across the screen.
func _lay_out() -> void:
	var header := %Header as Control
	var lower := %Lower as Control
	var lift := %Lift as Control
	(%LiftSlot as Control).custom_minimum_size.y = lift.get_combined_minimum_size().y
	lower.position = Vector2(0.0, header.global_position.y + header.size.y - global_position.y)
	lower.size = Vector2(size.x, 0.0)
	_scroll_to(_scroll)


# Shows the screen [param scroll] of the way from the team (0) to the playtesters (1): the
# team that far up and faded, the button and the heading under it that far up from the
# bottom edge. Under Reduce motion nothing moves: the team fades, and the button fades out
# at the bottom and in at the top.
func _scroll_to(scroll: float) -> void:
	_scroll = scroll
	var still := Settings.reduce_motion
	var header := %Header as Control
	var column := %Column as VBoxContainer
	var team := %Cards as Control
	var rest := header.position.y + header.size.y + column.get_theme_constant(&"separation")
	var off_top := column.global_position.y + rest + team.size.y - global_position.y
	team.position.y = rest - (0.0 if still else scroll * off_top)
	team.modulate.a = 1.0 - (scroll if still else smoothstep(0.0, TEAM_GONE, scroll))
	# Unseen, the photos take no clicks and make no sounds.
	team.mouse_behavior_recursive = (
		Control.MOUSE_BEHAVIOR_INHERITED if scroll == 0.0 else Control.MOUSE_BEHAVIOR_DISABLED
	)
	var at_top := scroll >= 0.5 if still else _playtesters_open
	var button := %PlaytestersButton as Button
	button.text = "Team" if at_top else "Playtesters"
	button.icon = CHEVRON_UP if at_top else CHEVRON_DOWN
	var lift := %Lift as Control
	var slot := %LiftSlot as Control
	var bottom := size.y - BUTTON_MARGIN - button.size.y
	var travel := bottom - (slot.global_position.y - global_position.y)
	var down := (0.0 if at_top else 1.0) if still else 1.0 - scroll
	lift.position = Vector2(0.0, down * travel)
	lift.size = Vector2(slot.size.x, 0.0)
	lift.modulate.a = absf(1.0 - 2.0 * scroll) if still else 1.0
	(%Heading as Control).self_modulate.a = scroll
