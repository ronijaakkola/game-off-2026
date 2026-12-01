# /// script
# requires-python = ">=3.10"
# ///
"""Balance runs: the real game played headless by a scripted player, many seeds at once.

  uv run tools/balance.py run [--variants FILE] [--seeds N] [--minutes M] [--out DIR]
      Plays every variant on the same seeds and prints one table. A variants file is a
      JSON list of {"name", "policy", "overrides", "project"}: the policy is the scripted
      player's (tools/balance/player.gd at docks, tools/balance/calls.gd for quest calls:
      "quests" is "accept", "decline", "ignore" or "off", and tools/balance/gear.gd for the
      shield, the horn, Express drop-offs and capsules: "shield", "honk", "express" and
      "capsule_max_detour", and tools/balance/detour.gd for "ram_asteroids", the star
      systems whose asteroid fields it flies straight through), the overrides are exported
      numbers set without touching a file and where the run starts
      (tools/balance/overrides.gd: by default where a new run starts once the tutorial is
      over, or "after_tutorial": false for Ember with nothing researched), and "project" is
      another checkout to play, for a change to a constant. A variant with "promote_to"
      naming a star system ("Lyra") is promoted as in play until it works there, and the
      table adds rows for that system from the bus's arrival ("next: ..."); give it
      "overrides": {"mechanic": true} so research opens as in play. Without a file it
      plays the game as it is. tools/balance/every_system.json plays every star system, and
      tools/balance/late_research.json a bus with every upgrade, using what they give and not.
  uv run tools/balance.py play DIR [DECISION] [--seed N] [--minutes M] [--policy JSON]
      A game played turn by turn, one dock at a time, for a person or an agent. With no
      DECISION it starts the game in DIR (or shows where it stands). A DECISION is JSON:
      {"board": ["w1"], "research": ["Comfort#0"], "refuel": true, "next": "Terra"}.

The game is deterministic for a seed, so `play` replays the decisions so far each turn.
"""

import argparse
import json
import os
import statistics
import subprocess
import sys
import tempfile
import threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCENE = "res://tools/balance/run.tscn"
FPS = "30"


def godot() -> str:
    return os.environ.get("GODOT", "godot")


def is_error(line: str) -> bool:
    return "SCRIPT ERROR" in line or "Compile Error" in line


def newest(paths) -> float:
    return max((path.stat().st_mtime for path in paths), default=0.0)


def import_project(project: Path) -> None:
    """Imports a checkout whose scripts are newer than Godot's cache of them. A game
    run doesn't refresh the global class cache, so after a pull that adds a class_name,
    every script that names it fails to parse."""
    cache = project / ".godot"
    scripts = (path for path in project.rglob("*.gd") if cache not in path.parents)
    if newest(cache.glob("global_script_class_cache.cfg")) >= newest(scripts):
        return
    # The import's exit code can't be trusted (tools/check.py, godot()).
    subprocess.run([godot(), "--headless", "--path", str(project), "--import"],
                   capture_output=True, timeout=1800)
    # A cache with nothing to change is left as it was, so the next run would import again.
    (cache / "global_script_class_cache.cfg").touch()


def play_game(config: dict, project: Path = ROOT) -> None:
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as file:
        json.dump(config, file)
    process = subprocess.Popen(
        [godot(), "--headless", "--path", str(project), "--fixed-fps", FPS,
         "--scene", SCENE, "--", file.name],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
    )
    timer = threading.Timer(1800, process.kill)
    timer.start()
    stop = threading.Timer(2, process.kill)
    stopping = False
    lines = []
    try:
        for line in process.stdout:
            lines.append(line.rstrip())
            # A script that fails to load never ends the run: Godot would idle on forever.
            # A moment more, so the errors that follow the first are reported with it.
            if is_error(line) and not stopping:
                stopping = True
                stop.start()
        code = process.wait()
        # Each error with the "at:" line after it, so the message names the script and line.
        errors = [
            line + (f" {lines[i + 1].strip()}" if lines[i + 1:i + 2] and
                    lines[i + 1].strip().startswith("at:") else "")
            for i, line in enumerate(lines) if is_error(line)
        ]
        if errors:
            raise SystemExit("the run logged errors:\n" + "\n".join(errors[:10]))
        if code != 0:
            raise SystemExit(
                f"the run stopped with exit code {code}:\n" + "\n".join(lines[-10:])
            )
    finally:
        timer.cancel()
        stop.cancel()
        os.unlink(file.name)


