extends Node
## Which bus events become analytics: Talo events (Online.track) and stats (Online.add_stat).
## The one place that says what the game tracks, so wire new bus events here. Online adds it.
## Name an event after its bus event; create a stat in the Talo dashboard before adding to it.
## docs/online.md lists what each event is for.

## The upper end, in minutes, of each bucket [code]level_completed[/code]'s
## [code]minutes[/code] prop sorts a level's play time into, so the dashboard can break the
## event down by it: "0-5", "5-10" and so on, and past the last, "60+".
const MINUTE_BUCKETS: Array[int] = [5, 10, 15, 20, 30, 45, 60]


func _ready() -> void:
	Events.level_started.connect(_on_level_started)
	Events.level_checkpoint_reached.connect(_on_level_checkpoint_reached)
	Events.level_completed.connect(_on_level_completed)
	Events.upgrade_researched.connect(_on_upgrade_researched)
	Events.tutorial_started.connect(_on_tutorial_started)
	Events.tutorial_finished.connect(_on_tutorial_finished)
	Events.ending_chosen.connect(_on_ending_chosen)


## The bucket [param seconds] of play falls in, as [constant MINUTE_BUCKETS] names it.
static func minutes_bucket(seconds: float) -> String:
	var from := 0
	for to: int in MINUTE_BUCKETS:
		if seconds < to * 60.0:
			return "%d-%d" % [from, to]
		from = to
	return "%d+" % from


func _on_level_started(level: int, how: String) -> void:
	Online.track("level_started", {"level": level, "how": how})


func _on_level_checkpoint_reached(
	level: int, minute: int, stats: Dictionary[String, Variant]
) -> void:
	var props: Dictionary[String, Variant] = {"level": level, "minute": minute}
	props.merge(stats)
	Online.track("level_checkpoint_reached", props)


func _on_level_completed(level: int, seconds: float, stats: Dictionary[String, Variant]) -> void:
	var props: Dictionary[String, Variant] = {
		"level": level,
		"seconds": roundi(seconds),
		"minutes": minutes_bucket(seconds),
	}
	props.merge(stats)
	Online.track("level_completed", props)


func _on_upgrade_researched(upgrade: String, level: int, minute: int, owned: int) -> void:
	var props: Dictionary[String, Variant] = {
		"upgrade": upgrade, "level": level, "minute": minute, "owned": owned
	}
	Online.track("upgrade_researched", props)


func _on_tutorial_started() -> void:
	Online.track("tutorial_started")


func _on_tutorial_finished(skipped: bool) -> void:
	Online.track("tutorial_finished", {"how": "skipped" if skipped else "done"})


func _on_ending_chosen(killed: bool) -> void:
	Online.track("ending_chosen", {"ending": "killed" if killed else "saved"})
	EndingVotes.cast(killed)
