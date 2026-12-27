"""Use the repository's API comparison to scope the SwiftSyntax experiment."""
from collections import Counter
import json
from pathlib import Path
import sys

sys.path.insert(0, ".github/api-diff")
from api_diff import compare_snapshots, snapshot, symbols

work = Path(".build/study")
if len(sys.argv) > 1:
    name = sys.argv[1]
    candidate = work / "candidate"
    directory = work / ("generated-" + name)
    directory.mkdir(exist_ok=True)
    for old in directory.glob("*.json"):
        old.unlink()
    directory.rmdir()
    if not (work / name / "baseline.json").exists():
        snapshot(Path.cwd(), work / name, [])
    snapshot(candidate, directory)
    edits, warnings, _ = compare_snapshots(work / name, directory)
    print(f"{name}: {len(edits)} public edits and {len(warnings)} digester diagnostics")
    for item in edits + list(warnings):
        print(item)
    sys.exit(bool(edits or warnings))

for name, flags in [("core", ["--disable-default-traits"]), ("full", ["--enable-all-traits"])]:
    if not (work / name / "baseline.json").exists():
        snapshot(Path.cwd(), work / name, flags)
core, before = symbols(work / "core", {})
full, after = symbols(work / "full", {})

def nominal_types(api):
    return {n for o, k, n in api if o == "Graphs" and k in {"swift.struct", "swift.enum", "swift.class", "swift.protocol"}}

def selectors(index):
    counts = Counter()
    for (owner, _, selector), count in (after[index] - before[index]).items():
        counts[owner + "." + selector] += count
    return counts

inventory = {
    "protocols": sorted(n for o, k, n in core if k == "conformance" and o == "DisabledAlgorithm"),
    "gated": sorted(nominal_types(full) - nominal_types(core)),
    "methods": selectors(0),
    "factories": selectors(1),
}
(work / "inventory.json").write_text(json.dumps(inventory, indent=2, sort_keys=True))
