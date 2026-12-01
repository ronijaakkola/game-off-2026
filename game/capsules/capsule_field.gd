class_name CapsuleField
extends Node3D
## The capsules adrift in the star system the bus works in ([Capsule]). Once the run proper
## starts, a new one appears every [member min_interval] to [member max_interval] seconds
## while fewer than that system's [member max_capsules] drift, somewhere open: between the
## heat zone and the edge the camera stops at, clear of the planets and away from the bus
## ([CapsulePlace]). The run's first answered call fills them up at once.
## Each drifts for [member lifetime] seconds and is gone uncollected.
## Every capsule looks alike, and what it holds is rolled as the bus collects it: the
## [Castaway] by [method get_castaway_chance], which climbs with every capsule that held
## someone else ([member castaway_misses]) until it is certain, else credits or research
## points, as likely one as another. Research points need research open
## ([method _get_rewards]). Any capsule collected also adds [member fuel_gain] of a full tank,
## and with the Reserve tank fills it, unless it is full or dry ([method _fill_tank]). The
## castaway turns up once in a star
## system ([member castaway_found]), not before the player has answered a passenger's call
## ([member call_answered]) or been taught quests (the quests feature hint,
## [member hints]), and only when they can board and call at once
## ([method _can_rescue]): otherwise the roll is among the rest, and counts as a miss until
## they are found.
## Credits and research points go into the ledger at once, by the star system
## ([constant REWARD_CREDITS], [constant REWARD_RESEARCH]). The castaway comes out of the
## capsule as a figure ([CastawayFigure]) that trails after the bus, and their transmission
## opens by itself with a quest ([method QuestGiver.rescue]): accepted, they board, and
## declined, they drift off, with nothing lost. On a [HopQuest], once the bus rests at its
## spot they hop out of the door as a figure that floats off, with [constant HOPPED_TEXT]
## over the bus; on a [BumpQuest], once a VIP kicks them off, [constant BUMPED_TEXT]. In the
## star system VIPs call in they wait until VIPs do ([member vips]). The debug panel's
## capsules hold what they say, or credits when what they say can't be had, and roll nothing.
## A capsule [method place]d holds still, stays, and pays what it was given, collected even
## before the capsules start, as the [Tutorial]'s.
## Capsules aren't stops: a right click on one sets a point in space where it is, as on
## empty space. None appear while the bus jumps, nor at the headquarters
## ([method StarMap.is_at_headquarters]), and a new system starts with none.

## The bus collected a capsule, whatever it held.
signal collected

## What a capsule of credits and one of research points hold in each star system, in the
## order they open: about half of what a fly past pays.
const REWARD_CREDITS: Array[int] = [50, 115, 230]
const REWARD_RESEARCH: Array[int] = [1, 2, 3]
## How far ahead of the bus the debug panel puts a capsule when no place is open.
const DEBUG_AHEAD := 2.5
## How far apart side by side the debug panel puts capsules ahead of the bus.
const DEBUG_SPACING := 0.8
const DEBUG_GROUP := "Capsules"
## Played as the bus collects a capsule, whatever it holds.
const PICKUP_SOUND := preload("res://game/capsules/pickup.ogg")
const DOLLAR_ICON := preload("res://shared/icons/dollar_sign.svg")
const RESEARCH_ICON := preload("res://shared/icons/flask_conical.svg")
const FUEL_ICON := preload("res://shared/icons/fuel.svg")
const FULL_TANK_TEXT := "Full tank!"
const FUEL_GAIN_TEXT := "+%d%% fuel"
const RESCUED_TEXT := "Someone was inside!"
const RESCUED_ICON := preload("res://shared/icons/user.svg")
const HOPPED_TEXT := "%s jumped out!"
const HOPPED_ICON := preload("res://game/capsules/icons/log_out.svg")
const BUMPED_TEXT := "VIP kicked %s out!"

