extends Node
## The solar system with a transmission open: the boss's message by default, from the dark
## or with `revealed` in the light, with `dressed` in their briefcase and bowtie; with
## `quest` a passenger's quest with a reward and Yes and No; with `tim` Major Tim's hop,
## which pays one of Tim's Gadgets; with `vip` a VIP's call with their tour (a hand-written
## VIP's with their name, such as `hillington`); or with `goals_met` The Boss's call once
## every goal is met (`unanswered` for the call left ringing); or with `fired` The Boss
## firing the player; or with `mechanic` the mechanic's first call; or with `ceo` the CEO's
## call from the dark. `skip` shows it all at once, as a click on the modal does.


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var transmission := Transmission.new()
	if "quest" in args:
		transmission.caller_name = "Reizhis"
		transmission.look = AlienLook.random(RandomNumberGenerator.new(), Race.Type.BLUE)
		transmission.race = Race.Type.BLUE
		transmission.type = preload("res://game/passengers/types/business.tres")
		transmission.destination = $SolarSystem.find_child("Giant") as Planet
		transmission.text = "Please fly past that beautiful planet so I can admire it."
		transmission.quest = "Fly past"
		transmission.quest_planet = $SolarSystem.find_child("Frost") as Planet
		transmission.reward_credits = 40
		transmission.reward_research = 2
		transmission.accept_text = "Yes"
		transmission.decline_text = "No"
	elif "tim" in args:
		var waiting := $SolarSystem.find_child("WaitingPassengers") as WaitingPassengers
		var bus := $SolarSystem.find_child("Bus") as FrameshiftBus
		var quest := HopQuest.new()
		var planets: Array[Planet] = [bus.get_docked_planet()]
		quest.plan(waiting.create_adrift(Vector3.ZERO), bus, planets, waiting, _rng())
		transmission = quest.get_transmission()
	elif "vip" in args:
		var vips := $SolarSystem.find_child("VipCalls") as VipCalls
		vips.seed_dice(3)
		for custom: CustomVip in vips.custom_vips:
			if custom.name.to_lower() in args:
				vips._custom = custom
		var offer := vips._plan()
		offer.pick_up_seconds = 70.0
		transmission = offer.get_transmission()
	elif "goals_met" in args:
		transmission = Transmission.from_boss()
		transmission.caller_name = GoalsMetCall.CALLER
		transmission.promotion = true
		var unanswered := "unanswered" in args
		var opening := GoalsMetCall.UNANSWERED_TEXT if unanswered else GoalsMetCall.TEXT
		transmission.text = opening + GoalsMetCall.OFFER
		transmission.accept_text = GoalsMetCall.JUMP_ANSWER
		transmission.decline_text = GoalsMetCall.STAY_ANSWER
	elif "fired" in args:
		transmission = Transmission.from_boss()
		transmission.caller_name = GoalsMetCall.CALLER
		transmission.mood = Passenger.Mood.FURIOUS
		transmission.text = BossWarning.FIRINGS[BossWarning.Reason.CREDITS]
		transmission.accept_text = BossWarning.RESTART_ANSWER
		transmission.decline_text = BossWarning.MAIN_MENU_ANSWER
		var ledger := Ledger.new()
		ledger.credits = -100
		transmission.quest = BossWarning.fired_reason(BossWarning.Reason.CREDITS, ledger)
		transmission.quest_flag = false
		transmission.accept_icon = BossWarning.RESTART_ICON
		transmission.decline_icon = BossWarning.MAIN_MENU_ICON
	elif "mechanic" in args:
		transmission = Transmission.from_mechanic()
		transmission.text = MechanicCall.RESEARCH_TEXT
		transmission.accept_text = MechanicCall.ANSWER
	elif "ceo" in args:
		transmission = Transmission.from_ceo()
		transmission.text = "So you are the driver I keep hearing about. We should talk."
	else:
		transmission = Transmission.from_boss("revealed" in args)
		if "dressed" in args:
			transmission.outfit = BossPassenger.DRESSED_TYPE
		transmission.mood = Passenger.Mood.HAPPY
		transmission.text = (
			"Good work out there, driver. Hold a 4.0 rating until the end of the week"
			+ " and we will talk about that promotion."
		)
	var panel := $SolarSystem/TransmissionPanel as TransmissionPanel
	panel.open(transmission)
	if "skip" in args:
		panel.skip()


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	return rng
