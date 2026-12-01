# Audio master list

Last updated: 2026-12-01

What plays, what is missing, and what each clip is. Levels are the mixer's table in `core/audio/clip_levels.gd` (1 is as recorded). The mix, each alien voice's volume of 0.4 included, is set with the Master, Music and Sound effects sliders at their default, the middle (0.5).

## In the game

### Music

| File | Plays when | Level | Status |
|---|---|---|---|
| `ui/audio/bgm1.tres` | The main menu (but after the ending, below) and Level 1 (Vela). 88 bpm, 160 beats, loops from beat 64 (0:43.63 to 1:49.09); everything that lands on the beat reads its grid | 0.6 | Done |
| `ui/audio/bgm2.tres` | Level 2 (Lyra). It fades in as the track before fades out, over 2 s, as the bus crosses into the system or the level starts. 88 bpm, 192 beats, loops from beat 64 (0:43.63 to 2:10.90) | 0.55 | Done |
| `ui/audio/bgm3.tres` | Level 3 (Sol), faded in as `bgm2.tres` is. 88 bpm, 256 beats, loops from beat 64 (0:43.63 to 2:54.55). It has a plain version and one with effects, played in step: while Sol's sun is swollen halfway or more (from halfway through the 20 s it swells over to halfway through the 15 s it shrinks over), it fades over about 3 s to the one with effects (`ui/audio/bgm3_fx.tres`, with a level of its own), and back. | 0.55, with effects 0.55 | Done |
| `ui/audio/bgm4.tres` | Horizon, the black hole, faded in as `bgm2.tres` is, for as long as the bus works there; back in Vela, its track comes back. An ambience, 88 bpm: a 2-bar slower start, then it loops its bars 3 to 8 (below) | 0.55 | Done |
| `ui/audio/ending.tres` | The end screen, from the moment it opens: it fades in over 2.5 s, under the black the screen opens on, over the track before. It plays on through the credits and the thank-you and into the main menu, which leaves it playing in place of `bgm1.tres`, until the game is restarted or a level's music takes over (a level started again, then the menu's own comes back). 88 bpm, 192 beats, loops from beat 64 (0:43.63 to 2:10.90) | 0.61 | Done |
| `ui/audio/menu_music.ogg` | Nothing: the menu plays `bgm1.tres`. The itch.io build leaves it out (the Web preset in `export_presets.cfg`), so it shows in the mixer only in the editor and the preview build | 0.55 | Unused |

The itch.io build fetches every track but `bgm1` after it has started, in a pack of its own (`docs/web-constraints.md`, Export), so a level's track is asked for by its path, `Audio.late_music.play(path, fade)`, and nothing holds one as a resource: `StarSystem.music` is the file's path. One that hasn't come when it is asked for plays as it comes, and the track before plays on until then. A new track past Level 1 goes in `LATE_MUSIC_FOLDERS` in `tools/check.py` and the Web preset's `exclude_filter`.

The music tracks but the menu's unused one are cut for the web, which can't loop from a loop point (`docs/web-constraints.md`, Audio). Each is a `SplitTrack` resource whose files are in the folder of its name (`ui/audio/bgm1/` and so on), cut from its 48 kHz WAV and encoded at Vorbis quality 6:

- `intro.ogg`: the track from its top to one beat past the loop point. Not looped.
- `loop.ogg`: the part from the loop point on, turned round: the track's last samples, as many as come before the loop point, then the rest from the loop point. Looped from the top.

| Track | WAV, in samples | Loop point | `intro.ogg` ends at | `loop.ogg` |
|---|---|---|---|---|
| `bgm1` | 5,236,364 | 2,094,545 | 2,127,272 | 3,141,819 to the end, then 2,094,545 to 3,141,819 |
| `bgm2` | 6,283,636 | 2,094,545 | 2,127,272 | 4,189,091 to the end, then 2,094,545 to 4,189,091 |
| `ending` | 6,283,636 | 2,094,545 | 2,127,272 | 4,189,091 to the end, then 2,094,545 to 4,189,091 |
| `bgm3` | 14,661,818 | 2,094,545 | 2,127,272 | 6,283,637 to 8,378,182, then 2,094,545 to 6,283,637 (faded in, below) |