## Whether new capsules appear. Those adrift stay either way.
@export var enabled := true
## How many capsules drift at once in each star system, in the order they open.
@export var max_capsules: Array[int] = [4, 4, 4]
## Seconds between one capsule appearing and the next, a random value between the two.
@export_range(1.0, 600.0, 1.0) var min_interval := 20.0
@export_range(1.0, 600.0, 1.0) var max_interval := 30.0
## How much of a full tank every capsule collected adds, on top of what it holds.
@export_range(0.0, 1.0, 0.01) var fuel_gain := 0.15
## Seconds a capsule drifts before it is gone uncollected.
@export_range(5.0, 600.0, 1.0) var lifetime := 90.0
## Units a second a capsule drifts: a fraction of the slowest planet.
@export_range(0.0, 2.0, 0.01) var drift_speed := 0.05
## How likely a capsule is to hold the castaway, and how much likelier each capsule that
## held something else makes the next: certain by the seventh.
@export_range(0.0, 1.0, 0.01) var passenger_chance := 0.1
@export_range(0.0, 1.0, 0.01) var pity_step := 0.15
## How likely at least a capsule is to hold the castaway in the first star system: certain,
## since quests are taught late there and leave the castaway little time before the
## promotion.
@export_range(0.0, 1.0, 0.01) var first_system_chance := 1.0
@export var bus: FrameshiftBus
@export var cabin: Cabin
@export var star_map: StarMap
## Decides who a stranded passenger is.
@export var waiting: WaitingPassengers
## Has a stranded passenger call with their quest.
@export var quest_giver: QuestGiver
## Stamps what a capsule held over the bus.
@export var quick_text: BusQuickText
@export var system_jump: SystemJump
## Has the resource bars take a capsule's credits or research points in at once, rather than
## at the next stop as a fare's, and knows whether research is open. Without one it is.
@export var research_lab: ResearchLab
## Has the castaway wait until the player has closed the quests hint, so their rescue quest
## is never the first quest the player meets. Without one they don't wait.
@export var hints: FeatureHints
## Has the castaway wait, in the star system VIPs call in, until they do, since their quest
## there takes a VIP ([BumpQuest]). Without one they don't wait.
@export var vips: VipCalls

## Capsules collected since the castaway was last in one, which make the next likelier to
## hold them. Kept with the run.
var castaway_misses := 0
## Whether the castaway has turned up in the star system the bus works in: they do once in
## each. Kept with the run.
var castaway_found := false
## Whether the player has answered a passenger's call this run, which lets the castaway turn
## up. Until then, the first call to ring fills the star system with capsules. Kept with
## the run.
var call_answered := false

## Where credits and research points go. [method start] sets it too.
var ledger: Ledger
# Which star system the bus works in, counted from 0 in the order they open: capsules pay
# by it.
var _level := 0
var _started := false
# Whether a call has filled the star system with capsules since the run was loaded.
var _filled_for_call := false
var _until_next := 0.0
var _capsules: Array[Capsule] = []
# The castaway out of their capsule, until the player answers them.
var _figure: CastawayFigure
# Made once it is in the tree: a scene stores every member of a node another node exports.
var _rng: RandomNumberGenerator
# A capsule's ping ring makes its own material as the capsule appears, in the middle of
# play. Kept here from the start, so the loading screen draws it first ([MaterialWarmUp])
# and its shader is compiled by then.
var _ping_material: Material


func _ready() -> void:
	if not _rng:
		_rng = RandomNumberGenerator.new()
	_ping_material = PingRing.make_material()
	if quest_giver:
		quest_giver.rescue_answered.connect(_on_rescue_answered)
		quest_giver.quest_added.connect(_on_quest_added)
		quest_giver.call_answered.connect(_on_call_answered)
		quest_giver.call_rang.connect(_on_call_rang)
	DebugPanel.add_button(
		"Credits capsule", _debug_spawn.bind(Capsule.Contents.CREDITS), self, DEBUG_GROUP
	)
	DebugPanel.add_button(
		"Research capsule", _debug_spawn.bind(Capsule.Contents.RESEARCH), self, DEBUG_GROUP
	)
	DebugPanel.add_button(
		"Passenger capsule", _debug_spawn.bind(Capsule.Contents.PASSENGER), self, DEBUG_GROUP
	)
	DebugPanel.add_button("Fill capsules", _debug_fill, self, DEBUG_GROUP)


