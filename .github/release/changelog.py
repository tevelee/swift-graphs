"""Name the unreleased changes in CHANGELOG.md, tell readers to install that version and write its release notes."""

import argparse
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path
import re
import subprocess
import sys


CHANGELOG = Path("CHANGELOG.md")
# Each of these shows how to depend on the newest version.
GUIDES = [Path("README.md"), *(Path("Sources/Graphs/Graphs.docc") / name for name in ["GettingStarted.md", "Concepts/Architecture.md"])]
REQUIREMENT = re.compile(r'(\.upToNextMinor\(from: ")([^"]*)("\))')
REPOSITORY = "https://github.com/tevelee/swift-graphs"
UNRELEASED = "## Unreleased"
# "## 0.13.0" and "## 0.13.0 — Headline" also name a version. The name command adds a link and the date.
VERSION = re.compile(r"## \[?([0-9]+\.[0-9]+\.[0-9]+)\]?(?:\(\S+\))?(?: - [0-9]{4}-[0-9]{2}-[0-9]{2})?(?: — (.+))?")
# GitHub rejects longer release notes.
NOTES_LIMIT = 125_000


@dataclass
class Section:
    version: str | None
    title: str | None
    body: str = ""
    bullets: list[str] = field(default_factory=list)
    categories: list[str] = field(default_factory=list)

    @property
    def name(self):
        return f"{self.version} — {self.title}" if self.title else self.version

    @property
    def entries(self):
        return len(self.bullets)

    def check_duplicates(self):
        """A union merge can silently repeat a whole list item or split one category in two."""
        for kind, items in (("entry", self.bullets), ("category", self.categories)):
            seen = set()
            for item in items:
                if item in seen:
                    raise ValueError(f"Duplicate {kind} under {self.version or UNRELEASED}: {item}")
                seen.add(item)


def following(version):
    """List the versions that can come after this one."""
    major, minor, patch = map(int, version.split("."))
    return [f"{major}.{minor}.{patch + 1}", f"{major}.{minor + 1}.0", f"{major + 1}.0.0"]


def parse(text):
    """Split the changelog into its unreleased section and the versions, newest first."""
    sections = []
    code = False
    lines = text.splitlines()
    for number, line in enumerate(lines, start=1):
        code ^= line.startswith("```")
        if code or not line.startswith("## "):
            if sections:
                sections[-1].body += line + "\n"
                if not code and (category := re.fullmatch(r"### +(Changed|Added|Fixed|Performance) *", line)):
                    sections[-1].categories.append(category[1])
                if not code and line.startswith(("- ", "* ")):
                    # Include indented continuations and sublists when comparing entries.
                    end = number
                    while end < len(lines) and (not lines[end] or lines[end][0].isspace()):
                        end += 1
                    sections[-1].bullets.append("\n".join(lines[number - 1:end])[2:].rstrip())
            continue
        if not sections:
            # Renaming the unreleased section leaves none until the next entry adds it again.
            sections.append(Section(None, None))
            if line.rstrip() == UNRELEASED:
                continue
        match = VERSION.fullmatch(line.rstrip())
        if not match:
            raise ValueError(f"Line {number}: expected a version such as '## 0.13.0 — Headline', got {line!r}. "
                             "Use ### for headings within a version")
        version, title = match.groups()
        newer = sections[-1].version
        if newer and newer not in following(version):
            raise ValueError(f"{newer} can't follow {version}. Expected {', '.join(following(version))}")
        sections.append(Section(version, title))
    if len(sections) < 3:
        raise ValueError("Expected at least two versions")
    for section in sections:
        section.body = section.body.strip()
    return sections


def versioned_links(body, version):
    """Keep links to repository files on the version the reader is installing."""
    return body.replace(f"{REPOSITORY}/blob/main/", f"{REPOSITORY}/blob/{version}/")