def mean(values: list[float]) -> float:
    return statistics.fmean(values) if values else float("nan")


def share(rows: list, test) -> float:
    return 100.0 * sum(1 for row in rows if test(row)) / len(rows) if rows else float("nan")


def measured(report: dict, *keys: str) -> float:
    """A number a report holds under keys, or nan when it holds none: a report from an
    older checkout ("project") measured less, and nan says so where 0 would mislead."""
    value = report
    for key in keys:
        if not isinstance(value, dict) or key not in value:
            return float("nan")
        value = value[key]
    return float(value)


def calls_before_goals(report: dict) -> float:
    """How many calls rang before both goals were first met, or in the whole run when they
    never were. nan for a report with no call times."""
    times = report.get("quests", {}).get("call_times")
    if times is None:
        return float("nan")
    end = report["both_goals_at"] if report["both_goals_at"] > 0 else report["seconds"]
    return float(len([t for t in times if t <= end]))


def first_business(report: dict) -> int:
    """Which delivery, counted from 1, was the first Business passenger, or 0 with none."""
    for index, ride in enumerate(report["deliveries"]):
        if ride["type"] == "Business":
            return index + 1
    return 0


def at_time(series: list[dict], seconds: float, key: str) -> float:
    value = 0.0
    for row in series:
        if row["t"] <= seconds:
            value = row[key]
    return value