func _process(delta: float) -> void:
	if not bus or (system_jump and system_jump.is_jumping()):
		return
	var star := _get_system().global_position
	for capsule: Capsule in _capsules.duplicate():
		capsule.light_source = star
		if capsule.is_gone():
			_remove(capsule)
		elif _is_touching(capsule):
			_collect(capsule)
	if not _started or not enabled or _capsules.size() >= _for_level(max_capsules):
		return
	if star_map.is_at_headquarters():
		return
	_until_next -= delta
	if _until_next > 0.0:
		return
	_until_next = _interval()
	var at: Variant = _find_place()
	if at != null:
		spawn(at, Capsule.Contents.UNDECIDED)


## Starts capsules in the star system the bus works in, paying into [param into] by
## [param level], counted from 0 in the order the systems open. Those adrift go.
func start(into: Ledger, level := 0) -> void:
	ledger = into
	_level = level
	castaway_found = false
	clear()
	_started = true
	_until_next = _interval()


## Makes the dice repeatable.
func seed_dice(value: int) -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = value


## The capsules adrift.
func get_capsules() -> Array[Capsule]:
	return _capsules.duplicate()


## Takes every capsule away.
func clear() -> void:
	for capsule: Capsule in _capsules.duplicate():
		_remove(capsule)


## How likely the next capsule collected is to hold the castaway, when they can board: never
## before a capsule has held something else since they were last in one, so the player
## meets a capsule's other rewards first and the castaway feels like luck; then in the
## first star system no less than [member first_system_chance].
func get_castaway_chance() -> float:
	if castaway_misses == 0:
		return 0.0
	var chance := passenger_chance + pity_step * castaway_misses
	if _level == 0:
		chance = maxf(chance, first_system_chance)
	# Within a rounding error of certain is certain: 0.1 + 6 × 0.15 comes out under 1.
	return 1.0 if chance > 0.999 else chance


## Puts a capsule at [param at] on the orbit plane, drifting, holding [param contents]:
## [constant Capsule.Contents.UNDECIDED] rolls as it is collected.
func spawn(at: Vector3, contents: Capsule.Contents) -> Capsule:
	var capsule := Capsule.new()
	capsule.contents = contents
	capsule.seconds_left = lifetime
	var angle := _rng.randf() * TAU
	capsule.velocity = Vector3(cos(angle), 0.0, sin(angle)) * drift_speed
	capsule.pick_tumble(_rng)
	capsule.light_source = _get_system().global_position
	add_child(capsule)
	capsule.global_position = Vector3(at.x, 0.0, at.z)
	_capsules.append(capsule)
	return capsule


## Puts a capsule of [param credits] credits at [param at] on the orbit plane that holds
## still and stays until collected, as the [Tutorial]'s does. It can be collected before
## [method start].
func place(at: Vector3, credits: int) -> Capsule:
	var capsule := spawn(at, Capsule.Contents.CREDITS)
	capsule.velocity = Vector3.ZERO
	capsule.seconds_left = INF
	capsule.credits = credits
	return capsule


func _remove(capsule: Capsule) -> void:
	_capsules.erase(capsule)
	capsule.queue_free()


func _is_touching(capsule: Capsule) -> bool:
	var at := Vector3(bus.global_position.x, 0.0, bus.global_position.z)
	return at.distance_to(capsule.get_flat_position()) < FrameshiftBus.RADIUS + Capsule.RADIUS


# Collects [param capsule]: what it holds goes to the player, and fuel into the tank too.
func _collect(capsule: Capsule) -> void:
	var at := capsule.get_flat_position()
	var contents := _open(capsule)
	_capsules.erase(capsule)
	Audio.play_sfx(PICKUP_SOUND)
	collected.emit()
	var passenger: Passenger
	if contents == Capsule.Contents.PASSENGER:
		passenger = waiting.create_adrift(at)
	if passenger:
		_rescue(passenger, capsule)
	else:
		capsule.pick_up()
		_pay(contents, capsule)
	_fill_tank()


# Pays what [param capsule] holds, [param contents], when it isn't the castaway.
func _pay(contents: Capsule.Contents, capsule: Capsule) -> void:
	if contents == Capsule.Contents.RESEARCH:
		var points := _for_level(REWARD_RESEARCH)
		if ledger:
			ledger.earn_research(points)
		_show_earnings()
		_stamp("+%d research" % points, RESEARCH_ICON, BusQuickText.Kind.GAIN)
	else:
		_pay_credits(capsule)


