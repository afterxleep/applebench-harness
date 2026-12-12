#!/usr/bin/env python3
"""Check the built scores API against the data and leaderboard it publishes.

Usage: check-api.py <built-site-dir>

The API is generated from site/_data at build time. This pins it to the same
reports and the same ranking the homepage leaderboard shows, so the two can
never disagree silently.
"""

import json
import re
import sys
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "site" / "_data"
SITE_URL = "https://applebench.dev"


def fail(message):
    print(f"check-api: {message}", file=sys.stderr)
    sys.exit(1)


def load_json(path):
    if not path.is_file():
        fail(f"{path} missing")
    try:
        return json.loads(path.read_text())
    except json.JSONDecodeError as error:
        fail(f"{path} is not valid JSON: {error}")


def leaderboard_slugs(site):
    # The first leaderboard on the results page is the AppleBench score ranking.
    html = (site / "benchmarks" / "index.html").read_text()
    block = re.search(r'class="bars bars--leaderboard">(.*?)</figure>', html, re.S)
    if not block:
        fail("score leaderboard not found in benchmarks/index.html")
    return re.findall(r'class="bar-row__label"[^>]*>\s*<a href="[^"]*/benchmarks/([^/"]+)/"', block.group(1))


def close(a, b):
    return a == b if not isinstance(a, float) and not isinstance(b, float) else abs(a - b) < 1e-9


def check_model(entry, where):
    slug = entry["slug"]
    report = json.loads((DATA / "reports" / f"{slug}.json").read_text())
    config = report["configurations"][0]
    expected = {
        "passed": report["passed"],
        "total": len(report["runs"]),
        "pass_rate": report["completion_rate"],
        "total_cost_usd": config["total_cost_usd"],
        "cost_per_solved_task_usd": config["cost_per_solved_task_usd"],
        "median_duration_seconds": config["median_duration_seconds"],
    }
    for key, value in expected.items():
        if key not in entry or not close(entry[key], value):
            fail(f"{where}: {slug} {key} is {entry.get(key)!r}, report says {value!r}")
    for key in ("points", "available", "percentage"):
        if not close(entry["score"][key], report["score"][key]):
            fail(f"{where}: {slug} score.{key} is {entry['score'][key]!r}, report says {report['score'][key]!r}")
    if "openrouter/" in entry["name"]:
        fail(f"{where}: {slug} name exposes the routing gateway: {entry['name']!r}")
    if not entry["model"] or "/" not in entry["model"]:
        fail(f"{where}: {slug} model is not a provider-qualified id: {entry['model']!r}")
    return report


def main():
    if len(sys.argv) != 2:
        fail("usage: check-api.py <built-site-dir>")
    site = Path(sys.argv[1]).resolve()
    scores = load_json(site / "api" / "v1" / "scores.json")

    ranked = [m["slug"] for m in scores["models"]]
    board = leaderboard_slugs(site)
    if not board:
        fail("leaderboard lists no models")
    if ranked != board:
        fail(f"API order {ranked} differs from leaderboard {board}")
    if [m["rank"] for m in scores["models"]] != sorted(m["rank"] for m in scores["models"]):
        fail("ranks are not ascending")

    for entry in scores["models"]:
        check_model(entry, "scores.json")
        prefix = f"{SITE_URL}/api/v1/models/"
        if not entry["url"].startswith(prefix):
            fail(f"{entry['slug']} url {entry['url']!r} is not under {prefix}")
        detail_path = site / "api" / "v1" / "models" / entry["url"][len(prefix):]
        detail = load_json(detail_path)
        report = check_model(detail, detail_path.name)
        cats = {c["category"]: c for c in detail["categories"]}
        for source in report["categories"]:
            got = cats.get(source["category"])
            if not got or got["passed"] != source["passed"] or got["total"] != source["total"]:
                fail(f"{detail_path.name}: category {source['category']} does not match the report")

    print(f"ok: {len(ranked)} models")


if __name__ == "__main__":
    main()