`bgm3`'s WAVs hold the part from the loop point on twice, and the track is the first time through, 8,378,182 samples. `loop.ogg`'s 4,800 samples from the loop point (0.1 s) fade, on a raised cosine, from the WAV's 4,800 from 8,378,182, which follow straight on from the track's end, into its own from 2,094,545. So the loop comes round with no jump, and is back to the intro's audio before the loops take over. The two WAVs are cut as mixed, with no gain: -17.8 LUFS plain and -14.7 with effects over the track, against -19.9 for `bgm1` and -19.4 for `bgm2`. Its version with effects is `fx_intro.ogg` and `fx_loop.ogg`, cut the same way.

`bgm4` is made from a 12-bar WAV (1,570,909 samples; a bar is 4 beats): 2 bars of slower start, 6 bars of body and, from 0:21.82, 4 bars fading out. Its loop is the body, bars 3 to 8, with the fade-out laid over the loop's start so it runs straight on from the end of bar 8: bar 3 fades in under it over 1 bar, on a quarter sine, and the fade-out's third bar fades to nothing the same way, its last bar left out (it is 20 dB and more under the body). So nothing is cut between two samples that didn't follow each other. The loop point is 5 bars in (sample 654,545), past where the fade-out has gone, so the intro is the WAV's own audio to one beat past it (sample 687,272). `loop.ogg` holds the 16.36 s loop four times over, 3,141,820 samples, turned round as the others are (from sample 2,487,275): the web leaves a short gap as a clip starts again, which a held ambience would show every 16 s.

A track's files start together, the loops silent. Just past the loop point, where an intro and its loop hold the same audio, the loops take over (`MusicDeck`). The mixer shows one row for each track, and one more for `bgm3_fx.tres`; a row's level covers the intro and the loop, and Play plays that version alone.

### Bus

