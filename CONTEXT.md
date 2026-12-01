# Frameshift Bus

A game about driving a bus around a small solar system, built for the web on a set of core systems (signal bus, audio, scene flow, settings, feedback, online).

Each entry is the project's word for a thing. Use it in code, UI text, docs and handoffs.

- _Avoid_ lists words to steer clear of for that thing. They are for judgment: most have other honest uses (`path`, `status`).
- _Never_ lists the ones with no other use here. `check.py lint` fails on them in an identifier, a node name or a string, in any script, scene or resource (`glossary-term`). Comments are left alone. When a word keeps coming back for an entry, move it from _Avoid_ to _Never_.

## Language

**Core system**:
A game-wide service that outlives scene changes and has one instance: the signal bus, audio, scene flow, settings, save game, feedback and online.
_Avoid_: manager, global
_Never_: singleton

**Frameshift Bus**:
The player's vehicle, which flies between planets. `FrameshiftBus` in code, in `game/bus/`; "bus" in prose and node names when the context is the game.
_Avoid_: `Bus` as a class name (it shadows `Audio.Bus`), ship, vehicle

**Route**:
The ordered stops the bus flies through, each a planet or a point in space. A **course** is the route the player sets with a click.
_Avoid_: path, waypoints list

**Waypoint**:
A point in space on the route before a planet, which the bus flies through on its way there.
_Avoid_: checkpoint (where the run is saved)

**Docked**:
The bus waiting beside a planet, moving with it. Leaving a planet takes a **charge** of the frameshift drive first, which the player gives by holding the Frameshift key. With the **Warm drive** upgrade the drive is **warm** for a moment after docking, holding a charge that drains as it cools, until it goes **cold**; a charge from warm starts from what it holds, and leaving while warm is a **quick stop**.
_Avoid_: landed, parked

**Signal bus**:
The core system that carries bus events between parts of the game that don't know each other. Named `Events` in code.
_Avoid_: SignalBus, global signals
_Never_: event bus

**Bus event**:
A past-tense broadcast fact on the signal bus whose emitter neither knows nor cares who listens (e.g. `level_completed`).
_Avoid_: global signal, message

**Command**:
A direct request to a core system to do something (e.g. go to a scene, play a sound). Never a bus event.
_Avoid_: request signal, `*_requested`

**Scene flow**:
The core system that moves the player between top-level scenes (menu → game) with transitions. Named `SceneFlow` in code.
_Avoid_: router
_Never_: scene manager

**Feedback**:
The core system that plays short game-feel effects, such as a camera shake, when game code asks for one. Each effect decides for itself what Reduce motion does to it. Named `Feedback` in code.
_Avoid_: juice, screen effects, FX manager

**Settings**:
The player's preferences (volumes, mouse sensitivity and similar), kept across sessions. Never game progress. Named `Settings` in code.
_Avoid_: options, config, preferences file

**Edge scrolling**:
The camera moving while the pointer rests at a window edge, which a setting turns off. `edge_scroll` in code, as in `Settings.edge_scroll` and `Cursor.Shape.EDGE_SCROLL`.
_Never_: edge pan

**Save game**:
The player's run in the game itself, kept so it can be continued from the main menu: one run, saved at checkpoints while the bus waits at a planet. Named `SaveGame` in code, and `GameSaver` is what writes the run into it and puts it back.
_Avoid_: settings, save file (ambiguous)

**Online**:
The core system for the game's online services (analytics events, stats, play sessions and leaderboards) through Talo. It is on only in release web builds with an access key. Named `Online` in code.
_Avoid_: backend, network manager, Talo (the service, not our code)

**Tracking**:
Turning bus events into analytics events and stats, all in `core/online/tracking.gd`.
_Avoid_: logging, metrics
_Never_: telemetry

**Open planet**:
The planet the player left-clicked to look at: the camera follows it on the left of the screen, and its **planet panel** on the right shows who is waiting there and a little of its lore. One at a time. `SolarSystem.open_planet()` in code.
_Avoid_: selected planet, focused planet, planet view

**Open bus**:
The bus when the player left-clicked it to look at it: the camera follows it on the left of the screen, and its **bus panel** on the right shows its stats. Opening it closes the open planet, and opening a planet closes it. `SolarSystem.open_bus()`, `BusPanel` in code.
_Avoid_: selected bus, bus view, bus status (that is the route bar and bus bar on the bottom edge)

