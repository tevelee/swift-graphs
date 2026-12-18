"""Use the same benchmark tools in both checkouts without dropping base-only dependencies."""

import json
from pathlib import Path
import shutil
import sys


def prepare_base(base, head, tag=None):
    lockfile = base / "Package.resolved"
    if not lockfile.exists() and tag == "0.10.0":
        # The last release before the benchmark lockfile. Recover its sole
        # base-only dependency from the first checked-in pins (f6070195).
        previous = {"pins": [{
            "identity": "swift-algorithms",
            "kind": "remoteSourceControl",
            "location": "https://github.com/apple/swift-algorithms.git",
            "state": {"revision": "87e50f483c54e6efd60e885f7f5aa946cee68023", "version": "1.2.1"},
        }]}
    else:
        previous = json.loads(lockfile.read_text())
    current = json.loads((head / "Package.resolved").read_text())
    shared = {pin["identity"] for pin in current["pins"]}
    current["pins"].extend(pin for pin in previous["pins"] if pin["identity"] not in shared)
    shutil.copyfile(head / "Package.swift", base / "Package.swift")
    lockfile.write_text(json.dumps(current, indent=2) + "\n")


if __name__ == "__main__":
    prepare_base(Path(sys.argv[1]), Path(sys.argv[2]), *sys.argv[3:])
