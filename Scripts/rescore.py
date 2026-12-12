#!/usr/bin/env python3
"""Rescore every published report under fixed-v2.

Every task is worth 100 points; every end-to-end task (category composition)
is worth 500. The weights are a fixed rule and never depend on how other
models did, so publishing a model never changes another model's score:

    weight = 500 for an end-to-end task, 100 for every other task
    points = weight * similarity / 100 for a similarity-graded task (a row
             with a `similarity` value), else weight if passed, else 0
    score  = 100 * points earned / points available

The script writes the shared weights file, then recomputes each report's
headline score, per-category scores, per-configuration scores, and the
per-task face_value/points columns in both the Reports/ and site/ copies.
Raw pass rates and verdicts are left exactly as they were.

Usage:
  rescore.py            rescore from site/_data/benchmarks/*.csv
  rescore.py --self-test
"""
from __future__ import annotations

import csv
import io
import json
import sys as _sys, pathlib as _pl
_sys.path.insert(0, str(_pl.Path(__file__).resolve().parent))
import _paths
import math
import pathlib
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
BENCHMARKS = ROOT / "site/_data/benchmarks"
REPORTS = ROOT / "site/_data/reports"
ARCHIVE = _paths.reports_dir()
WEIGHTS_PATH = ROOT / "site/_data/task_weights.json"

SPECIFICATION = "fixed-v2"
TASK_POINTS = 100
END_TO_END_POINTS = 500
END_TO_END_CATEGORY = "composition"


def task_weight(category: str | None) -> int:
    return END_TO_END_POINTS if category == END_TO_END_CATEGORY else TASK_POINTS


def compute_weights(tables: dict[str, list[dict]]) -> dict[str, int]:
    weights: dict[str, int] = {}
    for rows in tables.values():
        for row in rows:
            weights[row["task"]] = task_weight(row.get("category"))
    return weights


def earned(row: dict, weight: int) -> int:
    """Points a row earns: its similarity share when it has one, else all or nothing."""
    if row.get("passed") != "true":
        return 0
    similarity = (row.get("similarity") or "").strip()
    if similarity:
        whole = math.floor(min(100.0, max(0.0, float(similarity))) + 0.5)
        return math.floor(weight * whole / 100 + 0.5)
    return weight


def score(rows: list[dict], weights: dict[str, int]) -> dict:
    points = available = scored = unscored = 0
    for row in rows:
        weight = weights.get(row["task"])
        if weight is None:
            unscored += 1
            continue
        scored += 1
        available += weight
        points += earned(row, weight)
    return {
        "specification": SPECIFICATION,
        "points": points,
        "available": available,
        "fraction_of_available": points / available if available else 0,
        "percentage": (points / available * 100) if available else 0,
        "scored_runs": scored,
        "unscored_runs": unscored,
    }