def summarize(reports: list[dict]) -> dict:
    """One variant's numbers over its seeds. Rides are pooled; the rest is a mean of runs."""
    rides = [ride for report in reports for ride in report["deliveries"]]
    business = [ride for ride in rides if ride["type"] == "Business"]
    minutes = mean([report["seconds"] / 60.0 for report in reports])
    row = {
        "delivered/min": mean([len(r["deliveries"]) for r in reports]) / minutes,
        "credits/min": mean([r["earned"] for r in reports]) / minutes,
        "unspent %": mean([100.0 * r["credits"] / max(r["earned"], 1) for r in reports]),
        "avg stars": mean([ride["stars"] for ride in rides]),
        "<=2* %": share(rides, lambda ride: ride["stars"] <= 2),
        "3* %": share(rides, lambda ride: ride["stars"] == 3),
        "4* %": share(rides, lambda ride: ride["stars"] == 4),
        "5* %": share(rides, lambda ride: ride["stars"] == 5),
        "ride s (median)": statistics.median([ride["ride"] for ride in rides]) if rides else 0,
        "requests/ride": mean([ride["requests"] for ride in rides]),
        "rides w/o request %": share(rides, lambda ride: ride["requests"] == 0),
        "requests/flight min": mean(
            [60.0 * r["requests"] / max(r["flight_seconds"], 1) for r in reports]
        ),
        "hand busy % of flight": mean(
            [100.0 * r["hand_seconds"] / max(r["flight_seconds"], 1) for r in reports]
        ),
        "request wait s": mean([r["request_seconds"] / max(r["requests"], 1) for r in reports]),
        "seats full %": mean(
            [100.0 * r["seat_seconds"] / max(r["capacity_seconds"], 1) for r in reports]
        ),
        "flying %": mean([100.0 * r["flight_seconds"] / r["seconds"] for r in reports]),
        "business %": share(rides, lambda ride: ride["type"] == "Business"),
        "business stars": mean([ride["stars"] for ride in business]),
        "avg stars at 10 rides": mean(
            [mean([ride["stars"] for ride in r["deliveries"][:10]]) for r in reports]
        ),
        "avg stars at 30 rides": mean(
            [mean([ride["stars"] for ride in r["deliveries"][:30]]) for r in reports]
        ),
        "deliveries goal at min": mean(
            [r["deliveries_goal_at"] / 60.0 for r in reports if r["deliveries_goal_at"] > 0]
        ),
        "rating goal at end %": share(
            reports, lambda r: r["recent_rating"] >= r["rating_goal"]
        ),
        "both goals met %": share(reports, lambda r: r["both_goals_at"] > 0),
        "both goals at min": mean(
            [r["both_goals_at"] / 60.0 for r in reports if r["both_goals_at"] > 0]
        ),
        "recent stars at end": mean([r["recent_rating"] for r in reports]),
        "first upgrade at min": mean(
            [r["upgrades"][0]["t"] / 60.0 for r in reports if r["upgrades"]]
        ),
        "upgrades at 5 min": mean([at_time(r["series"], 300, "upgrades") for r in reports]),
        "upgrades at 10 min": mean([at_time(r["series"], 600, "upgrades") for r in reports]),
        "upgrades at end": mean([len(r["upgrades"]) for r in reports]),
        "quick stops %": mean(
            [100.0 * measured(r, "quick_stops") / max(measured(r, "departures"), 1)
             for r in reports]
        ),
        "calls/10 min": mean(
            [600.0 * measured(r, "quests", "calls") / r["seconds"] for r in reports]
        ),
        "calls before both goals": mean([calls_before_goals(r) for r in reports]),
        "3+ calls before goals %": share(reports, lambda r: calls_before_goals(r) >= 3),
        "first Business at delivery": mean(
            [first_business(r) for r in reports if first_business(r) > 0]
        ),
        "quests taken": mean([measured(r, "quests", "accepted") for r in reports]),
        "quests done": mean([measured(r, "quests", "done") for r in reports]),
        "quests failed": mean([measured(r, "quests", "failed") for r in reports]),
        "quest credits %": mean(
            [100.0 * measured(r, "quests", "credits") / max(r["earned"], 1) for r in reports]
        ),
        "tows": mean([r["tows"] for r in reports]),
        "fuel credits/min": mean([measured(r, "fuel_credits") for r in reports]) / minutes,
        "overheats": mean([measured(r, "overheats") for r in reports]),
        "waiting at a dock": mean([r["waiting_at_dock"] for r in reports]),
        "nobody waiting at a dock %": mean(
            [100.0 * measured(r, "empty_docks") for r in reports]
        ),
        "empty seats leaving": mean([r["empty_seats_leaving"] for r in reports]),
        "seats at end": mean([r["seats"] for r in reports]),
        "points unspent %": mean(
            [100.0 * r["points"] / max(r["points_earned"], 1) for r in reports]
        ),
        "direct ride stars": mean([ride["stars"] for ride in rides if ride["stops"] == 0]),
        "1-2 stop ride stars": mean([ride["stars"] for ride in rides if ride["stops"] in (1, 2)]),
        "quest done rides": len([ride for ride in rides if ride.get("quest_done")]) / max(len(reports), 1),
        "quest done ride stars": mean([ride["stars"] for ride in rides if ride.get("quest_done")]),
        "quest done 5* %": share(
            [ride for ride in rides if ride.get("quest_done")], lambda ride: ride["stars"] == 5
        ),
        "pay % of fare": 100.0 * sum(ride["payout"] for ride in rides)
        / max(sum(ride["fare"] for ride in rides), 1),
        "returning %": share(rides, lambda ride: ride.get("returning", False)),
    }
    row.update(summarize_gear(reports, rides))
    row.update(summarize_promoted(reports))
    return row


def summarize_gear(reports: list[dict], rides: list[dict]) -> dict:
    """What the player did with the bus's gear (tools/balance/gear.gd): capsules collected,
    honks, Express drop-offs and the shield. nan for a report from before it was counted."""
    def per_10_min(*keys: str) -> float:
        return mean([600.0 * measured(r, "gear", *keys) / r["seconds"] for r in reports])
    return {
        "capsules/10 min": per_10_min("capsules"),
        "capsule credits %": mean(
            [100.0 * measured(r, "gear", "capsule_credits") / max(r["earned"], 1)
             for r in reports]
        ),
        "capsule points": mean([measured(r, "gear", "capsule_points") for r in reports]),
        "Tim's gadgets": mean(
            [len(r["gear"]["gadgets"]) if "gear" in r else float("nan") for r in reports]
        ),
        "honks/10 min": per_10_min("honks"),
        "honk joins/10 min": per_10_min("honk_joins"),
        "dropped off %": share(rides, lambda ride: ride.get("dropped", False)),
        "stops skipped/10 min": per_10_min("skipped_stops"),
        "shield up % of flight": mean(
            [100.0 * measured(r, "gear", "shield_seconds") / max(r["flight_seconds"], 1)
             for r in reports]
        ),
    }


