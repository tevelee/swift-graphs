"""Name the unreleased changes in CHANGELOG.md and write the notes for a release."""

import argparse
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
import re
import subprocess
import sys


CHANGELOG = Path("CHANGELOG.md")
REPOSITORY = "https://github.com/tevelee/swift-graphs"
UNRELEASED = "## Unreleased"
# The workflow writes the link and date. "## 0.13.0" is enough when you name a version by hand.
VERSION = re.compile(r"## \[?([0-9]+\.[0-9]+\.[0-9]+)\]?(?:\(\S+\))?(?: - [0-9]{4}-[0-9]{2}-[0-9]{2})?(?: — (.+))?")
# GitHub rejects longer release notes.
NOTES_LIMIT = 125_000


@dataclass
class Section:
    version: str | None
    title: str | None
    body: str = ""

    @property
    def name(self):
        return f"{self.version} — {self.title}" if self.title else self.version

    @property
    def entries(self):
        return len(re.findall(r"^[-*] ", self.body, re.MULTILINE))


def parts(version):
    return tuple(map(int, version.split(".")))


def parse(text):
    """Split the changelog into its unreleased section and the versions, newest first."""
    sections = []
    code = False
    for number, line in enumerate(text.splitlines(), start=1):
        code ^= line.startswith("```")
        if code or not line.startswith("## "):
            if sections:
                sections[-1].body += line + "\n"
            continue
        match = VERSION.fullmatch(line.rstrip())
        if not sections:
            if line.rstrip() != UNRELEASED:
                raise ValueError(f"Line {number}: expected {UNRELEASED!r} before the first version, got {line!r}")
            sections.append(Section(None, None))
        elif not match:
            raise ValueError(f"Line {number}: expected a version such as '## 0.13.0 — Headline', got {line!r}. "
                             "Use ### for headings within a version")
        else:
            version, title = match.groups()
            newer = sections[-1].version
            if newer and parts(version) >= parts(newer):
                raise ValueError(f"Line {number}: {version} must come before {newer}")
            sections.append(Section(version, title))
    if len(sections) < 2:
        raise ValueError(f"Expected {UNRELEASED!r} and at least one version")
    for section in sections:
        section.body = section.body.strip()
    return sections


def name_version(text, version, title, date):
    """Move the unreleased entries under a version. Keep a version that an earlier attempt named."""
    unreleased, newest = parse(text)[:2]
    if version == newest.version:
        return text
    major, minor, patch = parts(newest.version)
    following = f"{major}.{minor}.{patch + 1}", f"{major}.{minor + 1}.0", f"{major + 1}.0.0"
    if version not in following:
        raise ValueError("Expected {}, {} or {} after {}, got {!r}".format(*following, newest.version, version))
    if not unreleased.entries:
        raise ValueError(f"{UNRELEASED!r} has no entries to release")
    heading = f"## [{version}]({REPOSITORY}/releases/tag/{version}) - {date}"
    if title.strip():
        heading += f" — {title.strip()}"
    return re.sub(rf"^{UNRELEASED} *$", lambda _: f"{UNRELEASED}\n\n{heading}", text, count=1, flags=re.MULTILINE)


def notes(text, pull_requests):
    """Write the notes for the newest version, followed by its pull requests if they fit."""
    _, newest, previous = parse(text)[:3]
    if not newest.entries:
        raise ValueError(f"{newest.version} has no entries")
    comparison = f"{REPOSITORY}/compare/{previous.version}...{newest.version}"
    result = f"{newest.body}\n\n[Full comparison with {previous.version}]({comparison})\n"
    details = f"\n<details>\n<summary>Pull requests</summary>\n\n{pull_requests.strip()}\n\n</details>\n"
    return result + details if len(result + details) <= NOTES_LIMIT else result


def late_entries(text, released):
    """Find versions that gained entries after their release.

    A PR from before a release can merge cleanly into the version that its entry's neighbors moved to.
    """
    versions = []
    for section in parse(text)[1:]:
        original = released(section.version)
        if original is None:
            continue
        before = next((old for old in parse(original) if old.version == section.version), None)
        if before and section.entries > before.entries:
            versions.append(section.version)
    return versions


def tagged_changelog(version):
    """Read the changelog that a version shipped with. The first releases had none."""
    result = subprocess.run(["git", "show", f"refs/tags/{version}:{CHANGELOG}"], capture_output=True, text=True)
    return result.stdout if result.returncode == 0 else None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("check", help="Check the headings and look for entries under published versions")
    name = commands.add_parser("name", help="Move the unreleased entries under a version")
    name.add_argument("version")
    name.add_argument("--title", default="", help="Headline of the release")
    commands.add_parser("newest", help="Print the newest version as workflow outputs")
    write = commands.add_parser("notes", help="Print the release notes for the newest version")
    write.add_argument("pull_requests", type=Path, help="List of merged pull requests")
    args = parser.parse_args()

    text = CHANGELOG.read_text()
    if args.command == "check":
        if late := late_entries(text, tagged_changelog):
            raise ValueError(f"New entries under published versions: {', '.join(late)}. Move them to {UNRELEASED!r}")
    elif args.command == "name":
        CHANGELOG.write_text(name_version(text, args.version, args.title, datetime.now(timezone.utc).date()))
    elif args.command == "newest":
        _, newest, previous = parse(text)[:3]
        print(f"version={newest.version}\nprevious={previous.version}\nname={newest.name}")
    else:
        print(notes(text, args.pull_requests.read_text()), end="")


if __name__ == "__main__":
    try:
        main()
    except ValueError as error:
        sys.exit(f"{CHANGELOG}: {error}")
