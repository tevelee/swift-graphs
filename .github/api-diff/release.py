"""Check Core, default and Full against a published release from a separate checkout."""

import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path

import api_diff
import snapshots


CONFIGURATIONS = {**api_diff.TRAITS, "core": ("Core", ["--disable-default-traits"])}
COMPATIBILITY = Path(__file__).resolve().parents[2] / "Verification/Compatibility"


def reviews_for(directory, tag):
    if not re.fullmatch(r"v?[0-9]+\.[0-9]+\.[0-9]+", tag):
        raise ValueError(f"Expected a stable release tag, got {tag!r}")
    path = directory / f"{tag}.json"
    return json.loads(path.read_text()) if path.exists() else []


def renames_for(reviews):
    """The types that each configuration compares under a new name."""
    result = {trait: {} for trait in CONFIGURATIONS}
    for review in reviews:
        for old, new in review.get("renames", {}).items():
            if not all(isinstance(name, str) and all(part.strip() for part in name.split(".")) for name in (old, new)):
                raise ValueError(f"Invalid type rename: {old!r} -> {new!r}")
            for trait in review["traits"]:
                if trait not in result:
                    raise ValueError(f"Unknown configuration: {trait!r}")
                previous = result[trait].setdefault(old, new)
                if previous != new:
                    raise ValueError(f"Conflicting {trait} renames for {old}: {previous} and {new}")
    return result


def completed_clients(directory, trait):
    """Apply the same checks to downloaded logs as to fresh compiler runs."""
    logs = [directory / f"{trait}-{side}.log" for side in ("release", "candidate")]
    result = subprocess.run(["awk", "-v", f"trait={trait}", "-f", COMPATIBILITY / "verified-clients.awk", *logs],
                            capture_output=True, text=True)
    if result.returncode:
        raise ValueError(result.stderr.strip())
    return set(result.stdout.splitlines())


def run_clients(tag, published, directory):
    for trait in CONFIGURATIONS:
        subprocess.run([COMPATIBILITY / "check-clients", published, Path.cwd(), trait],
                       env=dict(os.environ, CLIENT_RESULTS=str(directory), RELEASE_TAG=tag), stdout=sys.stderr, check=True)


def check(trait, edits, warnings, reviews, clients):
    """Match exact changes, including overload multiplicity and replacement declarations."""
    declarations = Counter(map(tuple, edits))
    diagnostics = Counter(warnings)
    problems = []
    for review in reviews:
        client = review["client"]
        if not (review["reason"].strip() and review["migration"].strip() and client.strip()):
            raise ValueError(f"Missing reason, migration or client test in review for {client!r}")
        traits = review["traits"]
        if not isinstance(traits, list) or not traits or any(name not in CONFIGURATIONS for name in traits):
            raise ValueError(f"Unknown or missing traits for {client!r}: {traits!r}")
        if trait not in traits:
            continue
        if client not in clients:
            raise ValueError(f"{trait} review requires {client!r} to finish on both release and candidate")

        expected = Counter(map(tuple, review["edits"]))
        messages = Counter(review["warnings"])
        # A series of PRs can land in either order. Only activate a group when
        # a removal, change or warning occurs. Then require the entire move.
        if not (messages & diagnostics) and not any(old for _, old, _ in expected & declarations):
            continue
        if expected - declarations or messages - diagnostics:
            problems.append(f"Incomplete change for {client}. Missing {list((expected - declarations).elements())} "
                            f"{list((messages - diagnostics).elements())}")
        declarations -= expected
        diagnostics -= messages

    problems.extend(f"Unreviewed change on {owner}: {old} -> {new or '(removed)'}"
                    for owner, old, new in declarations.elements() if old)
    problems.extend(f"Unreviewed diagnostic: {warning}" for warning in diagnostics.elements())
    return problems


def manifest(package):
    return json.loads(subprocess.check_output(["swift", "package", "dump-package"], cwd=package))


def trait_changes(published, candidate):
    """Clients can request any named trait, including combinations never built by the declaration jobs."""
    def dependencies(package):
        traits = {trait["name"]: set(trait["enabledTraits"]) for trait in package["traits"]}
        traits.setdefault("default", set())
        return traits

    def enabled(traits, name):
        seen = set()
        pending = [name]
        while pending:
            current = pending.pop()
            if current not in seen:
                seen.add(current)
                pending.extend(traits[current])
        return seen

    before, after = dependencies(published), dependencies(candidate)
    warnings = [f"SwiftPM trait {name} was removed" for name in sorted(before.keys() - after.keys())]
    for name in sorted(before.keys() & after.keys()):
        # A removed name already has its own diagnostic. Check the surviving
        # names even when a different chain of traits now enables them.
        lost = enabled(before, name) - enabled(after, name)
        for dependency in sorted(lost & after.keys()):
            warnings.append(f"SwiftPM trait {name} no longer enables {dependency}")
    return warnings


