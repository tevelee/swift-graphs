"""Produce one API comparison per Swift test job and combine them on Linux."""

import argparse
import hashlib
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

import api_diff


def checksums(directory):
    return {path.name: hashlib.sha256(path.read_bytes()).hexdigest()
            for path in directory.glob("*.json")}


def valid(directory, key):
    try:
        manifest = json.loads((directory / "manifest").read_text())
        files = checksums(directory)
        return ({"baseline.json", "Graphs.symbols.json"} <= files.keys()
                and manifest == {"key": key, "files": files})
    except (OSError, ValueError):
        return False


def save(package, directory, key, traits):
    if directory.exists():
        shutil.rmtree(directory)
    api_diff.snapshot(package, directory, traits)
    (directory / "manifest").write_text(json.dumps({"key": key, "files": checksums(directory)}))


def run(trait, key, base, output, rebuild):
    # Only the test runner's temporary directory is used for the cache.
    cache = output / "api-baseline"
    flags = api_diff.TRAITS[trait][1]
    if not valid(cache, key):
        if base is None:
            save(Path.cwd(), cache, key, None)
        else:
            print(f"Building missing {trait} baseline at {base}", flush=True)
            with tempfile.TemporaryDirectory() as tmp:
                checkout = Path(tmp) / "base"
                subprocess.run(["git", "worktree", "add", "--detach", checkout, base], check=True)
                try:
                    save(checkout, cache, key, flags)
                finally:
                    subprocess.run(["git", "worktree", "remove", checkout], check=True)
    if base is None:
        return

    with tempfile.TemporaryDirectory() as tmp:
        candidate = Path(tmp) / "candidate"
        # A failed test step might have left an old module in the SwiftPM cache.
        api_diff.snapshot(Path.cwd(), candidate, flags if rebuild else None)
        edits, warnings = api_diff.compare_snapshots(cache, candidate)
    (output / f"{trait}.json").write_text(json.dumps({
        "trait": trait, "edits": edits, "warnings": warnings,
    }))


def load(directory):
    results = {}
    for trait, (name, _) in api_diff.TRAITS.items():
        data = json.loads((directory / f"{trait}.json").read_text())
        if data["trait"] != trait:
            raise ValueError(f"Expected {trait} API comparison")
        results[name] = [tuple(edit) for edit in data["edits"]], data["warnings"]
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(required=True, dest="command")
    capture = commands.add_parser("capture")
    capture.add_argument("trait", choices=api_diff.TRAITS)
    capture.add_argument("key")
    capture.add_argument("output", type=Path)
    capture.add_argument("--base")
    capture.add_argument("--rebuild", action="store_true")
    summary = commands.add_parser("report")
    summary.add_argument("--results", type=Path)
    summary.add_argument("--github-output", type=Path)
    args = parser.parse_args()
    if args.command == "capture":
        run(args.trait, args.key, args.base, args.output, args.rebuild)
    else:
        api_diff.report(load(args.results) if args.results else {}, args.github_output)


if __name__ == "__main__":
    main()
