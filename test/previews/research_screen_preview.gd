extends Node
## The solar system with the research screen open on every stage and plenty to pay with,
## for capturing the upgrades' icons on their tiles. With "researched" after `--`, every
## upgrade is researched, so each icon shows on its tree's filled tile. With "sealed", only the
## first stage is open, so the later stages' tiles show as silhouettes.


func _ready() -> void:
	var system := $SolarSystem as SolarSystem
	var lab := system.get_node(^"ResearchLab") as ResearchLab
	var research := lab.get_research()
	research.open()
	if "sealed" not in OS.get_cmdline_user_args():
		for stage: int in Research.STAGES:
			research.open_next_stage()
	system.get_ledger().credits = 100000
	system.get_ledger().earn_research(300)
	if "researched" in OS.get_cmdline_user_args():
		for tree: ResearchTree in lab.trees:
			for upgrade: Upgrade in tree.upgrades:
				research.research(upgrade)
	lab.open_screen()