# A capsule adds [member fuel_gain] of a full tank on top of what it holds, and with the
# Reserve tank fills it: not a full one, where it would show nothing, nor a dry one, which
# still needs its tow.
func _fill_tank() -> void:
	var tank := bus.get_fuel_tank()
	if tank.is_empty() or tank.get_fraction() >= 1.0:
		return
	if bus.get_stats().get_traits().has(BusTraits.Type.RESERVE_TANK):
		tank.fill()
	else:
		tank.refuel(tank.capacity * fuel_gain)
	if not quick_text:
		return
	var text := FUEL_GAIN_TEXT % roundi(fuel_gain * 100.0)
	if tank.get_fraction() >= 1.0:
		text = FULL_TANK_TEXT
	quick_text.add_line(text, FUEL_ICON, BusQuickText.Kind.GAIN)


# The castaway, [param passenger], was in [param capsule]: they come out of it as a figure
# that trails after the bus, and their transmission opens. They board only once the player
# accepts, or at once with nobody to ask.
func _rescue(passenger: Passenger, capsule: Capsule) -> void:
	castaway_misses = 0
	castaway_found = true
	capsule.release(QuestGiver.RESCUE_SECONDS)
	_figure = CastawayFigure.new()
	add_child(_figure)
	_figure.emerge(capsule.global_position, passenger, capsule.light_source, bus)
	_stamp(RESCUED_TEXT, RESCUED_ICON, BusQuickText.Kind.GAIN)
	if quest_giver:
		quest_giver.rescue(passenger)
	else:
		_on_rescue_answered(passenger, cabin.board(passenger))


# The player answered the castaway: on board now when [param accepted], and met from here
# on, or left adrift.
func _on_rescue_answered(_passenger: Passenger, accepted: bool) -> void:
	if accepted:
		waiting.castaway_met = true
	if not is_instance_valid(_figure):
		return
	if accepted:
		_figure.board()
	else:
		_figure.leave()
	_figure = null


# A hop quest under way ends with the castaway hopping out, and a bump with a VIP kicking
# them off, which throws them out of the door as it does anyone kicked.
func _on_quest_added(quest: Quest) -> void:
	if quest is BumpQuest:
		quest.goal.completed.connect(
			_stamp.bind(BUMPED_TEXT % quest.passenger.name, HOPPED_ICON, BusQuickText.Kind.GAIN),
			CONNECT_ONE_SHOT
		)
	elif quest is HopQuest:
		quest.goal.completed.connect(_on_hopped.bind(quest.passenger), CONNECT_ONE_SHOT)


# The bus came to rest at the hop location: the castaway, [param passenger], leaves their
# seat, paying and rating nothing, and hops out of the door as a figure that floats off.
func _on_hopped(passenger: Passenger) -> void:
	if not cabin.leave_behind(passenger):
		return
	var figure := CastawayFigure.new()
	add_child(figure)
	var door := bus.global_transform * FrameshiftBus.DOOR
	var out := -bus.global_basis.x.normalized()
	figure.hop_out(door, out, passenger, _get_system().global_position)
	_stamp(HOPPED_TEXT % passenger.name, HOPPED_ICON, BusQuickText.Kind.GAIN)


# Whether the castaway can turn up now: with a seat free, while they aren't on board, and
# while their transmission could open at once, so with no call, offer, transmission or
# castaway's quest in the way.
func _can_rescue() -> bool:
	if not cabin.has_free_seat() or _is_castaway_aboard():
		return false
	return not quest_giver or quest_giver.can_rescue()


# What [param capsule] turns out to hold: rolled now unless the debug panel set it, and never
# the castaway when they can't board, nor a reward that can't be had now. A debug capsule of
# one of those then holds credits.
func _open(capsule: Capsule) -> Capsule.Contents:
	var contents := capsule.contents
	if contents == Capsule.Contents.UNDECIDED:
		var can_rescue := _can_rescue() and not castaway_found and _has_taught_quests()
		return _roll(can_rescue and _can_be_bumped())
	if contents == Capsule.Contents.PASSENGER:
		return contents if _can_rescue() else Capsule.Contents.CREDITS
	return contents if contents in _get_rewards() else Capsule.Contents.CREDITS


