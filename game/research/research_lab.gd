class_name ResearchLab
extends Node
## Where the player researches upgrades: it keeps the [Research] for the bus and every research
## tree, opens the research screen ([ResearchScreen]) on all of them, and researches an upgrade the
## player holds there when the player can pay for it, taking its credits and research points off
## first. Which planets open the screen is the dock panel's to ask ([method can_research_at]):
## those with a lab ([member Planet.has_lab]), and with the Remote terminal every one. With the
## Research grant the screen trades research points and credits both ways ([method buy_point],
## [method sell_point]).
## It adds the debug panel's Resources card, whose buttons give credits and
## research points for testing, and Research, which opens the screen from anywhere, researches
## every upgrade free and takes them all back out. The first time the screen opens in a scene
## with nothing researched, the player is given [member first_gift]'s credits and research
## points, shown as gains, to spend on any upgrade. A run continued with nothing researched
## is given them again, as the save holds what it had from before. So the first visit always
## has something to research,
## the screen opening with nothing researched and nothing the player can pay for even then
## quietly raises their credits to the cheapest upgrade's. It
## remembers which upgrades the player could pay for when they last closed the screen, so the dock
## panel nudges only when that has changed ([method has_unseen_upgrade]).

## The player researched [param upgrade] and paid for it ([method research]).
signal bought(upgrade: Upgrade)

## The credits the debug panel's Add credits button gives.
const DEBUG_CREDITS := 1000
## The research points the debug panel's Add research button gives.
const DEBUG_RESEARCH := 100
## The debug panel's group for the research buttons, the mechanic's ([MechanicCall]) too.
const DEBUG_GROUP := "Research"
## The debug panel's group for the buttons that give credits and research points.
const DEBUG_RESOURCES_GROUP := "Resources"
## The debug panel's button that opens the screen from anywhere.
const DEBUG_OPEN_TEXT := "Research"
## The debug panel's button that researches every upgrade for free.
const DEBUG_ALL_TEXT := "Research all"
## The debug panel's button that takes every upgrade back out.
const DEBUG_RESET_TEXT := "Reset upgrades"
## The credits a research point trades for with the Research grant, buying or selling.
const POINT_PRICE := 200
## The success sound for an upgrade researched in each stage, the first stage's first. A
## tree's last upgrade has the biggest instead.
const STAGE_SOUNDS: Array[SuccessSound.Step] = [
	SuccessSound.Step.ONE, SuccessSound.Step.TWO, SuccessSound.Step.THREE
]

## The bus whose stats upgrades change.
@export var bus: FrameshiftBus
## The HUD's bar, which shows the credits and research points while the screen is shut.
@export var resource_bar: ResourceBar
## The full-screen modal with every tree.
@export var research_screen: ResearchScreen
## Every research tree, in the order the screen shows them.
@export var trees: Array[ResearchTree] = []
## The upgrade whose credits and research points the player is given as the screen first
## opens with nothing researched, so they can pay for it: Door chime, which the research guide
## points at.
@export var first_gift: Upgrade

## The player's credits and research points, which pay for upgrades. The parent sets it.
var ledger: Ledger:
	set(value):
		ledger = value
		if research_screen:
			research_screen.ledger = value

## How many more passengers the player delivers before the mechanic's call opens the next
## stage in this system, 0 once it is due, or -1 where no stage here waits on his call; and
## the stage the next level brings once a promotion has opened it, or -1. The research screen
## says so over those stages. The mechanic sets them.
var shipment_deliveries := -1:
	set(value):
		shipment_deliveries = value
		if research_screen:
			research_screen.shipment_deliveries = value
var next_level_stage := -1:
	set(value):
		next_level_stage = value
		if research_screen:
			research_screen.next_level_stage = value

var _research: Research
# The upgrades the player could pay for when they last closed the screen.
var _seen: Array[Upgrade] = []
# Whether the player has been given [member first_gift]'s credits in this scene.
var _gift_given := false


func _ready() -> void:
	_research = Research.new(bus.get_stats())
	research_screen.research = _research
	research_screen.upgrade_held.connect(research)
	research_screen.closed.connect(resource_bar.show)
	research_screen.closed.connect(_remember_seen)
	research_screen.buy_point_pressed.connect(buy_point)
	research_screen.sell_point_pressed.connect(sell_point)
	research_screen.point_price = POINT_PRICE
	bus.get_stats().get_traits().changed.connect(_on_trait_changed)
	DebugPanel.add_button(DEBUG_OPEN_TEXT, open_screen, self, DEBUG_GROUP)
	DebugPanel.add_button(DEBUG_ALL_TEXT, _debug_research_all, self, DEBUG_GROUP)
	DebugPanel.add_button(DEBUG_RESET_TEXT, _debug_reset_upgrades, self, DEBUG_GROUP)
	var credits_text := "Add %d credits" % DEBUG_CREDITS
	DebugPanel.add_button(credits_text, _debug_add_credits, self, DEBUG_RESOURCES_GROUP)
	var research_text := "Add %d research" % DEBUG_RESEARCH
	DebugPanel.add_button(research_text, _debug_add_research, self, DEBUG_RESOURCES_GROUP)


## Which upgrades are researched, and whether research and which stages are open.
func get_research() -> Research:
	return _research


## The credits the player has to pay with.
func get_credits() -> int:
	return ledger.credits


## The research points the player has to pay with.
func get_points() -> int:
	return ledger.get_research()