| File | Plays when | Level | Status |
|---|---|---|---|
| `game/bus/flying.ogg` | The bus flies: fades in over 0.5 s at once, in time with the music (4 beats long: it loops all along, and while silent starts again from its top each time the music comes round to 4 beats) and fades out over 0.5 s when the flight ends or the game pauses. Silent while the bus is towed, as only the tow ship is heard then. No seek, pitch or speed change | 0.7 | Done |
| `game/bus/arrival.ogg` | The landing: the bus starts to park at a planet, about 1.6 s before it has docked: from there on no change of course turns it away. The flying sound fades out under it. 8 beats at 88 bpm, with room 3 beats in for the jingle | 1.05 | Done |
| `game/bus/arrival_jingle.ogg` | 3 beats (2.05 s by the clock) into the landing. A success earned by then (a quest done or a VIP's stop as the bus docks, a goal) plays in its place, and one earned later fades it out and takes over (Success, below). It is a stinger as they are, ranked under every one. 5 beats long | 1.05 | Done |
| `game/bus/charge.ogg` | The Frameshift key is held to charge the drive. It starts partway in, as far as the charge still needed says, so its main part ends as the drive is charged; its tail rings on as the bus leaves. Let go, a cancel or a pause fades it out over 0.1 s. Starts at its full level (each file has a 10 ms fade-in at its top). Three versions, one sound stretched with its pitch kept, and the one nearest the charge under way plays: this one for 1.67 s by the clock (1.5 s of the game), and in `game/bus/charge_stretched/`, `charge_quick.ogg` for 1.11 s (Quick charge) and `charge_warm.ogg` for 0.56 s, which no charge is any more, since a charge from a warm drive builds at the normal speed. A drive fully warm needs no charge, so nothing plays. This clip's level is all three's | 0.82 | Done |
| `game/asteroid_field/asteroid01.ogg`, `asteroid02.ogg` | A rock knocks the bus, as it and the camera shake: about every 0.8 s among the rocks. Each knock plays one of the two at random. Its pitch varies at random by up to 15%, and its volume with how hard the knock is, picked at random too, the lightest at 40% of the hardest | 0.34 and 0.22 | Done |
| `game/asteroid_field/shield_parry.ogg` | The bus flies among the rocks with the shield up: in place of the knocks, at their pace (about every 0.8 s), the first as it flies in, or where the next knock would have come when the shield is raised among them. Its pitch varies at random by up to 10%. 2 beats long | 1.0 | Done |
| `game/bus/honk.ogg` | The Honk key goes down, after the key's click, and the horn holds until the key is let go: then it fades out over 0.06 s as its tail, `game/bus/honk_tail/honk_tail.ogg` (0.75 s), rings out. A tap still sounds 0.15 s first. A pause, the key hidden or the game no longer in front lets it go too. It doesn't loop, since a looping clip gaps on the web and starts again from its top: the file is the horn's start, then one 0.6 s stretch of it fourteen times in all (8.8 s). Held to 8.4 s, a second player starts it again from 0.5 s over the same 0.06 s. This clip's level is the tail's too, and the mixer's Play holds the horn 2 beats and lets it go | 0.8 | Done |
| `game/bus/shield_up.ogg` | The shield is raised, as the Shield key is pressed (after the key's click): 2 beats long at 88 bpm | 1.0 | Done |
| `game/bus/shield_down.ogg` | The shield drops: the Shield key is pressed again (after the key's click), or the tank runs dry. 2 beats long | 1.0 | Done |
| `game/capsules/pickup.ogg` | The bus collects a capsule, whatever it holds: 2 beats long at 88 bpm | 0.8 | Done |
| `game/bus/tow.ogg` | The tow ship flies: in time with the music as `flying.ogg` is (2 beats long). The ship is new for each tow, so it fades in over 0.5 s once the music comes round to 2 beats, up to 1.4 s after it shifts in, and fades out over 0.5 s as it shifts out again | 0.5 | Done |
| `game/solar_system/heat_siren.ogg` | The bus nears overheating: a one-shot 1.5 beats long, played again on each of the music's beats, its tail over the next. It fades in from halfway between the resting and the overheat temperature (40.5° of 21° to 60°), its volume rising evenly with the temperature to this level at 60°, and back down as the bus cools, whether it flies, waits or is docked. Overheated, it fades out over 0.15 s for `overheat.ogg`. A pause, research too, pauses it | 0.35 | Done |
| `game/solar_system/overheat.ogg` | The bus overheats. It plays through the cooldown, and its jingle, 8.86 s in, says the bus is good to go as the cooldown ends (8 s of the game, 8.89 s by the clock). A pause, research too, pauses it with the cooldown. 11.73 s long | 0.85 | Done |
| `game/bus/tow_hook.ogg` | The tow ship hooks on to the bus: its main hit, 0.42 s in, comes as the cable latches on. It starts as the ship swings its stern round, and the ship holds the cable back until it is that far on: it is shot over the last 0.3 s of the game before the hit. 2 beats long | 1.0 | Done |

### Warping

| File | Plays when | Level | Status |
|---|---|---|---|
| `game/solar_system/warp_in.ogg` | The bus leaves, through a warp gate or for the next star system: 11 sixteenths at 88 bpm, from 0.4 s after the bus starts to turn. Between systems it is over before the screen is black | 0.64 | Done |
| `game/solar_system/warp_out.ogg` | The bus comes out, 13 sixteenths long. Through a gate it starts 9 sixteenths after `warp_in.ogg`, over its last 2. In the next system it starts as the black circle starts to open. A run continued from a save, or a level picked from the level screen, shows no arrival and plays nothing | 0.64 | Done |

### Fuel, calls and passengers

| File | Plays when | Level | Status |
|---|---|---|---|
| `game/solar_system/fuel.ogg` | The fuel pump, for as long as fuel flows | 0.35 | Done |
| `game/solar_system/ringtone.ogg` | A call notice shows: 2 beats at 88 bpm, looped from the music's next beat, fading out in 0.15 s as the call is answered or goes. Silent while the notices are hidden or the game is paused | 0.1 | Done |

### Success

Four steps from a small success to a big one, each 4 beats at 88 bpm. Only one is heard at a time: a new one cuts off the one playing, but a smaller one stays silent while a bigger one plays, so of the successes that land together (a VIP's tour done and the goal for VIPs delivered) the biggest is heard. One cut off fades out over 0.08 s. An upgrade researched is always heard, cutting off a bigger one too. As the bus lands, those earned before the jingle is due wait for its place, and the biggest plays there instead of it (`game/bus/arrival_jingle.ogg`, Bus). A drop-off or a fare has none, nor has the rating goal, which can be met and lost again.

| File | Plays when | Level | Status |
|---|---|---|---|
| `shared/sounds/success01.ogg` | A VIP boards where the bus picks them up, and an upgrade of a tree's first stage (its top two rows) is researched | 1.0 | Done |
| `shared/sounds/success02.ogg` | The bus makes the first stop of a VIP's tour, a quest is done (but a VIP's tour and one that pays a gadget), the first of The Boss's two things is fetched, and a second stage upgrade is researched | 1.0 | Done |
| `shared/sounds/success03.ogg` | The bus makes the second stop of a VIP's tour, a delivery or credits goal is done, the second of The Boss's things is fetched, and a third stage upgrade but a tree's last is researched | 1.0 | Done |
| `shared/sounds/success04.ogg` | A VIP's tour is done, as the bus docks at the last stop; a quest that pays one of Tim's Gadgets is done; The Boss's call with the promotion starts to ring, over the ringtone; and a tree's last upgrade, alone on its bottom row, is researched (Slingshot, Time dilation cabin, Relocation permit) | 1.0 | Done |

### Buttons and clicks

The two don't stack: a new click or hover fades out the one still playing over 0.08 s.

| File | Plays when | Level | Status |
|---|---|---|---|
| `core/feedback/btn.ogg` | Anything clickable is pressed down: every button, in the menus and in the game (the bus keys, with Space on the Frameshift key, and the held fuel, serve and reset buttons included), a research tile (one that can't be researched too; a hold that completes sounds a success (below) instead of a second click), a waiting passenger's row, a stop's remove badge and the web build's title card. Also when the SFX slider is let go in Settings. The mixer's play buttons are silent | 1.14 | Done |
| `core/feedback/hover.ogg` | The mouse moves onto any of those that can be pressed (the title card apart), or onto a creator's photo on the Credits screen. Silent for a touch, for focus moved with the keys, and for what slides under a still pointer | 0.32 | Done |

### Alien voices

| Folder | Clips | Plays when | Status |
|---|---|---|---|
| `game/transmissions/voice/blue/` | 51: blips 21, long 8, question 4, exclaim 4, annoyed 4, happy 4, scared 3, kicked 3 | A transmission's text types out: a blip per word of three letters or more, the question and exclaim clips before `?` and `!`, a long clip at the start of a line, a stinger as it opens (the caller's mood). A passenger card opening a request for food or a drink plays the passenger's race's annoyed stinger, at their pitch. Each caller of a race has a pitch of their own. Each race's loudness is its voice's volume, set in the mixer | Done |
| `game/transmissions/voice/orange/` | 62: blips 16, long 8, question 9, exclaim 7, annoyed 6, happy 5, scared 9, kicked 2 | The same | Done |
| `game/transmissions/voice/green/` | 62: blips 19, long 8, question 4, exclaim 7, annoyed 6, happy 8, scared 8, kicked 2 | The same. Major Tim, the castaway, talks in it too | Done |

Clicking or tapping a photo on the Credits screen plays a happy stinger, and from the 4th tap of a run (taps no more than 2.5 s apart) an annoyed one: Roni in Blue's voice at a pitch of 1.0, Marko in Green's at 0.8, Sami in Orange's at 0.7 and Henna in Orange's at 1.25, each at the voice's volume.

A kicked passenger screams one of their race's kicked clips (`k`), at their pitch times the voice's `kicked_pitch`, fading out over `kicked_fade`, at the voice's volume times `kicked_volume`. It happens when a VIP boards without enough free seats, and when The Boss clears the bus to board at Earth, one passenger at a time. Major Tim screams the same way as they come out of a capsule, as they are turned down and as they hop out of the bus. The player's own Kick button is off. To try a scream on its own, use the voice lab's Kicked button or the mixer's Kicked line.

## What is still silent

Nothing in the specs asks for these, so none is a bug. No event below has a sound of its own today, though a button pressed along the way clicks. Ordered by how often a player meets it, most first.

### Most often heard

- **Money.** Credits gained on a delivery (the gain chip), credits spent on fuel, an upgrade or the tow.
- **Boarding and getting off.** A passenger picked up, a passenger paid out, and a rating (a 5-star ride deserves more than a 3).
- **Serving.** The hold that serves a snack request (1.2 s, like the fuel pump), the slide that pours a drink, and the request done.
- **Setting a course.** A stop added to the route with a right click, a stop removed, the route cleared, the route set.
- **The drive.** The bus leaving with its drive fully warm, which needs no charge. The charge draining as the key is let go. The quick stop's window.
- **Notices.** An info notice showing ("The bus is already full!"), a warning. A call being hung up.
- **The transmission.** The modal opening and closing, the tube turning on.

### Moments

- **Goals.** A standing goal met, a promotion, and, as the player stays, the goals giving way to the jump card.
- **The jump to the next star system.** The black circle closing. The bus leaving and coming out has its own sounds.
- **Warp gates.** The ring's hum, the fuel the warp takes as the bus comes out, and the warning when the tank is too low for it.
- **The Boss's story.** The lights coming on over The Boss as they meet the player, and the stargate appearing beside Earth. The passengers thrown off as The Boss boards do scream.
- **Travel between stars.** The star chart pulling back, a star picked, the bus flying to another star, and the chart closing in again.
- **Quests.** A call answered, accepted or declined, the caller's dance, and a quest failed, a VIP's tour too. The ride quests' own moments on the way: a warp through a gate with the caller on board, a rock ride among the asteroids.
- **Capsules.** One appearing and emerging from nothing, its beacon blinking, and drifting off; Major Tim boarding once their quest is accepted; one shrinking away uncollected. Collecting one has a sound, the same whatever it holds. Every capsule looks alike, so a sound of its own for each thing inside (credits, research points, fuel, or the castaway) would tell the player what it was.
- **A returning passenger.** Someone who rated a five-star ride boarding again, and the castaway coming back.
- **Research.** The screen opening, the badge nudging for a new upgrade, a trade with the Research grant.
- **Hints and the tutorial.** A feature hint's card appearing, a tutorial step finishing, the way-home waypoint being set.
- **Levels.** A level's loading screen, its bar filling, the Start button dropping in, a level completed, a scene fade, the ending screen after the last choice.

### Trouble

- **Heat.** The bus getting uncomfortable (above 32°) until the siren fades in at 40.5°, the smoke. Sol's unstable sun swelling and shrinking back has only the music's change.
- **Fuel.** The tank running low (the gauge sends out red rings), and empty.
- **The tow.** The tow ship's frameshifts in and out, the cable twanging taut, the beacon and the cable reeling in. Its flying and its hooking on have sounds.
- **The asteroid field.** Rocks slowing the bus.
- **Passengers.** One leaving the line after 60 s, one losing a lot of happiness at once (a shock), and the mood changing to furious.

### Passenger life

- **Amenities.** The Food dispenser, Waiter droids, In-flight movies, Arcade cabinet, Pillows and Sleeping pods, a passenger dozing off. The Door chime is named for a sound the player buys, and only adds the waiting markers.
- **Drive upgrades.** Quick charge (a faster charge), the Warm drive (a warm drive and quick stops), Faster pumps and Pit crew (a faster, bigger pump).

### Music and ambience

- **Menu music.** `menu_music.ogg` is in the project and unused, and left out of the itch.io build. The menus play the game's track. Take it off the Web preset's `exclude_filter` when something plays it.
- **A track for the tutorial.**
- **A level-complete jingle.**
- **Space ambience** under the map, and the heat zone.

### Voices and the rest

- **The Boss needs a voice.** The Boss is a shadowy figure in the dark, and every one of their calls is in Orange's voice (`BOSS_RACE` in `transmission.gd`) at a pitch of their own, 0.7 (`BOSS_PITCH` in `voice_speaker.gd`), below any Orange passenger's. A voice set of their own would set them apart and make their calls land: the two about the tutorial's trial period, the first shift, the promotions, and the meeting at Earth and what follows. It is a full set like a race's: blips, long, question, exclaim, annoyed, happy and scared stingers (no kicked), and a stern, slower, lower delivery. It needs a letter of its own in the voice README's table, a `boss.tres`, and a way for a transmission to name a voice other than a race's.
- **The mechanic** (Rusty) speaks in Blue's voice (`MECHANIC_RACE`) and may want a voice of their own too.