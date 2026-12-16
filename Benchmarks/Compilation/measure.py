"""Measure SwiftPM builds of a small client against one or more local checkouts."""

import argparse
import json
from pathlib import Path
import statistics
import subprocess
import tempfile
import time


FIXTURE = Path(__file__).with_name("main.swift").read_text()


def prepare(directory, checkout, pathfinding_only):
    traits = ', traits: ["Pathfinding"]' if pathfinding_only else ""
    sources = directory / "Sources/Client"
    sources.mkdir(parents=True)
    (sources / "main.swift").write_text(FIXTURE)
    (directory / "Package.swift").write_text(f"""// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Client",
    platforms: [.macOS(.v13)],
    dependencies: [.package(name: "swift-graphs", path: {json.dumps(str(checkout), ensure_ascii=False)}{traits})],
    targets: [.executableTarget(name: "Client", dependencies: [.product(name: "Graphs", package: "swift-graphs")])]
)
""")
    subprocess.run(["swift", "package", "resolve"], cwd=directory, check=True)


def measure(directory, configuration):
    source = directory / "Sources/Client/main.swift"
    build = ["swift", "build", "--disable-automatic-resolution", "-c", configuration]
    subprocess.run(["swift", "package", "clean"], cwd=directory, check=True)
    samples = []
    for city in ["Paris", "Vienna", "Prague", "Budapest"]:
        source.write_text(FIXTURE.replace("Paris", city))
        start = time.monotonic()
        result = subprocess.run(build, cwd=directory, stdout=subprocess.PIPE, text=True)
        samples.append(time.monotonic() - start)
        if result.returncode:
            print(result.stdout)
            result.check_returncode()
        if len(samples) > 1 and "Compiling Graphs " in result.stdout:
            print(f"  SwiftPM recompiled Graphs on edit {len(samples) - 1}", flush=True)
        subprocess.run([directory / ".build" / configuration / "Client"], check=True)
    return samples


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkouts", nargs="*", type=Path, default=[Path(__file__).resolve().parents[2]])
    parser.add_argument("-c", choices=["debug", "release"], default="debug")
    parser.add_argument("--pathfinding-only", action="store_true", help="Request only the Pathfinding trait")
    parser.add_argument("--runs", type=int, default=3)
    args = parser.parse_args()
    if args.runs < 1:
        parser.error("--runs must be positive")

    subprocess.run(["swift", "--version"], check=True)
    print(f"{args.c} seconds, clean / first edit / next two edits", flush=True)
    with tempfile.TemporaryDirectory() as root:
        clients = {}
        for index, checkout in enumerate(args.checkouts):
            directory = Path(root) / str(index)
            prepare(directory, checkout.resolve(), args.pathfinding_only)
            clients[directory] = (checkout, [])
        for run in range(args.runs):
            for directory in (reversed(clients) if run % 2 else clients):
                checkout, samples = clients[directory]
                timings = measure(directory, args.c)
                samples.append(timings)
                print(checkout, *(f"{value:.3f}" for value in timings), flush=True)
        for checkout, samples in clients.values():
            print("median", checkout, *(f"{statistics.median(column):.3f}" for column in zip(*samples)))


if __name__ == "__main__":
    main()
