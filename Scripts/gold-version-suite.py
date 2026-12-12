#!/usr/bin/env python3
"""Writes the suite file for one version of the Gold Suite.

`Examples/Suites/gold.yaml` is the base and states its own `version:`. Each
later version is `Examples/Suites/versions/gold-<version>.yaml`, listing only
the tasks that version adds. The suite for a version is the base plus every
additions file up to and including it.

Usage:
    gold-version-suite.py --version 1.4 --out <file>   # write the suite
    gold-version-suite.py --list                        # known versions

Prints `base` when the version asked for is the base (nothing was written and
`gold.yaml` is the suite), or `added` when a suite file was written.
"""
from __future__ import annotations
import argparse
import os
import pathlib
import re
import sys


def key(version: str) -> tuple:
    return tuple(int(part) for part in version.split("."))


def tasks_of(path: pathlib.Path) -> list[str]:
    return re.findall(r"^\s*-\s*(\S+)\s*$", path.read_text(), re.MULTILINE)


def version_of(path: pathlib.Path) -> str | None:
    found = re.search(r'^version:\s*"?([0-9.]+)"?\s*$', path.read_text(), re.MULTILINE)
    return found.group(1) if found else None


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--version")
    parser.add_argument("--out")
    parser.add_argument("--list", action="store_true")
    arguments = parser.parse_args()

    taskset = pathlib.Path(os.environ.get("APPLEBENCH_TASKSET") or pathlib.Path(__file__).resolve().parents[1])
    base_path = taskset / "Examples/Suites/gold.yaml"
    base = version_of(base_path)
    if base is None:
        print(f"error: {base_path} does not state its version", file=sys.stderr)
        return 1
    additions = {}
    for path in sorted((taskset / "Examples/Suites/versions").glob("gold-*.yaml")):
        version = version_of(path)
        if version is None or path.name != f"gold-{version}.yaml":
            print(f"error: {path.name} must state version: \"{path.stem[5:]}\"", file=sys.stderr)
            return 1
        if key(version) <= key(base):
            print(f"error: {path.name} is not later than the base version {base}", file=sys.stderr)
            return 1
        additions[version] = path
    known = [base] + sorted(additions, key=key)

    if arguments.list:
        print(" ".join(known))
        return 0
    if arguments.version not in known:
        print(f"error: no Gold Suite version {arguments.version}; known versions: {', '.join(known)}", file=sys.stderr)
        return 2
    if arguments.version == base:
        print("base")
        return 0

    tasks = tasks_of(base_path)
    seen = set(tasks)
    for version in sorted(additions, key=key):
        if key(version) > key(arguments.version):
            break
        for task in tasks_of(additions[version]):
            if task in seen:
                print(f"error: {task} in gold-{version}.yaml is already in an earlier version", file=sys.stderr)
                return 1
            seen.add(task)
            tasks.append(task)
    missing = [task for task in tasks if not (taskset / "Examples/Tasks" / f"{task}.yaml").exists()]
    if missing:
        print(f"error: no task file for: {', '.join(missing)}", file=sys.stderr)
        return 1
    lines = [f"id: gold-{arguments.version}", f'name: "AppleBench · Gold {arguments.version}"', "tasks:"]
    lines += [f"  - {task}" for task in tasks]
    pathlib.Path(arguments.out).write_text("\n".join(lines) + "\n")
    print("added")
    return 0


if __name__ == "__main__":
    sys.exit(main())
