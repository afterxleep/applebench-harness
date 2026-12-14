#!/bin/bash
# Turns each fixture in Fixtures/ into a standalone local git repository under
# .applebench/fixtures/<name>, generating the Xcode project with XcodeGen.
# Example tasks reference these repositories via local paths.
#
# Each fixture's reference solution is copied to .applebench/solutions/<name>.patch
# — outside every agent checkout — so `applebench run <id> --agent solution`
# can prove the fixture is solvable without ever showing the fix to an agent.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"

# shellcheck source=Scripts/taskset.sh
. "$(dirname "$0")/taskset.sh"
dest="$root/.applebench/fixtures"
solutions="$root/.applebench/solutions"
withheld_root="$root/.applebench/withheld"
verification_manifest="$root/.applebench/verification-fixtures.txt"

if ! command -v xcodegen >/dev/null 2>&1; then
    echo "error: xcodegen is required (brew install xcodegen)" >&2
    exit 1
fi

# Every directory under Fixtures/. Optional filter:
#   ./Scripts/prepare-fixtures.sh BuildFixture StateFixture
if [ "$#" -gt 0 ]; then
    fixtures=("$@")
else
    fixtures=()
    for dir in "$taskset_fixtures"/*; do
        [ -d "$dir" ] || continue
        fixtures+=("$(basename "$dir")")
    done
fi

mkdir -p "$solutions"
rm -rf "$root/.applebench/verification"
manifest_staging="${verification_manifest}.tmp.$$"
: > "$manifest_staging"
trap 'rm -f "$manifest_staging"' EXIT

# On a full run, drop snapshots whose fixture no longer exists. A retired
# fixture otherwise lingers under .applebench/ forever, and the leak check
# has no authored source to judge it against.
if [ "$#" -eq 0 ] && [ -d "$dest" ]; then
    for snapshot in "$dest"/*/; do
        [ -d "$snapshot" ] || continue
        name="$(basename "$snapshot")"
        if [ ! -d "$taskset_fixtures/$name" ]; then
            echo "Removing retired snapshot $name..."
            rm -rf "$snapshot" "$solutions/$name.patch"
        fi
    done
fi

# A snapshot is only a benchmark item if the agent has to diagnose the defect.
# Stripping the authoring files does not strip a comment, so refuse to build a
# snapshot out of a fixture that names its own bug in shipped source.
if ! "$root/Scripts/check-fixture-leaks.sh" --sources-only "$taskset_fixtures" >/dev/null 2>&1; then
    echo "error: a fixture discloses its planted defect in shipped source." >&2
    "$root/Scripts/check-fixture-leaks.sh" --sources-only "$taskset_fixtures" >&2 || true
    exit 1
fi

for fixture in "${fixtures[@]}"; do
    src="$taskset_fixtures/$fixture"
    out="$dest/$fixture"
    if [ ! -d "$src" ]; then
        echo "error: no such fixture: Fixtures/$fixture" >&2
        exit 1
    fi
    echo "Preparing $fixture..."
    rm -rf "$out"
    mkdir -p "$out"
    cp -R "$src/." "$out/"

    # Whether this fixture's graded tests are withheld from the agent.
    isolate="$("$root/Scripts/fixture-isolation.py" "$fixture")"

    (
        cd "$out"
        # Xcode-app fixtures carry a project.yml; plain Swift packages don't.
        # A project.solution.yml, where present, is the fixed configuration the
        # solution patch was generated from — authoring only.
        if [ -f project.yml ]; then
            xcodegen generate --quiet

            # A fixture graded only on the built product declares no test
            # target, so there is nothing to withhold and this is a no-op.
            withheld=""
            if [ "$isolate" = "isolate" ]; then
                withheld="$("$root/Scripts/make-agent-spec.py" project.yml project.agent.yml)"
            fi

            if [ -n "$withheld" ]; then
                # Record only the fixture name. The tests remain exclusively
                # in the sealed task repository until the agent exits; the
                # runner fetches this exact fixture immediately before grading.
                printf '%s\n' "$fixture" >> "$manifest_staging"

                # Regenerate the project the agent receives, with no test
                # target in it at all.
                rm -rf "$fixture.xcodeproj"
                xcodegen generate --quiet --spec project.agent.yml
                for suite in Tests UITests; do
                    rm -rf "$suite"
                done
                echo "  withheld: $withheld"
            fi
            rm -f project.agent.yml

            # Tests-only: the agent keeps the full project, test targets
            # included, but none of the test files. Grading overlays the
            # sealed Tests/ and UITests/ and leaves the agent's project alone.
            if [ "$isolate" = "tests-only" ] && { [ -d Tests ] || [ -d UITests ]; }; then
                printf '%s tests-only\n' "$fixture" >> "$manifest_staging"
                rm -rf Tests UITests
                echo "  withheld (test files only)"
            fi
        fi
        # The reference solution lives outside every checkout.
        if [ -f solution.patch ]; then
            cp solution.patch "$solutions/$fixture.patch"
        else
            echo "  warning: Fixtures/$fixture/solution.patch is missing; the fixture cannot be proven solvable" >&2
            rm -f "$solutions/$fixture.patch"
        fi
        # The agent must see a normal, self-contained repository: no fixture
        # authoring files (project*.yml), no README (they describe the planted
        # bug), and no solution patch.
        # Pictures a design grader compares against but the agent never sees
        # live beside the solutions, outside every checkout.
        rm -rf "$withheld_root/$fixture"
        if [ -d Withheld ]; then
            mkdir -p "$withheld_root/$fixture"
            cp -R Withheld/. "$withheld_root/$fixture/"
        fi
        rm -rf .solution Withheld
        rm -f project.yml project.solution.yml README.md solution.patch withhold IMAGE-SOURCES.txt
        git init --quiet
        git add -A
        git -c user.email=fixtures@applebench.local -c user.name=AppleBench \
            commit --quiet -m "Fixture snapshot: $fixture"
    )
done

sort -u "$manifest_staging" > "$verification_manifest"
rm -f "$manifest_staging"
trap - EXIT

echo "Fixtures ready under $dest"
echo "Solutions ready under $solutions"
echo "Verification manifest ready at $verification_manifest"