def summarize_promoted(reports: list[dict]) -> dict:
    """The system a run with "promote_to" was promoted to last, from the moment the bus
    arrived there: nan for a run that never was."""
    arrived = [(r, r["systems"][-1]) for r in reports if r.get("systems")]
    rides = [ride for r, system in arrived for ride in r["deliveries"]
             if ride["t"] >= system["arrived"]]
    business = [ride for ride in rides if ride["type"] == "Business"]
    commuters = [ride for ride in rides if ride["type"] != "Business"]
    met = [(r, system) for r, system in arrived if system["goals_at"] >= 0]
    return {
        "promoted %": share(reports, lambda r: bool(r.get("systems"))),
        "promoted at min": mean([system["arrived"] / 60.0 for _, system in arrived]),
        "upgrades on arrival": mean(
            [len([u for u in r["upgrades"] if u["t"] < system["arrived"]])
             for r, system in arrived]
        ),
        "next: goals met %": share(arrived, lambda pair: pair[1]["goals_at"] >= 0),
        "next: goals in min": mean(
            [(system["goals_at"] - system["arrived"]) / 60.0 for _, system in met]
        ),
        "next: rides/min": mean(
            [len([d for d in r["deliveries"] if d["t"] >= system["arrived"]])
             / max((r["seconds"] - system["arrived"]) / 60.0, 0.01) for r, system in arrived]
        ),
        "next: avg stars": mean([ride["stars"] for ride in rides]),
        "next: towed rides %": share(rides, lambda ride: ride.get("towed", False)),
        "next: stars untowed": mean([ride["stars"] for ride in rides if not ride.get("towed")]),
        "next: commuter stars": mean([ride["stars"] for ride in commuters]),
        "next: business stars": mean([ride["stars"] for ride in business]),
        "next: business %": share(rides, lambda ride: ride["type"] == "Business"),
        "next: 5* %": share(rides, lambda ride: ride["stars"] == 5),
        "next: returning %": share(rides, lambda ride: ride.get("returning", False)),
        "next: tows/10 min": mean(
            [600.0 * len([t for t in r.get("tow_times", []) if t >= system["arrived"]])
             / max(r["seconds"] - system["arrived"], 1.0) for r, system in arrived]
        ),
        "before: tows/10 min": mean(
            [600.0 * len([t for t in r.get("tow_times", []) if t < system["arrived"]])
             / max(system["arrived"], 1.0) for r, system in arrived]
        ),
        "next: recent at end": mean([r["recent_rating"] for r, _ in arrived]),
        "next: recent>=4 at end %": share(arrived, lambda pair: pair[0]["recent_rating"] >= 4.0),
    }


def print_table(table: dict[str, dict]) -> None:
    names = list(table)
    keys = list(next(iter(table.values())))
    width = max(len(key) for key in keys)
    print(" " * width + "".join(f"{name:>16}" for name in names))
    for key in keys:
        print(f"{key:<{width}}" + "".join(f"{table[name][key]:>16.2f}" for name in names))


def command_run(args: argparse.Namespace) -> None:
    variants = [{"name": "as it is"}]
    if args.variants:
        variants = json.loads(Path(args.variants).read_text())
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    jobs = []
    for variant in variants:
        for seed in range(1, args.seeds + 1):
            path = out / f"{variant['name'].replace(' ', '_')}_{seed}.json"
            config = {
                "seed": seed,
                "minutes": variant.get("minutes", args.minutes),
                "out": str(path.resolve()),
                "policy": variant.get("policy", {}),
                "overrides": variant.get("overrides", {}),
            }
            if "promote_to" in variant:
                config["promote_to"] = variant["promote_to"]
            jobs.append((variant, path, config))
    for project in {str(variant.get("project", ROOT)) for variant in variants}:
        import_project(Path(project))
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        list(pool.map(
            lambda job: play_game(job[2], Path(job[0].get("project", ROOT))), jobs
        ))
    table = {}
    for variant in variants:
        reports = [json.loads(path.read_text()) for owner, path, _ in jobs if owner is variant]
        table[variant["name"]] = summarize(reports)
    print(f"{args.seeds} seeds, {args.minutes:g} minutes each")
    print_table(table)
    (out / "summary.json").write_text(json.dumps(table, indent=2))