def rewrite_csv(path: pathlib.Path, weights: dict[str, int]) -> None:
    with path.open(newline="") as handle:
        reader = csv.DictReader(handle)
        rows = list(reader)
        fields = reader.fieldnames or []
    for row in rows:
        weight = weights.get(row["task"])
        row["face_value"] = str(weight) if weight is not None else ""
        row["points"] = str(earned(row, weight)) if weight is not None and row["passed"] == "true" else ""
    with path.open("w", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def rewrite_report(path: pathlib.Path, rows: list[dict], weights: dict[str, int]) -> None:
    document = json.loads(path.read_text())
    document["score"] = score(rows, weights)
    document["task_weights"] = dict(sorted(weights.items()))
    for category in document.get("categories", []):
        member = [row for row in rows if row.get("category") == category["category"]]
        category["score"] = score(member, weights)
    for configuration in document.get("configurations", []):
        member = [
            row for row in rows
            if row.get("model") == configuration.get("model")
        ]
        configuration["score"] = score(member, weights)
    path.write_text(json.dumps(document, indent=2, sort_keys=True, ensure_ascii=False) + "\n")


def self_test() -> int:
    failures = 0

    def check(given, expected, label):
        nonlocal failures
        if given != expected:
            failures += 1
            print(f"FAIL {label}: expected {expected}, got {given}")

    check(task_weight("ops"), 100, "standard task")
    check(task_weight(None), 100, "uncategorised task")
    check(task_weight("composition"), 500, "end-to-end task")
    weights = compute_weights({
        "m1": [{"task": "a", "category": "ops", "passed": "true"},
               {"task": "e", "category": "composition", "passed": "false"}],
        "m2": [{"task": "a", "category": "ops", "passed": "false"}],
    })
    check(weights, {"a": 100, "e": 500}, "weights ignore verdicts")
    alone = score([{"task": "a", "passed": "true"}, {"task": "e", "passed": "false"}], weights)
    check((alone["points"], alone["available"]), (100, 600), "score")
    check(earned({"passed": "true", "similarity": "82.4"}, 100), 82, "similarity share")
    check(earned({"passed": "false", "similarity": "82.4"}, 100), 0, "failed similarity task")
    check(earned({"passed": "true", "similarity": ""}, 400), 400, "all or nothing")

    with tempfile.TemporaryDirectory() as directory:
        report = pathlib.Path(directory) / "report.json"
        report.write_text(json.dumps({
            "score": {"specification": "complexity-v1"},
            "categories": [{"category": "ops", "score": {}}],
            "configurations": [{"model": "m", "score": {}}],
            "runs": [],
        }))
        rows = [{"task": "a", "category": "ops", "model": "m", "passed": "true"}]
        rewrite_report(report, rows, {"a": 150})
        published = json.loads(report.read_text())
        check(published["score"]["specification"], SPECIFICATION, "spec")
        check(published["score"]["points"], 150, "points")
        check(published["categories"][0]["score"]["available"], 150, "category available")
        check(published["configurations"][0]["score"]["points"], 150, "configuration points")
        check(published["task_weights"], {"a": 150}, "task_weights recorded")

        table = pathlib.Path(directory) / "table.csv"
        table.write_text("task,passed,face_value,points\na,true,7,7\n")
        rewrite_csv(table, {"a": 150})
        published_rows = list(csv.DictReader(io.StringIO(table.read_text())))
        check(published_rows[0]["face_value"], "150", "csv face value")
        check(published_rows[0]["points"], "150", "csv points")

    print("self-test:", "ok" if failures == 0 else f"{failures} failure(s)")
    return 1 if failures else 0


def main() -> int:
    if len(sys.argv) == 2 and sys.argv[1] == "--self-test":
        return self_test()
    if len(sys.argv) != 1:
        print(__doc__, file=sys.stderr)
        return 2

    slugs = sorted(path.stem for path in BENCHMARKS.glob("*.csv"))
    if not slugs:
        print("no published benchmark CSVs found", file=sys.stderr)
        return 1
    tables = {}
    for slug in slugs:
        with (BENCHMARKS / f"{slug}.csv").open(newline="") as handle:
            tables[slug] = list(csv.DictReader(handle))

    weights = compute_weights(tables)
    WEIGHTS_PATH.write_text(json.dumps(weights, indent=2, sort_keys=True) + "\n")
    # A static copy the site can serve: Jekyll renders _data for templates but
    # does not publish the file itself.
    (ROOT / "site/task_weights.json").write_text(
        json.dumps(weights, indent=2, sort_keys=True) + "\n"
    )
    print(f"weights for {len(weights)} tasks ({sum(w == END_TO_END_POINTS for w in weights.values())} end-to-end), {len(slugs)} published models -> {WEIGHTS_PATH.relative_to(ROOT)}")

    for slug in slugs:
        rewrite_csv(BENCHMARKS / f"{slug}.csv", weights)
        rows = tables[slug]
        if (REPORTS / f"{slug}.json").exists():
            rewrite_report(REPORTS / f"{slug}.json", rows, weights)
        if (ARCHIVE / f"{slug}.csv").exists():
            rewrite_csv(ARCHIVE / f"{slug}.csv", weights)
        if (ARCHIVE / f"{slug}.json").exists():
            rewrite_report(ARCHIVE / f"{slug}.json", rows, weights)
        result = score(rows, weights)
        passed = sum(row["passed"] == "true" for row in rows)
        print(f"  {slug}: {passed}/{len(rows)} passed, score {result['points']}/{result['available']} = {result['percentage']:.2f}%")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
