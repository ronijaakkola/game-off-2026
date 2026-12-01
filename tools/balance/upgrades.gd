extends RefCounted
## The research trees as the balance run's player reads them, and an upgrade by its id.


## Every upgrade the player can see, as the state a turn-by-turn player is shown: its id
## ("Tree#index"), cost, what it needs and does, its seats, its state, and whether the bus
## can research it at [param here].
static func rows(lab: ResearchLab, ledger: Ledger, here: Planet) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var research := lab.get_research()
	for tree: ResearchTree in lab.trees:
		for i: int in tree.upgrades.size():
			var upgrade := tree.upgrades[i]
			var state := research.get_state(upgrade, ledger.credits, ledger.get_research())
			if state == Research.State.HIDDEN or state == Research.State.SHUT:
				continue
			var seats := 0
			for modifier: StatModifier in upgrade.modifiers:
				if modifier.stat == BusStats.Type.SEATS:
					seats += roundi(modifier.amount)
			var requires: Array[String] = []
			for needs: Resource in upgrade.requires:
				requires.append("%s#%d" % [tree.title, tree.upgrades.find(needs)])
			(
				found
				. append(
					{
						"id": "%s#%d" % [tree.title, i],
						"tree": tree.title,
						"here": lab.can_research_at(here),
						"title": upgrade.title,
						"does": upgrade.description,
						"not_built": upgrade.description.contains("NOT IMPLEMENTED"),
						"credits": upgrade.credits,
						"points": upgrade.points,
						"requires": requires,
						"seats": seats,
						"state": (Research.State.find_key(state) as String).to_lower(),
					}
				)
			)
	return found


## The upgrade an id from [method rows] names, or null.
static func find(lab: ResearchLab, id: String) -> Upgrade:
	var parts := id.split("#")
	if parts.size() != 2:
		return null
	for tree: ResearchTree in lab.trees:
		if tree.title == parts[0]:
			var index := int(parts[1])
			return tree.upgrades[index] if index >= 0 and index < tree.upgrades.size() else null
	return null
