"""Map Swift symbol locations to GitHub's three-dot pull request diff."""

import hashlib
import re
import subprocess
from collections import defaultdict
from pathlib import PurePosixPath
from urllib.parse import quote, unquote, urlsplit


def location(symbol):
    """Discard runner-specific paths before sending changes to the report job."""
    info = symbol.get("location", {})
    path = unquote(urlsplit(info.get("uri", "")).path)
    _, marker, suffix = path.rpartition("/Sources/Graphs/")
    line = info.get("position", {}).get("line")
    if marker and suffix and isinstance(line, int) and line >= 0:
        return "Sources/Graphs/" + suffix, line + 1
    return None


def git(*args):
    return subprocess.check_output(["git", "-c", "core.quotePath=false", *args], text=True)


class DiffLinks:
    @classmethod
    def for_merge(cls, repo, number, merge):
        base, head = git("rev-parse", merge + "^1", merge + "^2").split()
        ancestor = git("merge-base", base, head).strip()

        def drift(a, b):
            return set(git("diff", "--no-renames", "--name-only", "-z", a, b).split("\0"))

        patch = git("diff", "--find-renames", "--no-ext-diff", "--no-color", "-U0",
                    ancestor, head, "--", "Sources/Graphs")
        return cls(repo, number, base, merge, head, patch, drift(ancestor, base), drift(head, merge))

    def __init__(self, repo, number, base, merge, head, patch, left_drift, right_drift):
        self.repo, self.number = repo, number
        self.base, self.merge, self.head = base, merge, head
        # The compared revisions are base and merge. GitHub displays merge-base and head.
        self.drift = {False: left_drift, True: right_drift}
        self.hunks = defaultdict(list)
        old = new = None
        for line in patch.splitlines():
            if line.startswith("diff --git "):
                old = new = None
            elif line.startswith("--- a/") and not old:
                old = line[6:].rstrip("\t")
            elif line.startswith("+++ b/") and not new:
                new = line[6:].rstrip("\t")
            elif line.startswith("@@ "):
                match = re.match(r"@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@", line)
                if match:
                    left, removed, right, added = match.groups()
                    for side, path, start, count in [(False, old, left, removed), (True, new, right, added)]:
                        if path and count != "0":
                            self.hunks[side, path].append((int(start), int(count or 1), new or old))

    def link(self, path, line, right):
        drift = path in self.drift[right]
        revision = (self.merge if drift else self.head) if right else self.base
        url = f"{self.repo}/blob/{revision}/{quote(path)}#L{line}"
        if not drift:
            for start, count, filename in self.hunks[right, path]:
                if start <= line < start + count:
                    digest = hashlib.sha256(filename.encode()).hexdigest()
                    side = "R" if right else "L"
                    url = f"{self.repo}/pull/{self.number}/files#diff-{digest}{side}{line}"
                    break
        label = PurePosixPath(path).name.replace("`", "").replace("\n", " ")
        return f"[`{label}:{line}`]({url})"
