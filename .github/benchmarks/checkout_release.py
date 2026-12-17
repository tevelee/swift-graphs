"""Build only version tags in the selected checkout's history."""

from pathlib import Path
import re
import subprocess
import sys


STABLE_TAG = re.compile(r"v?([0-9]+)\.([0-9]+)\.([0-9]+)")


def checkout(source, tag, destination):
    if not STABLE_TAG.fullmatch(tag):
        raise ValueError(f"Expected a stable version tag, got {tag!r}")
    git = ["git", "-C", str(source)]
    commit = subprocess.check_output(
        git + ["rev-parse", "--verify", "--quiet", f"refs/tags/{tag}^{{commit}}"], text=True).strip()
    if subprocess.run(git + ["merge-base", "--is-ancestor", commit, "HEAD"]).returncode:
        raise ValueError(f"{tag} is outside the selected revision's history")
    # Use the verified object even if the tag subsequently moves.
    subprocess.run(git + ["worktree", "add", "--quiet", "--detach", str(destination.resolve()), commit],
                   check=True)


if __name__ == "__main__":
    checkout(Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3]))