def name_version(text, version, title, date):
    """Move the unreleased entries under a version. Keep a version that an earlier attempt named."""
    unreleased, newest = parse(text)[:2]
    if version == newest.version:
        return text
    if version not in following(newest.version):
        raise ValueError(f"{version!r} can't follow {newest.version}. Expected {', '.join(following(newest.version))}")
    unreleased.check_duplicates()
    if not unreleased.entries:
        raise ValueError(f"{UNRELEASED!r} has no entries to release")
    heading = f"## [{version}]({REPOSITORY}/releases/tag/{version}) - {date}"
    if title.strip():
        heading += f" — {title.strip()}"
    entries = versioned_links(unreleased.body, version)
    text = text.replace(unreleased.body, entries, 1)
    return re.sub(rf"^{UNRELEASED} *$", lambda _: f"{UNRELEASED}\n\n{heading}", text, count=1, flags=re.MULTILINE)


def installed_readme(version):
    return f"[installed-readme]: {REPOSITORY}/blob/{version}/README.md"


def require(text, version):
    """Ask for this version in the installation instructions of a guide."""
    text = re.sub(r"^\[installed-readme\]:.*$", installed_readme(version), text, flags=re.MULTILINE)
    return REQUIREMENT.sub(rf"\g<1>{version}\g<3>", text)


def required_versions(text):
    """List the versions that a guide tells its readers to install."""
    return [version for _, version, _ in REQUIREMENT.findall(text)]


def names_version(text, before):
    """Tell whether the newest version is missing from an earlier changelog."""
    return before is not None and parse(text)[1].version not in [section.version for section in parse(before)]


def notes(text, pull_requests):
    """Write the notes for the newest version, followed by its pull requests if they fit."""
    _, newest, previous = parse(text)[:3]
    newest.check_duplicates()
    if not newest.entries:
        raise ValueError(f"{newest.version} has no entries")
    comparison = f"{REPOSITORY}/compare/{previous.version}...{newest.version}"
    # A commit can name a version directly, skipping name_version.
    entries = versioned_links(newest.body, newest.version)
    result = f"{entries}\n\n[Full comparison with {previous.version}]({comparison})\n"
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


def changelog_at(revision):
    """Read an earlier changelog, if there was one."""
    result = subprocess.run(["git", "show", f"{revision}:{CHANGELOG}"], capture_output=True, text=True)
    return result.stdout if result.returncode == 0 else None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("check", help="Check the headings, look for entries under published versions and compare the guides")
    name = commands.add_parser("name", help="Move the unreleased entries under a version and require it in the guides")
    name.add_argument("version")
    name.add_argument("--title", default="", help="Headline of the release")
    newest = commands.add_parser("newest", help="Print the newest version as workflow outputs")
    newest.add_argument("--since", help="Print nothing if this commit already had the version")
    write = commands.add_parser("notes", help="Print the release notes for the newest version")
    write.add_argument("pull_requests", type=Path, help="List of merged pull requests")
    args = parser.parse_args()

    text = CHANGELOG.read_text()
    if args.command == "check":
        if late := late_entries(text, lambda version: changelog_at(f"refs/tags/{version}")):
            raise ValueError(f"New entries under published versions: {', '.join(late)}. Move them to {UNRELEASED!r}")
        unreleased, latest = parse(text)[:2]
        unreleased.check_duplicates()
        latest.check_duplicates()
        newest = latest.version
        for guide in GUIDES:
            if set(versions := required_versions(guide.read_text())) != {newest}:
                raise ValueError(f"{newest} is the newest version, but {guide} installs {', '.join(versions) or 'none'}. "
                                 f"Run python3 .github/release/changelog.py name {newest}")
        if installed_readme(newest) not in Path("README.md").read_text().splitlines():
            raise ValueError(f"README.md must link to the installed release with {installed_readme(newest)}")
    elif args.command == "name":
        CHANGELOG.write_text(name_version(text, args.version, args.title, datetime.now(timezone.utc).date()))
        for guide in GUIDES:
            guide.write_text(require(guide.read_text(), args.version))
    elif args.command == "newest":
        if not args.since or names_version(text, changelog_at(args.since)):
            _, newest, previous = parse(text)[:3]
            print(f"version={newest.version}\nprevious={previous.version}\nname={newest.name}")
    else:
        print(notes(text, args.pull_requests.read_text()), end="")


if __name__ == "__main__":
    try:
        main()
    except ValueError as error:
        sys.exit(f"{CHANGELOG}: {error}")
