"""Select stable tags by semantic version, independent of publication order."""

import os
import re
import sys


def version(tag):
    match = re.fullmatch(r"v?([0-9]+)\.([0-9]+)\.([0-9]+)", tag)
    if not match:
        raise ValueError(f"Expected a stable version tag, got {tag!r}")
    return tuple(map(int, match.groups()))


def select_pair(published, candidate=None):
    tags = {}
    for tag in published:
        if not re.fullmatch(r"v?[0-9]+\.[0-9]+\.[0-9]+", tag):
            continue
        key = version(tag)
        if key in tags and tags[key] != tag:
            raise ValueError(f"Multiple tags for the same version: {tag} and {tags[key]}")
        tags[key] = tag
    if candidate is None:
        if not tags:
            raise ValueError("No stable releases found")
        candidate = tags[max(tags)]
    current = version(candidate)
    previous = [key for key in tags if key < current]
    if not previous:
        raise ValueError(f"No published release before {candidate}")
    return tags[max(previous)], candidate


if __name__ == "__main__":
    base, head = select_pair(sys.stdin.read().splitlines(), os.getenv("CANDIDATE_TAG") or None)
    print(f"base={base}")
    print(f"head={head}")
