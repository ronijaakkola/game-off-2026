class_name QuestEnding
## How a quest's end shows ([QuestGiver]): done, it pays its reward into the ledger and a
## success sounds, the biggest for a VIP's tour and for a quest that pays one of Tim's
## Gadgets. Either way a notice says how it went and a quick text is stamped over the bus.

## Seconds the notice of how a quest ended shows.
const NOTICE_SECONDS := 4.0
## What the quick text over the bus says when a quest ends.
const COMPLETED_TEXT := "Quest completed!"
const COMPLETED_ICON := preload("res://shared/icons/circle_check.svg")
const FAILED_TEXT := "Quest failed!"
const FAILED_ICON := preload("res://shared/icons/circle_x.svg")


## Pays [param quest]'s reward into [param ledger], when there is one.
static func pay(quest: Quest, ledger: Ledger) -> void:
	if not ledger:
		return
	if quest.reward_credits > 0:
		ledger.earn(quest.reward_credits)
	if quest.reward_research > 0:
		ledger.earn_research(quest.reward_research)


## Says [param quest] is done, with its success sound, in [param notices] and over the bus
## with [param quick_text], when there is one.
static func show_done(quest: Quest, notices: NoticeStack, quick_text: BusQuickText) -> void:
	var big := quest is VipTourQuest or quest.reward_gadget != null
	SuccessSound.play(SuccessSound.Step.FOUR if big else SuccessSound.Step.TWO)
	var text := "Quest done: %s" % quest.goal.get_text()
	notices.push(text, Notice.Kind.INFO, false, NOTICE_SECONDS)
	if quick_text:
		quick_text.show_text(COMPLETED_TEXT, COMPLETED_ICON, BusQuickText.Kind.GAIN)


## Says [param goal]'s quest failed, as [method show_done] does.
static func show_failed(goal: Goal, notices: NoticeStack, quick_text: BusQuickText) -> void:
	var text := "Quest failed: %s" % goal.get_text()
	notices.push(text, Notice.Kind.WARNING, false, NOTICE_SECONDS)
	if quick_text:
		quick_text.show_text(FAILED_TEXT, FAILED_ICON, BusQuickText.Kind.LOSS)
