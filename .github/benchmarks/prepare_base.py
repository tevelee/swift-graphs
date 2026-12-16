"""Use the same benchmark tools in both checkouts without dropping base-only dependencies."""

import json
from pathlib import Path
import shutil
import sys


def prepare_base(base, head):
    lockfile = base / "Package.resolved"
    previous = json.loads(lockfile.read_text())
    current = json.loads((head / "Package.resolved").read_text())
    shared = {pin["identity"] for pin in current["pins"]}
    current["pins"].extend(pin for pin in previous["pins"] if pin["identity"] not in shared)
    shutil.copyfile(head / "Package.swift", base / "Package.swift")
    lockfile.write_text(json.dumps(current, indent=2) + "\n")


if __name__ == "__main__":
    prepare_base(Path(sys.argv[1]), Path(sys.argv[2]))