## Whether the player can pay for an upgrade they couldn't pay for when they last closed
## the screen. The same ones still waiting don't count again, nor fewer of them.
func has_unseen_upgrade() -> bool:
	for upgrade: Upgrade in _get_available():
		if upgrade not in _seen:
			return true
	return false


# Every upgrade, in any tree, the player could research now and can pay for.
func _get_available() -> Array[Upgrade]:
	var available: Array[Upgrade] = []
	if not ledger:
		return available
	var credits := get_credits()
	var points := get_points()
	for tree: ResearchTree in trees:
		for upgrade: Upgrade in tree.upgrades:
			if _research.get_state(upgrade, credits, points) == Research.State.AVAILABLE:
				available.append(upgrade)
	return available


func _remember_seen() -> void:
	_seen = _get_available()


## Whether the player can research while the bus is at [param planet]: it has a lab, or the
## bus has the Remote terminal.
func can_research_at(planet: Planet) -> bool:
	return planet.has_lab or _has(BusTraits.Type.REMOTE_TERMINAL)


## Opens the research screen on every tree, pausing the game.
func open_screen() -> void:
	_give_first()
	_afford_first()
	research_screen.grant_shown = _has(BusTraits.Type.RESEARCH_GRANT)
	research_screen.open(trees)
	# The screen's header has the bar of its own; the HUD's would peek out above the sheet.
	resource_bar.hide()


# With nothing researched yet, the first opening gives the player first_gift's credits and
# research points, counted into the screen's bar as a fare is.
func _give_first() -> void:
	if not ledger or not first_gift or _gift_given or _research.has_researched_any():
		return
	_gift_given = true
	ledger.give(first_gift.credits)
	ledger.earn_research(first_gift.points)
	commit()


# With nothing researched yet and nothing the player can pay for, their credits become the
# cheapest upgrade's among those they have the research points for, with no gain shown.
func _afford_first() -> void:
	if not ledger or _research.has_researched_any() or not _get_available().is_empty():
		return
	var cheapest: Upgrade = null
	for tree: ResearchTree in trees:
		for upgrade: Upgrade in tree.upgrades:
			var state := _research.get_state(upgrade, upgrade.credits, get_points())
			if state != Research.State.AVAILABLE:
				continue
			if not cheapest or upgrade.credits < cheapest.credits:
				cheapest = upgrade
	if cheapest:
		ledger.credits = cheapest.credits


## Shows the credits and ratings earned since the last commit in both resource bars, the
## HUD's and the screen's, so the two always show the same totals: each holds earnings
## back until its own commit.
func commit() -> void:
	resource_bar.commit()
	research_screen.commit()


## Researches [param upgrade] when it is available, paying its cost. Otherwise it does
## nothing.
func research(upgrade: Upgrade) -> void:
	if _research.get_state(upgrade, get_credits(), get_points()) != Research.State.AVAILABLE:
		return
	if upgrade.credits > 0:
		ledger.spend(upgrade.credits)
	if upgrade.points > 0:
		ledger.spend_research(upgrade.points)
	_research.research(upgrade)
	SuccessSound.play(_success_of(upgrade), true)
	bought.emit(upgrade)


# A tree's last upgrade is the one on its bottom row, which each path through it leads to.
func _success_of(upgrade: Upgrade) -> SuccessSound.Step:
	var no_lower := func(other: Upgrade) -> bool: return other.tier <= upgrade.tier
	for tree: ResearchTree in trees:
		if upgrade in tree.upgrades and tree.upgrades.all(no_lower):
			return SuccessSound.Step.FOUR
	return STAGE_SOUNDS[Research.get_stage(upgrade)]


## Sells the player a research point for [constant POINT_PRICE] credits, with the Research
## grant and the credits to pay. Otherwise it does nothing.
func buy_point() -> void:
	if not _has(BusTraits.Type.RESEARCH_GRANT) or get_credits() < POINT_PRICE:
		return
	ledger.spend(POINT_PRICE)
	ledger.earn_research()
	# A gain waits under its count for a commit, which nothing else makes while the screen
	# is open.
	commit()


## Buys a research point off the player for [constant POINT_PRICE] credits, with the
## Research grant and a point to sell. Otherwise it does nothing.
func sell_point() -> void:
	if not _has(BusTraits.Type.RESEARCH_GRANT) or get_points() < 1:
		return
	ledger.spend_research(1)
	ledger.earn(POINT_PRICE)
	commit()


func _has(type: BusTraits.Type) -> bool:
	return bus != null and bus.get_stats().get_traits().has(type)


func _on_trait_changed(type: BusTraits.Type) -> void:
	if type == BusTraits.Type.RESEARCH_GRANT:
		research_screen.grant_shown = _has(type)


# The debug panel's Add credits, shown as a gain that counts into the total, like a fare.
func _debug_add_credits() -> void:
	ledger.earn(DEBUG_CREDITS)
	commit()


# The debug panel's Add research, shown under the research points' count.
func _debug_add_research() -> void:
	ledger.earn_research(DEBUG_RESEARCH)


# The debug panel's Research all: every upgrade in every tree, free, whatever stage is open.
func _debug_research_all() -> void:
	for tree: ResearchTree in trees:
		for upgrade: Upgrade in tree.upgrades:
			_research.research(upgrade)


# The debug panel's Reset upgrades: every upgrade back out, none counted as seen, and the
# first opening's gift to come again, so the research guide's last card can be tried again.
func _debug_reset_upgrades() -> void:
	_research.clear()
	_seen.clear()
	_gift_given = false