# The castaway by [method get_castaway_chance] when [param can_rescue], else one of
# [method _get_rewards], which counts as a miss while they are still to be found here.
func _roll(can_rescue: bool) -> Capsule.Contents:
	if can_rescue and _rng.randf() < get_castaway_chance():
		return Capsule.Contents.PASSENGER
	if not castaway_found:
		castaway_misses += 1
	var rewards := _get_rewards()
	return rewards[_rng.randi_range(0, rewards.size() - 1)]


# What a capsule without the castaway can hold now: credits, and research points once
# research is open, so the player earns none before they can see them.
func _get_rewards() -> Array[Capsule.Contents]:
	var rewards: Array[Capsule.Contents] = [Capsule.Contents.CREDITS]
	if not research_lab or research_lab.get_research().is_opened():
		rewards.append(Capsule.Contents.RESEARCH)
	return rewards


func _pay_credits(capsule: Capsule) -> void:
	var credits := capsule.credits if capsule.credits > 0 else _for_level(REWARD_CREDITS)
	if ledger:
		ledger.earn(credits)
	_show_earnings()
	_stamp("+%d" % credits, DOLLAR_ICON, BusQuickText.Kind.GAIN)


# The resource bars count what was just earned into their totals now, wherever the bus is.
func _show_earnings() -> void:
	if research_lab:
		research_lab.commit()


# Whether a VIP can come to bump the castaway, in the star system where that is their quest:
# once VIPs call there. Not once the systems are joined, where none does.
func _can_be_bumped() -> bool:
	return _level != VipCalls.LEVEL or not vips or vips.is_unlocked()


func _has_taught_quests() -> bool:
	return call_answered or not hints or hints.has_taught(&"quests")


# The player answered a passenger's call: the castaway can turn up from now on.
func _on_call_answered() -> void:
	call_answered = true


# A passenger's call rings: the run's first fills the star system with capsules, so once
# the player answers, the castaway is likely on the way.
func _on_call_rang() -> void:
	if call_answered or _filled_for_call or not _started or not enabled or not bus:
		return
	_filled_for_call = true
	for i: int in _for_level(max_capsules) - _capsules.size():
		var at: Variant = _find_place()
		if at != null:
			spawn(at, Capsule.Contents.UNDECIDED)


func _is_castaway_aboard() -> bool:
	return cabin.get_passengers().any(Castaway.is_castaway)


func _stamp(text: String, icon: Texture2D, kind: BusQuickText.Kind) -> void:
	if quick_text:
		quick_text.show_text(text, icon, kind)


func _for_level(by_level: Array[int]) -> int:
	return by_level[mini(_level, by_level.size() - 1)]


# Somewhere open in the bus's star system for a new capsule, or null when no try finds one.
func _find_place() -> Variant:
	return CapsulePlace.find(_get_system(), bus.global_position, _rng)


# The star system the bus works in, or once they are joined, the one nearest it.
func _get_system() -> StarSystem:
	if star_map.is_joined():
		return star_map.get_nearest_system(bus.global_position)
	return star_map.get_current()


func _interval() -> float:
	return _rng.randf_range(min_interval, maxf(min_interval, max_interval))


# A capsule holding [param contents] somewhere open, as one appearing by itself would be,
# or just ahead of the bus when no place is open. It may go past [member max_capsules].
func _debug_spawn(contents: Capsule.Contents) -> void:
	if not bus or not star_map:
		return
	_started = true
	spawn(_debug_place(0), contents)


# As many capsules as the star system can have adrift, rolled as they are collected, as
# ones appearing by themselves would be.
func _debug_fill() -> void:
	if not bus or not star_map:
		return
	_started = true
	for i: int in _for_level(max_capsules) - _capsules.size():
		spawn(_debug_place(i), Capsule.Contents.UNDECIDED)


# Somewhere open, or ahead of the bus when no place is open, the [param index]th a little
# further to the side so they don't overlap.
func _debug_place(index: int) -> Vector3:
	var at: Variant = _find_place()
	if at != null:
		return at
	var ahead := -bus.global_basis.z
	ahead = Vector3(ahead.x, 0.0, ahead.z).normalized()
	if ahead == Vector3.ZERO:
		ahead = Vector3.FORWARD
	var side := ahead.cross(Vector3.UP) * DEBUG_SPACING * index
	return bus.global_position + ahead * DEBUG_AHEAD + side
