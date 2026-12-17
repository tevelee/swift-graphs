"""Check both trait surfaces against a published release from a separate checkout."""

import argparse
import json
import re
import sys
from collections import Counter
from pathlib import Path

import api_diff


COMPATIBILITY = Path(__file__).resolve().parents[2] / "Verification/Compatibility"


def reviews_for(directory, tag):
    if not re.fullmatch(r"v?[0-9]+\.[0-9]+\.[0-9]+", tag):
        raise ValueError(f"Expected a stable release tag, got {tag!r}")
    path = directory / f"{tag}.json"
    return json.loads(path.read_text()) if path.exists() else []


def check(trait, edits, warnings, reviews, clients):
    """Match exact changes, including overload multiplicity and replacement declarations."""
    declarations = Counter(map(tuple, edits))
    diagnostics = Counter(warnings)
    problems = []
    for review in reviews:
        client = review["client"]
        if not (review["reason"].strip() and review["migration"].strip() and client in clients):
            raise ValueError(f"Missing reason, migration or client test in review for {client!r}")
        if trait not in review["traits"]:
            continue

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


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tag")
    parser.add_argument("published", type=Path)
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()
    reviews = reviews_for(COMPATIBILITY, args.tag)
    if args.published.samefile(Path.cwd()):
        parser.error("Use a separate checkout of the published version")
    results = api_diff.compare(args.published.resolve(), Path.cwd())
    source = (COMPATIBILITY / "Client/Sources/Client/main.swift").read_text()
    clients = set(re.findall(r"^\s*func (\w+)\(\) \{", source, re.MULTILINE))
    clients &= set(re.findall(r"^\s*(\w+)\(\)$", source, re.MULTILINE))
    report = {}
    for trait, (name, _) in api_diff.TRAITS.items():
        edits, warnings, _ = results[name]
        problems = check(trait, edits, warnings, reviews, clients)
        report[trait] = dict(edits=edits, warnings=warnings, problems=problems)
        print(f"{args.tag} {trait}: {len(edits)} edits, {len(warnings)} diagnostics, {len(problems)} problems")
        for problem in problems:
            print(f"{trait}: {problem}", file=sys.stderr)
    args.report.write_text(json.dumps(dict(release=args.tag, traits=report), indent=2) + "\n")
    return int(any(result["problems"] for result in report.values()))


if __name__ == "__main__":
    sys.exit(main())
