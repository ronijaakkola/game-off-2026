class_name ClipLevels
extends RefCounted
## How loud each sound clip plays by default, as a multiple of how it was recorded: 1 is as
## recorded, below 1 is quieter and above 1 louder. A clip with no entry plays at 1. The
## mixer (the debug panel's Mixer) lists every clip and its Copy button puts this table on
## the clipboard, to paste over [constant LEVELS]. The alien voices' clips have no entry: a
## race's [member Voice.volume] sets how loud its voice is.
## [method Audio.get_clip_volume] reads it; code never reads it directly.

## Level by the clip's path from the project root, in path order. It is a table of data, not
## a use of the clips: the clips stay in the folder of the feature that plays them.
const LEVELS: Dictionary[String, float] = {
	"core/feedback/btn.ogg": 1.14,
	"core/feedback/hover.ogg": 0.32,
	"game/asteroid_field/asteroid01.ogg": 0.34,
	"game/asteroid_field/asteroid02.ogg": 0.22,
	"game/asteroid_field/shield_parry.ogg": 1.0,
	"game/bus/arrival.ogg": 1.05,
	"game/bus/arrival_jingle.ogg": 1.05,
	"game/bus/charge.ogg": 0.82,
	"game/bus/flying.ogg": 0.7,
	"game/bus/honk.ogg": 0.8,
	"game/bus/shield_down.ogg": 1.0,
	"game/bus/shield_up.ogg": 1.0,
	"game/bus/tow.ogg": 0.5,
	"game/bus/tow_hook.ogg": 1.0,
	"game/capsules/pickup.ogg": 0.8,
	"game/solar_system/fuel.ogg": 0.35,
	"game/solar_system/heat_siren.ogg": 0.35,
	"game/solar_system/overheat.ogg": 0.85,
	"game/solar_system/ringtone.ogg": 0.1,
	"game/solar_system/warp_in.ogg": 0.64,
	"game/solar_system/warp_out.ogg": 0.64,
	"shared/sounds/success01.ogg": 1.0,
	"shared/sounds/success02.ogg": 1.0,
	"shared/sounds/success03.ogg": 1.0,
	"shared/sounds/success04.ogg": 1.0,
	"ui/audio/bgm1.tres": 0.6,
	"ui/audio/bgm2.tres": 0.55,
	"ui/audio/bgm3.tres": 0.55,
	"ui/audio/bgm3_fx.tres": 0.55,
	"ui/audio/bgm4.tres": 0.55,
	"ui/audio/ending.tres": 0.61,
	"ui/audio/menu_music.ogg": 0.55,
}
## The level of a clip with no entry.
const DEFAULT := 1.0
## The most a level can be: twice as loud as recorded.
const MAX := 2.0


## The default level of [param stream], by its path: [constant DEFAULT] with no entry, or
## for a stream that isn't a file.
static func of(stream: AudioStream) -> float:
	if not stream:
		return DEFAULT
	return LEVELS.get(stream.resource_path.trim_prefix("res://"), DEFAULT)
