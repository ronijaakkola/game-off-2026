class_name EndingVotes
## How many players made each of the last choice's two endings, kept as two Talo stats, one
## an ending. Each is a stat a player can add 1 to once, so its total over all players is how
## many players chose it; one who plays again and chooses the other counts in both.
## A build that sends dev data votes as a dev player, so the count can be tried before
## launch; both stats are reset in the dashboard for the launch build (docs/online.md).

## The stats' internal names in the Talo dashboard.
const KILLED_STAT := "ending-killed"
const SAVED_STAT := "ending-saved"


## Counts the player's choice at once: The Boss killed if [param killed], else saved.
static func cast(killed: bool) -> void:
	Online.add_stat_now(KILLED_STAT if killed else SAVED_STAT)


## How many players chose each ending, the player's own choice among them: x killed The
## Boss, y saved them. Both -1 when offline or Talo can't be reached.
static func count() -> Vector2i:
	var killed := await Online.get_stat_total(KILLED_STAT)
	var saved := await Online.get_stat_total(SAVED_STAT)
	if killed < 0.0 or saved < 0.0:
		return Vector2i(-1, -1)
	return Vector2i(roundi(killed), roundi(saved))
