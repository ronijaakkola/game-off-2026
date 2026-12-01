class_name NoticeStack
extends VBoxContainer
## The notices above the bus bars, centred, the newest on top so a new one never moves
## those already showing. [method push] adds one and returns it, so its owner can listen
## for its action or dismiss it; one that leaves lets those above it glide down into its
## place. A new one goes under any still leaving, so one replacing another, as the
## tutorial's steps do, comes in where it rests and never drops as the old one's gap
## closes. While the stack is hidden, a new notice waits to come in until it shows, and the
## countdowns of those showing stop. [method offer_tow] and [method announce_transmission]
## are the notices with an action of their own, and [method tell] one that shows once
## however often its cause comes up, as [method tell_bus_full] does.

const NOTICE := preload("res://game/solar_system/notice.tscn")
## What a call's notice says under its caller's name.
const CALL_TEXT := "Incoming transmission..."
const BUS_FULL := "The bus is already full!"
## Seconds the bus full notice shows after the last try to board.
const BUS_FULL_SECONDS := 2.5

## Renders the callers' photos on the call notices.
@export var portrait_studio: PortraitStudio

# The notices [method tell] shows, by their text, so another try prolongs one rather than
# adding a second. Each is erased as it leaves the tree.
var _told: Dictionary[String, Notice] = {}


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)


## Adds a notice saying [param text], of [param kind], on top. [param closable] gives it a
## close button, [param seconds] closes it by itself after that long (never when 0), and
## [param action] gives it an action button with that label (none when empty).
func push(
	text: String,
	kind := Notice.Kind.INFO,
	closable := false,
	seconds := 0.0,
	action := "",
) -> Notice:
	var notice := NOTICE.instantiate() as Notice
	notice.setup(kind, text, closable, seconds, action)
	return _add(notice)


# Puts [param notice] on top of those showing and brings it in, or holds it out of sight
# while the stack is hidden.
func _add(notice: Notice) -> Notice:
	add_child(notice)
	move_child(notice, _top_of_showing())
	if is_visible_in_tree():
		notice.enter()
	else:
		notice.postpone()
	return notice


# Where a new notice goes: just above the top one not leaving, so those leaving close
# their gaps above it. The new one, already added at the bottom, counts.
func _top_of_showing() -> int:
	var notices := get_notices()
	return notices.find_custom(func(notice: Notice) -> bool: return not notice.is_leaving())


## The notices showing, top first, leaving ones included until they are gone.
func get_notices() -> Array[Notice]:
	var notices: Array[Notice] = []
	notices.assign(get_children())
	return notices


## The out of fuel notice: a tow for [param fee] credits, by a gold dollar sign, or
## [param payer] in its place, as "Tow (Boss pays)", while someone else pays. It stays
## until its button is pressed.
func offer_tow(fee: int, payer := "") -> Notice:
	var notice := push("You ran out of fuel.", Notice.Kind.ERROR, false, 0.0, "Tow")
	if payer:
		notice.show_action("Tow (%s)" % payer)
	else:
		notice.price_action(fee)
	return notice


## [param caller] calls the bus: their photo and name over "Incoming transmission...", or
## their outline and "Unknown caller" when the player doesn't [param known] them yet, and an
## Answer button, with a decline button beside it when [param declinable]. It stays until
## answered or declined.
func announce_transmission(caller: Transmission, known := true, declinable := false) -> Notice:
	var notice := NOTICE.instantiate() as Notice
	notice.setup(Notice.Kind.CALL, CALL_TEXT, false, 0.0, "Answer")
	notice.show_caller(caller, known, declinable, portrait_studio)
	return _add(notice)


## [param caller] says [param text]: an info notice with their photo and name over the
## line, which types out in their voice as they talk ([method Notice.talk]) and closes by
## itself [param seconds] after they have said it all.
func say(caller: Transmission, text: String, seconds: float) -> Notice:
	var notice := NOTICE.instantiate() as Notice
	notice.setup(Notice.Kind.INFO, text, false, seconds, "")
	notice.show_caller(caller, true, false, portrait_studio)
	notice.talk(caller)
	return _add(notice)


## The player tried to pick someone up with every seat taken: an info notice that closes by
## itself. While one shows, another try starts its time over rather than adding a second.
func tell_bus_full() -> Notice:
	return tell(BUS_FULL, Notice.Kind.INFO, BUS_FULL_SECONDS)


## A notice saying [param text], of [param kind], that closes by itself after
## [param seconds]. While one saying the same shows, its time starts over rather than a
## second coming in.
func tell(text: String, kind: Notice.Kind, seconds: float) -> Notice:
	var told: Notice = _told.get(text)
	if told and not told.is_leaving():
		told.prolong()
		return told
	told = push(text, kind, false, seconds)
	_told[text] = told
	# Gone, it is forgotten, so the dictionary never holds a freed notice.
	told.tree_exited.connect(_forget.bind(text, told))
	return told


func _forget(text: String, told: Notice) -> void:
	if _told.get(text) == told:
		_told.erase(text)


func _on_visibility_changed() -> void:
	for notice: Notice in get_notices():
		notice.hold(not is_visible_in_tree())