def show_state(state: dict) -> None:
    if state.get("done"):
        print("The game is over. See report.json in the game's folder.")
        return
    fuel = state["fuel"]
    print(f"=== Decision {state['decision']}: docked at {state['planet']}, "
          f"{state['time']} s of {state['ends_at']} s played ===")
    for line in state["news"]:
        print(f"  * {line}")
    print(f"Credits {state['credits']}. Research points: {state['points']}.")
    print(f"Rating (last 10 rides) {state['rating']} stars, all-time {state['average_rating']}; "
          f"{state['delivered']} delivered.")
    print(f"Fuel {fuel['fuel']}/{fuel['capacity']} (flies {fuel['range']} units); "
          f"filling up here costs {fuel['fill_costs']} credits.")
    print(f"On board ({len(state['on_board'])} of {state['seats']} seats):")
    for p in state["on_board"]:
        print(f"  - {p['name']} ({p['type']}, {p['race'].lower()}) to {p['to']}: happiness "
              f"{p['happiness']}/100, would rate {p['stars_now']:g} stars and pay "
              f"{p['pays_now']} now (fare {p['fare']}; expected a {p['expected_seconds']} s ride)"
              + (f"; quest: {p['quest']}" if p["quest"] else ""))
    print("Waiting here:" if state["waiting"] else "Nobody waits here.")
    for p in state["waiting"]:
        print(f"  - {p['id']}: {p['name']} ({p['type']}, {p['race'].lower()}) to {p['to']}, "
              f"{p['distance']} units away: fare {p['fare']}, direct trip {p['trip_seconds']} s, "
              f"expects {p['expected_seconds']} s")
    print("Planets:")
    for planet in state["planets"]:
        if planet["here"]:
            continue
        extras = []
        if "waiting" in planet:
            extras.append(f"{planet['waiting']} waiting")
        if planet["research"]:
            extras.append("can research here")
        print(f"  - {planet['name']}: {planet['distance']} units, about "
              f"{planet['flight_seconds']} s; full tank costs {planet['full_tank_costs']}"
              + (" (" + ", ".join(extras) + ")" if extras else ""))
    print("Upgrades (researched only while docked at a planet with a lab, or anywhere with "
          "the Remote terminal):")
    for upgrade in state["upgrades"]:
        if upgrade["state"] in ("researched", "locked"):
            continue
        print(f"  - {upgrade['id']} {upgrade['title']} ({upgrade['state']}): "
              f"{upgrade['credits']} credits + {upgrade['points']} points. {upgrade['does']}")
    done = [u["title"] for u in state["upgrades"] if u["state"] == "researched"]
    print("Researched so far: " + (", ".join(done) if done else "nothing"))


def command_play(args: argparse.Namespace) -> None:
    folder = Path(args.dir)
    folder.mkdir(parents=True, exist_ok=True)
    game_path = folder / "game.json"
    if game_path.exists():
        game = json.loads(game_path.read_text())
    else:
        game = {"seed": args.seed, "minutes": args.minutes, "decisions": [],
                "policy": json.loads(args.policy), "overrides": json.loads(args.overrides),
                "project": args.project}
    if args.decision:
        decision = json.loads(args.decision)
        if not isinstance(decision, dict) or not decision.get("next"):
            raise SystemExit('A decision needs "next": the planet to fly to.')
        game["decisions"].append(decision)
    config = dict(game, out=str((folder / "report.json").resolve()),
                  state_out=str((folder / "state.json").resolve()))
    import_project(Path(game.get("project") or ROOT))
    play_game(config, Path(game.get("project") or ROOT))
    game_path.write_text(json.dumps(game, indent=1))
    show_state(json.loads((folder / "state.json").read_text()))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    run = commands.add_parser("run")
    run.add_argument("--variants")
    run.add_argument("--seeds", type=int, default=8)
    run.add_argument("--minutes", type=float, default=15.0)
    run.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    run.add_argument("--out", default=str(ROOT / "build" / "balance"))
    play = commands.add_parser("play")
    play.add_argument("dir")
    play.add_argument("decision", nargs="?")
    play.add_argument("--seed", type=int, default=1)
    play.add_argument("--minutes", type=float, default=12.0)
    play.add_argument("--policy", default="{}")
    play.add_argument("--overrides", default="{}")
    play.add_argument("--project", default="")
    args = parser.parse_args()
    {"run": command_run, "play": command_play}[args.command](args)


if __name__ == "__main__":
    sys.exit(main())