**Dock panel**:
The station panel in the top right corner while the bus is docked or charging, for what it can do at that planet: refuelling, and picking up the passengers waiting there, one by one or all at once. `DockPanel` in code.
_Avoid_: boarding popup, station menu, planet panel (that is the open planet's)

**Debug panel**:
A side panel of testing buttons, opened with F2, that each scene fills with its own. It works in debug builds only: the editor, a local run and the PR previews. `DebugPanel` in code.
_Avoid_: dev menu, dev console (that is LimboConsole's, F1)
_Never_: cheat menu

**Fuel**:
What the bus burns as it flies, by distance flown, held in its **fuel tank** (`FuelTank` in code). Shown in the bus status. **Refuelling** is buying it at the planet the bus is docked at, from the dock panel, at that planet's **fuel price**.
_Avoid_: energy, gas, charge (that is the frameshift drive's)

**Temperature**:
How hot the bus is, in degrees, shown in the bus bar. It rests at 21° and climbs while the bus flies through the heat zone. `BusTemperature` in code.
_Avoid_: warm and cold (those are the frameshift drive's), cabin temperature, heat level

**Heat zone**:
The area round the star where flying raises the temperature. Its inner part, nearest the star, is the **hot zone**, where it rises much faster.
_Avoid_: core (that is core systems'), danger zone

**Pull**:
The space round a planet, 1.5 units off its surface, where the **Slingshot** upgrade speeds the bus up while it flies, leaving, nearing or passing the planet. `Slingshot.is_in_pull()` in code.
_Avoid_: gravity well, gravity field

**Swell**:
An unstable star's heat zone growing out and back, over and over, as Sol's does: it rests, swells, holds at its widest and shrinks back, heating faster the wider it is. `StarSystem.get_swell()` in code.
_Avoid_: flare, pulse (the star's own, which warns of it)

**Overheated**:
The bus at the top of its temperature: it coasts to a stop, keeping its route. Through the **cooldown** that follows, the route can be changed but the drive can't charge.
_Avoid_: burnt out, meltdown

**Stat**:
A number on the bus that upgrades change, such as its top speed: a base value, with **modifiers** applied on top. `Stat` in code; the bus's are its `BusStats`, one of each `BusStats.Type`. Not the stats `Online.add_stat` sends to Talo, which count what players do.
_Avoid_: attribute, property, Talo stat

**Modifier**:
One change to one stat, flat (+5, in the stat's units) or a percent (+20 %): an upgrade's effect. The flat ones add to the base first, then the percents add together and scale the sum. `StatModifier` in code.
_Avoid_: bonus, effect
_Never_: buff

**Trait**:
A feature on the bus that an upgrade unlocks, which the bus either has or doesn't, such as the **waiting markers** or the **fuel forecast** (the fuel the course burns, shown over its last stop, `FuelForecast`; no upgrade gives it for now): the on/off kind of stat. Whatever shows or does the feature asks whether the bus has it first. `BusTraits` in code, one of each `BusTraits.Type`, reached through `BusStats.get_traits()`.
_Avoid_: perk, flag, unlock (the purchase, not the thing)

**Tow**:
What brings a bus that ran out of fuel in space to the nearest planet, slowly and with the route out of the player's hands. The player requests it from the out of fuel notice (`NoticeStack.offer_tow()`) and pays its fee then. A **tow ship** (`TowShip`), a red tug with its own model, flies out from the planet, hitches on with a cable and leads the bus in, where it docks with a full tank. `FrameshiftBus.tow_to()` moves the bus.
_Avoid_: rescue
_Never_: respawn

**Notice**:
A card above the bus bars telling the player something: a tutorial, info, a warning, an error or an incoming call, optionally with an action button, a close button, or a time after which it closes by itself. `Notice` in code, pushed onto the `NoticeStack`, which returns it so its owner can dismiss it.
_Avoid_: toast, notification, popup, alert, hint (one kind of notice is a tutorial)

**Guide card**:
A card that points with a notch at one thing on screen, a control, a panel or a planet, and says what to do with it. Two kinds: a **tutorial step**, with step dots, which goes once the player does what it says (or, rarely, has a Got it button), as in the tutorial and most of the **research guide**, and a **feature hint**, shown over the paused game when the player meets a feature, which the player closes with Got it. `GuideCard` in code. Not a **notice**, which sits above the bus bars and points at nothing.
_Avoid_: tooltip (that names a counter under the pointer), callout, coach mark

**Tutorial**:
The guided first ride at the start of a new run, on the zoomed map: a call from The Boss, then one passenger from Terra to the Moon, with a guide card for each step, then the zoom out. Research isn't in it; the **research guide** is. `Tutorial` in code.
_Avoid_: onboarding, intro, level

**Research guide**:
The guide cards that show the player how to research, once, after the **mechanic's** first call, with the bus docked at a **lab**: on the research points, the lab's Research button and the research screen. `ResearchGuide` in code.
_Avoid_: research tutorial

**Zoomed map**:
The map zoomed in on Terra and the Moon for the tutorial: the star and the planets scaled up together, so the Moon is as far out as a trip across the whole map, while the bus keeps its size and speed. The **zoom out** shrinks it back to the whole solar system. `MapZoom` in code; the node it scales is Vela's `StarSystem`.
_Avoid_: mini map, small map

**Passenger**:
Someone riding the bus to a destination planet, with a fare, a **happiness** that changes during the ride, and a mood that comes from it. They pay the fare, and more for a ride they rate 4 or 5 stars. `Passenger` in code.
_Never_: customer, rider, NPC

**Returning passenger**:
A passenger who rated a ride five stars and turns up in a line again later, the same in name, race, look and type, with a badge on their portrait. They pay more, ride a little happier and are likelier to call with a quest. `Passenger.returning` in code; `ReturningPassengers` remembers who may come back.
_Avoid_: regular, loyal passenger, repeat passenger

**VIP**:
A gold passenger with a star badge who calls the bus to pick them up at a planet and take them on a **tour**: several stops in order, the last where they get off. They never wait in a line. `Vip` and `Tour` in code; `VipCalls` has them call, and their quest is a `VipTourQuest`. A hand-written one, with a set title, name, call text and looks, is a `CustomVip`.
_Avoid_: celebrity, special passenger, itinerary (the tour)

**Happiness**:
How content a passenger is, from 0 to 100, starting the ride at, and then sliding toward, a **target** set by the bus's comfort and their open request, and holding while the bus is docked. A **shock** changes it at once, such as a kick scaring the rest, and so does their **timing** as they get off (how their ride compares with the trip time: arriving early adds to it). It sets the mood and the rating. `Passenger.happiness` in code.
_Avoid_: satisfaction
_Never_: morale, patience (what it replaced)

**Shaken**:
How a passenger is for a while after an asteroid knock: their happiness climbs back more slowly, so the knock outlasts the rocks. `Passenger.shaken` in code, the seconds of flying left.

**Frustration**:
What a ride running past the time a passenger expects, or a stop past their type's **stop tolerance** (how many stops on the way they take calmly), takes off the most the bus can lift their happiness to. It never takes them under a floor, and the bus still lifts them up to what is left. `Passenger.frustration` in code, worked out by `RideProgress`.

**Comfort**:
What the bus's comfort upgrades give everyone on board: a bonus on the happiness they settle at, and how long and how slowly their ride's clock runs while they sleep or watch a show. `Comfort` in code, read off the bus's traits.
_Avoid_: luxury, amenities (the things that serve needs)

**Bus quality**:
What every upgrade the bus has adds to the happiness everyone on board can reach, up to a most, whatever the upgrade does: a better bus is a nicer ride. Part of **comfort**'s bonus. `Cabin.quality_per_upgrade` and the bus's `UPGRADES` stat in code.

**Rating**:
The stars, from 0 to 5, a passenger gives the ride on getting off. The player's **recent rating** is the mean of the last 10, shown in the **resource bar**; its **band** sets how many of the passengers who turn up are Business (`RatingBand`). The **average rating** is the mean of every rating so far. `Passenger.get_rating()`, and `Ledger.rate()`, `Ledger.get_recent_rating()` in code.
_Avoid_: review, score
_Never_: reputation

**Portrait**:
A passenger's alien head and shoulders, shown in a photo frame on their card: a head shape, an eye style and their **race**'s skin colour (their **look**). `AlienPortrait` in code.
_Avoid_: face, picture
_Never_: avatar

**Race**:
Which kind of alien a passenger is: blue, orange or green, shown as their skin colour and the build of their head. Delivering them earns a research point of it. `Race.Type` in code.
_Avoid_: colour (that is how it shows), passenger type (fare, slack and needs)
_Never_: species

**Goal**:
Something the player is asked to do and the game tracks, several at a time: a **milestone** done once (deliver 50 passengers), or a **standing** goal met or not as things stand (keep a 4.0 rating). `Goal` in code, tracked by the `GoalTracker`.
_Avoid_: objective, mission, achievement (a one-off reward, not something asked)

**Quest**:
What one passenger asks of the player mid-ride, in a transmission, for a reward. A **fly past** has the bus fly past a planet they want to see, through the zone shown round it (`FlybyZone`); a **photo stop** has it come to rest in that zone; an **errand** has it stop at a planet before their own stop; a **warp** has it go through a warp gate with them on board; a **rock ride** has it fly among the asteroid field's rocks for a while, whose knocks lift them; a **sauna** has it run hot, past the gauge's green band, which lifts them; a **rescue** has the bus get a passenger picked up from a **capsule** to their destination in time; a **hop** has it come to rest at the **hop location**, where the **castaway** hops out of the bus: a spot in open space, or in the second star system a zone that follows a moon and is open only while the moon is in the hot zone, its **hop window**; a **bump** has a **VIP** picked up on a bus too full for them, so they kick the **castaway** off to make room, which is what the castaway wants; a **VIP**'s tour has it pick them up at a planet and take them to every stop in order (`VipTourQuest`, offered by `VipCalls` from a planet, not by someone on board); an **express** quest, no longer given, has them change their destination and want it to be the bus's next stop. The player accepts or declines it; accepted, a goal tracks it, apart from the goals a promotion takes, and it is done or fails. `Quest` in code, with a kind each: `FlybyQuest`, `PhotoStopQuest`, `ErrandQuest`, `WarpQuest`, `RockRideQuest`, `SaunaQuest`, `RescueQuest`, `HopQuest`, `WindowHopQuest`, `BumpQuest`, `VipTourQuest`, `ExpressQuest`; the `QuestGiver` has passengers call, and tracks and pays the quest under way, and a VIP's tour beside it.
_Avoid_: task, mission, errand (for any quest: it is the one kind)

**Capsule**:
A small capsule drifting in space, holding credits, research points or the **castaway**, which the bus collects by flying into it. Not a stop: the route never follows one. `Capsule` in code; the `CapsuleField` makes them, drifts them and hands out what they hold.
_Avoid_: pickup, loot, crate, pod

**Castaway**:
The one passenger a capsule ever holds, always the same person, who keeps drifting off in space and turns up once in each star system. Rescued again in a run, they come back as a **returning passenger**, and never wait in a line. They go nowhere: in the first two star systems they **hop** out, in open space, then near a moon while it is hot, and in the third they want a **VIP** to **bump** them off the bus. `Castaway` in code.
_Avoid_: survivor, stranded passenger

**Gadget**:
A reward the **castaway** leaves on the bus, one of Tim's Gadgets: it shows as their head on a spring beside the bus bars. Each star system's castaway quest pays its own, and each changes how capsules work for the rest of the run. `Gadget` in code; `TimGadgets` holds the ones given, the `GadgetRow` shows them and the `GadgetEffects` make them work.
_Avoid_: blessing, perk

**Boss warning**:
The Boss's call when the player is in trouble: a recent rating under 2 stars, or credits under 0. Still in trouble a while later, The Boss calls again and the player is **fired**: the level is over, to restart or leave. `BossWarning` in code.
_Avoid_: game over, strike, warning alone (a notice kind)

**Transmission**:
A call that pauses the game: someone, a passenger, the player's boss or the **mechanic**, talks from a screen in a modal, and the player answers with a button. A **message** only says something; a quest transmission asks the player to take on a quest, shows its reward, and is accepted or declined. `Transmission`, shown by the `TransmissionPanel`, in code.
_Avoid_: dialog, popup, call screen

**Galactic transmission**:
The team's one short update to the players, shown in the main menu's bottom right corner: a title, when it was posted and a sentence or two, written in Talo's live config. Not a **transmission**: nobody calls, and the game isn't running. `GalacticTransmission` in code.
_Avoid_: news, announcement, message of the day

**Research point**:
What delivering a passenger earns, one per delivery whatever their race or rating, spent on upgrades in any research tree. One kind: points aren't kept apart by race. `Ledger.earn_research()` in code.
_Avoid_: science, XP, tech points

**Resource bar**:
The pill at the top centre showing the player's credits, research points and recent rating, each counting to its new value. It only shows them; the player's `Ledger` holds them. `ResourceBar` in code.
_Avoid_: HUD (the whole overlay), top bar
_Never_: wallet

**Credits screen**:
The main menu's screen naming the people who made the game, opened by its Credits button. Not the player's credits, the money the resource bar shows. In `ui/credits/`.
_Avoid_: about screen

**End screen**:
What shows once the player has made the last choice, to kill The Boss or save them, before the main menu: the ending (what happened next, and what the other players chose), the credits and a thank-you, three steps over the ending's picture. In `ui/end_screen/`.
_Avoid_: game over screen, outro

**Research tree**:
The upgrades for one part of the bus, linked by which ones each needs first, split into three **stages** by row. Every tree opens at once, with the **mechanic's** first call. The player researches from every tree at any planet with a **lab**, while the bus is docked or charging there. `ResearchTree` in code; `Research` keeps which upgrades are researched, and whether research and which stages are open.
_Never_: tech tree, skill tree

**Stage**:
A band of rows across every research tree, opened one at a time: the first with research, each next one by the **mechanic's** call in the next star system. `Research.get_stage()` in code.

**Mechanic**:
The company's mechanic, who calls in a **transmission** to open research: every research tree at once in Vela, then the next **stage** of every tree in each star system after it. `MechanicCall` in code.

**Lab**:
What lets a planet research: docked or charging there, the player opens the research screen on every tree. With the Remote terminal upgrade every planet can, lab or not. `Planet.has_lab` in code, and `ResearchLab.can_research_at()` for where the player can research.

**Promotion**:
What the player earns by meeting every goal a star system gives at once, with The Boss's call: it opens the next star system and jumps there, or joins every system after the last one. `Progression.advance()` in code, which calls `promote()`.

**Star system**:
A star and the planets round it, one of several in the same space: Vela, Lyra and Sol. The bus works in one at a time until a promotion in the last one **joins** them, and then flies between them. `StarSystem` in code, kept in order by the `StarMap`. The game's scene, which holds them all, is still `SolarSystem`.
_Avoid_: level (the stage of the run played in one), galaxy, sector, stage (a band of research rows)

**Headquarters**:
The company's star system, where The Boss is going for their promotion: Horizon, a black hole with one planet, Terminus. It is no level and no promotion opens it; The Boss sends its coordinates once their briefcase and bowtie are fetched, and it then shows on the **star chart** before Vela. "HQ" in what The Boss and the goals say. `StarMap.headquarters` in code; the story from the last thing fetched to the bus docking there is `HeadquartersTrip`, from there to the CEO's call, `HeadquartersSearch`, and the last choice and its two endings, `HeadquartersEnding`.
_Avoid_: final level, end system, home base

**Level**:
The stage of the run played in one star system: Level 1 in Vela, Level 2 in Lyra, Level 3 in Sol. It is **done** once a promotion there opens the next system, and the next level is **open** once the one before is done. `Level` in code, a resource in `shared/level_art/` with its name and picture.
_Avoid_: mission, stage (a band of research rows), chapter

**Campaign**:
The levels in order and how far the player has got through them, which outlives the run: replaying a level starts the run over from where that level began and keeps what is done. Reset campaign forgets it with the save. `Campaign` in code; the campaign screen shows it.
_Avoid_: progress (the goals' own), level select

**Star chart**:
The map pulled back until the star systems the bus has been to show as stars alone, in plain space, with the bus beside the one it is in. `StarChart` in code.
_Avoid_: galaxy map, star map (the `StarMap` keeps the systems and how far the player has got)

**Stargate**:
What The Boss has built beside Earth once the player has picked them up there: a ring the bus goes through from one star to another, with one like it beside a planet in each other star system. None is there before. `Stargate` in code; the story that builds it, from The Boss's call to the star chart, is The Boss's pick-up, `BossPickUp`.
_Avoid_: portal, warp gate (the pair inside one star system)

**Jump**:
The bus's frameshift from one star system to the next, once a promotion opens it: it leaves from wherever the bus is, without whoever is on board, and comes out at the next system's home planet. Through the **stargate** the bus also jumps, from the **star chart**, to a star one link away, with whoever is on board (`StarTravel` in code). `SystemJump` in code; the stretch and streak it shares with the tow ship are `FrameshiftShift`.
_Avoid_: warp, hyperspace, travel (a trip between planets)

**Warp gate**:
A hexagonal ring floating beside a planet that the bus, docked there, spends half a tank of fuel to go through and come out of its twin's gate beside another planet: Hither's and Yon's in Lyra, Venus's and Pluto's in Sol. The dock panel's button reads "Warp to <planet>". `WarpGate` in code, sold by the `GateService`.
_Avoid_: portal, wormhole

**Upgrade**:
One step in a research tree: its cost in credits and research points, the upgrades it needs first, and what it does to the bus once **researched** (modifiers, traits, or both). `Upgrade` in code.
_Avoid_: tech, node, perk, unlock

**Need**:
Something a passenger asks for during the ride, such as a snack. An open one is a **request**, which the player or an amenity serves. When each next asks is their **appetite** (`Appetite` in code): a random wait between requests, and only part of one for someone just on board.
_Avoid_: want, demand, task

**Amenity**:
Something on the bus that serves food by itself, such as the food dispenser, to a set number of passengers at a time, while the others asking wait for it. Upgrades put them on board as traits. `Amenity` in code.
_Avoid_: facility, station, upgrade (the purchase, not the thing)

**Cabin**:
The inside of the bus: the passengers on board and the amenities, run as a small simulation. `Cabin` in code.
_Avoid_: interior, passenger manager

**Kick**:
The player throwing a passenger off the bus mid-ride from their card, for nothing in return. A small figure in their skin colour (`KickedPassenger`) tumbles out of the door. `Cabin.kick()` in code.
_Avoid_: remove, drop off (that is getting off at their planet)

**Drop-off**:
A passenger getting off in flight near their destination, from their card, once the Express service is researched: they pay and rate as at their stop, and the bus flies on without docking. `Cabin.drop_off()`, `ExpressService` in code.
_Avoid_: express (that is the express quest), kick (which pays nothing)

**Activity**:
The short line on a passenger's card saying what they are doing now.
_Avoid_: status, action

**Shot**:
One place and behaviour for the game camera, as a Phantom Camera `PhantomCamera3D` node: fixed, following or looking at a target. The camera shows the active shot, the one with the highest priority, and blends between shots.
_Avoid_: virtual camera, pcam, camera (the `Camera3D` that renders)

**Model library**:
The one Blender file that holds every 3D model in the game, each as its own collection, kept by whoever makes models and never committed. Only the models exported from it are shared.
_Avoid_: blend file, source file, master file

**Visual check**:
A human looking at a change in the editor or browser to judge its feel, which an agent can't sign off on alone.
_Avoid_: QA, review

**Load check**:
Compiling every script in the project at once to catch syntax and type errors before anything runs.
_Avoid_: check-only, compile check

**Smoke run**:
Starting the game briefly without a window and failing if any error is logged, since runtime errors don't stop the game on their own.
_Avoid_: smoke test, headless run

**Handoff**:
An agent's final message when it finishes a task: what it ran and what came out, and what a human still has to do, such as a visual check.
_Avoid_: summary, wrap-up, report, PR body

**PR body**:
The description of one pull request's change, written for whoever reviews it: what changed, the evidence it works, and what it can reach. Distinct from the handoff, which is the agent's final message in chat.
_Avoid_: PR description, handoff

**Scene test**:
A test that runs one scene and drives it the way a player would, with clicks and keys, then checks what the player would see or hear, or a bus event. The default kind of test.
_Avoid_: integration test, end-to-end test, UI test

**Unit test**:
A test that calls a script's public methods directly, with no player input: for logic with many cases, for a bug a scene test can't reach, and for core systems, whose public calls are the unit.
_Avoid_: system test, logic test

**Preview build**:
A playable web build of one open pull request at its own address, with the dev console and script errors visible, removed when the pull request closes. Not a measure of performance; the itch.io build is.
_Avoid_: PR build, staging build, preview deploy
