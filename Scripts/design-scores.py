#!/usr/bin/env python3
"""Design fidelity per model, from the run directories.

For every run that has a `design` grader, takes that grader's recorded score
(0 to 100; a run whose app did not build or launch has 0), keeps the latest run
of each task per model, and prints each task's score and the mean.

Usage:
    design-scores.py [--runs-dir DIR] [--suite-file FILE] [--json]

The runs directory defaults the way every other script's does (see _paths.py).
With --suite-file, only the suite's tasks count and a task the model has not
run is shown as missing rather than averaged in.
"""
import argparse
import json
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import _paths  # noqa: E402


def suite_tasks(path):
    return re.findall(r"^\s*-\s*(\S+)\s*$", pathlib.Path(path).read_text(), re.MULTILINE)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--runs-dir")
    parser.add_argument("--suite-file")
    parser.add_argument("--json", action="store_true")
    arguments = parser.parse_args()

    runs_dir = pathlib.Path(arguments.runs_dir) if arguments.runs_dir else pathlib.Path(_paths.runs_dir())
    wanted = suite_tasks(arguments.suite_file) if arguments.suite_file else None

    # model -> task -> (run id, score); run ids sort by time, so the greatest wins.
    latest = {}
    for result_path in sorted(runs_dir.glob("*/result.json")):
        try:
            result = json.loads(result_path.read_text())
        except (OSError, ValueError):
            continue
        graders = [g for g in result.get("graders", []) if g.get("name") == "design"]
        if not graders:
            continue
        task = result.get("task")
        if wanted is not None and task not in wanted:
            continue
        agent = result.get("agent") or {}
        model = agent.get("model") or agent.get("id") or "unknown"
        score = graders[-1].get("score")
        score = float(score) if score is not None else 0.0
        run_id = result_path.parent.name
        tasks = latest.setdefault(model, {})
        if task not in tasks or run_id > tasks[task][0]:
            tasks[task] = (run_id, score)

    report = {}
    for model, tasks in sorted(latest.items()):
        names = wanted if wanted is not None else sorted(tasks)
        scored = {name: tasks[name][1] for name in names if name in tasks}
        report[model] = {
            "tasks": scored,
            "missing": [name for name in names if name not in tasks],
            "design_fidelity": round(sum(scored.values()) / len(scored), 1) if scored else None,
        }

    if arguments.json:
        json.dump(report, sys.stdout, indent=2)
        print()
        return 0
    if not report:
        print("No runs with a design grader under", runs_dir)
        return 0
    for model, entry in report.items():
        print(model)
        for name, score in entry["tasks"].items():
            print(f"  {name:<16} {score:5.1f}")
        for name in entry["missing"]:
            print(f"  {name:<16}   not run")
        if entry["design_fidelity"] is not None:
            print(f"  {'design fidelity':<16} {entry['design_fidelity']:5.1f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