def deployment_changes(published, candidate):
    """SwiftPM checks deployment targets after resolving dependency versions."""
    def minimums(package):
        return {p["platformName"]: p["version"] for p in package["platforms"]}

    def version(value):
        parts = tuple(map(int, value.split(".")))
        return parts + (0,) * (3 - len(parts))

    before, after = minimums(published), minimums(candidate)
    warnings = []
    for platform in sorted(before.keys() | after.keys()):
        # An implicit minimum depends on the SDK. Review switches to or from it.
        old, new = before.get(platform), after.get(platform)
        if old and new and version(new) <= version(old):
            continue
        warnings.append(f"Minimum deployment target for {platform} changed from "
                        f"{old or 'implicit'} to {new or 'implicit'}")
    return warnings


def product_changes(published, candidate):
    """Clients name library products even when the underlying modules still build."""
    def libraries(package):
        return {p["name"] for p in package["products"] if "library" in p["type"]}

    return [f"SwiftPM library product {name} was removed"
            for name in sorted(libraries(published) - libraries(candidate))]


def client_manifest_changes(directory, reported):
    """Check the manifests SwiftPM actually selected on the client compilers."""
    versions = {path.name.split("-")[0] for side in ("release", "candidate")
                for path in directory.glob(f"*-{side}.json")}
    if not versions:
        raise ValueError(f"No client manifests in {directory}")
    warnings = []
    for version in sorted(versions):
        before = json.loads((directory / f"{version}-release.json").read_text())
        after = json.loads((directory / f"{version}-candidate.json").read_text())
        changes = deployment_changes(before, after) + product_changes(before, after)
        warnings.extend(f"Swift {version}: {change}" for change in changes if change not in reported)
    return warnings


def compare(published, baselines, key, renames=None, *, client_manifests=None):
    """Keep release snapshots separate by trait and library, including the diagram API on macOS."""
    def compare_module(module, base, flags, moves=None):
        if not snapshots.valid(base, key, module):
            base.parent.mkdir(parents=True, exist_ok=True)
            snapshots.save(published, base, key, flags, module)
        with tempfile.TemporaryDirectory() as work:
            candidate = Path(work) / "candidate"
            api_diff.snapshot(Path.cwd(), candidate, flags, module)
            return api_diff.compare_snapshots(base, candidate, renames=moves, module=module)

    # Check the published tree only. Losing the target on the candidate must fail the build.
    diagrams = sys.platform == "darwin" and (published / "Sources/GraphsSwiftUI").is_dir()
    before, after = manifest(published), manifest(Path.cwd())
    targets = deployment_changes(before, after)
    full_only = trait_changes(before, after) + product_changes(before, after)
    if client_manifests is not None:
        full_only.extend(client_manifest_changes(client_manifests, targets + full_only))
    results = {}
    for trait, (name, flags) in CONFIGURATIONS.items():
        edits, warnings, summary = compare_module("Graphs", baselines / trait, flags, (renames or {}).get(trait))
        if diagrams:
            changes, diagnostics, _ = compare_module("GraphsSwiftUI", baselines / "GraphsSwiftUI" / trait, flags)
            # Existing reviews and renames address Graphs. Keep identical names in the two products distinct.
            for owner, old, new in changes:
                qualified = owner if owner == "GraphsSwiftUI" else f"GraphsSwiftUI.{owner}"
                edits.append((qualified, old, new))
            warnings.extend(f"GraphsSwiftUI: {message}" for message in diagnostics)
        # The Full client runs on every supported compiler.
        results[name] = edits, warnings + targets + (full_only if trait == "full" else []), summary
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tag")
    parser.add_argument("published", type=Path)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--client-results", type=Path,
                        help="Reuse the Swift 6.3 client logs from this workflow run instead of rebuilding")
    parser.add_argument("--client-manifests", type=Path,
                        help="Also compare deployment targets and library products recorded by each Full client job")
    parser.add_argument("--baselines", nargs=2, metavar=("DIRECTORY", "KEY"),
                        help="Save the release's snapshots and reuse those with the same key")
    args = parser.parse_args()
    reviews = reviews_for(COMPATIBILITY, args.tag)
    renames = renames_for(reviews)
    if args.published.samefile(Path.cwd()):
        parser.error("Use a separate checkout of the published version")
    with tempfile.TemporaryDirectory() as work:
        directory = args.client_results or Path(work)
        if args.client_results is None:
            run_clients(args.tag, args.published.resolve(), directory)
        completed = {trait: completed_clients(directory, trait) for trait in CONFIGURATIONS}
        baselines, key = args.baselines or (Path(work) / "baselines", "local")
        results = compare(args.published.resolve(), Path(baselines), key, renames,
                          client_manifests=args.client_manifests)
    report = {}
    for trait, (name, _) in CONFIGURATIONS.items():
        edits, warnings, _ = results[name]
        problems = check(trait, edits, warnings, reviews, completed[trait])
        report[trait] = dict(edits=edits, warnings=warnings, problems=problems, clients=sorted(completed[trait]))
        print(f"{args.tag} {trait}: {len(edits)} edits, {len(warnings)} diagnostics, {len(problems)} problems")
        for problem in problems:
            print(f"{trait}: {problem}", file=sys.stderr)
    args.report.write_text(json.dumps(dict(release=args.tag, traits=report), indent=2) + "\n")
    return int(any(result["problems"] for result in report.values()))


if __name__ == "__main__":
    sys.exit(main())
