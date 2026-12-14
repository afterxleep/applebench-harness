#!/usr/bin/env python3
"""Copy the runs behind a published report, with their per-request usage.

    stage-report-runs.py <report.json> <runs dir> <out dir>

Each run's result.json, metadata.json and adjudication.json are copied to
<out dir>/<run id>/, which `publish-report.sh` then publishes from; a run whose
directory has no result.json is taken from the report's own entry, which is
the full record with any adjudication applied. Runs
recorded before usage was kept per request get it from their own OpenCode
log (logs/agent-output.log), read the way the OpenCode adapter reads it, so a
long-context request is priced at its own rate. A run whose log does not add
up to the totals it recorded keeps its totals only, and is listed.

The run directories are never written.
"""
import json
import shutil
import sys
from pathlib import Path


def steps_from_log(path):
    steps = []
    for line in path.open(errors="ignore"):
        line = line.strip()
        if '"tokens"' not in line:
            continue
        try:
            value = json.loads(line)
        except ValueError:
            continue
        part = value.get("part") if isinstance(value.get("part"), dict) else {}
        tokens = part.get("tokens") or value.get("tokens")
        if not isinstance(tokens, dict):
            continue
        cache = tokens.get("cache") or {}
        steps.append({
            "input": tokens.get("input") or 0,
            "output": tokens.get("output") or 0,
            "reasoning": tokens.get("reasoning") or 0,
            "cache_read": cache.get("read") or 0,
            "cache_write": cache.get("write") or 0,
        })
    return steps


def main():
    if len(sys.argv) != 4:
        print(__doc__, file=sys.stderr)
        return 2
    report, runs, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    staged = with_steps = 0
    mismatched, no_log, from_report = [], [], []
    for run in json.loads(report.read_text())["runs"]:
        run_id = run["run_id"]
        source = runs / run_id
        target = out / run_id
        target.mkdir(exist_ok=True)
        for name in ("metadata.json", "adjudication.json"):
            if (source / name).exists():
                shutil.copy2(source / name, target / name)
        if (source / "result.json").exists():
            result = json.loads((source / "result.json").read_text())
        else:
            # A run archived only in its report: the report's entry is the
            # whole record, with any adjudication already applied.
            result = {key: value for key, value in run.items()}
            from_report.append(run_id)
        usage = result.setdefault("usage", {})
        log = source / "logs" / "agent-output.log"
        if not usage.get("steps") and log.exists():
            steps = steps_from_log(log)
            sums = {key: sum(step[key] for step in steps) for key in ("input", "output", "cache_read")}
            recorded = {
                "input": usage.get("input_tokens") or 0,
                "output": usage.get("output_tokens") or 0,
                "cache_read": usage.get("cache_read_tokens") or 0,
            }
            if steps and sums == recorded:
                usage["steps"] = steps
                usage["reasoning_tokens"] = sum(step["reasoning"] for step in steps)
                with_steps += 1
            else:
                mismatched.append(run_id)
        elif usage.get("steps"):
            with_steps += 1
        else:
            no_log.append(run_id)
        (target / "result.json").write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
        staged += 1
    print(f"Staged {staged} run(s) in {out}: {with_steps} priced per request.")
    for run_id in mismatched:
        print(f"  log does not match its recorded totals, priced from totals: {run_id}")
    for run_id in from_report:
        print(f"  record taken from the report: {run_id}")
    for run_id in no_log:
        print(f"  no log, priced from totals: {run_id}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
