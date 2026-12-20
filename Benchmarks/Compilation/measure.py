"""Measure SwiftPM builds of a small client against one or more local checkouts."""

import argparse
import json
import os
from pathlib import Path
import platform
import statistics
import subprocess
import tempfile
import time


BUILD_ENV = {"SWIFT_DETERMINISTIC_HASHING": "1"}


def fixture(generic):
    source = Path(__file__).with_name("main.swift").read_text()
    if generic:
        source += Path(__file__).with_name("Generic.swift").read_text()
    return source


def compiler_metrics(stats, sil):
    return {
        "semantic_seconds": stats.get("time.swift.perform-sema.wall"),
        "constraint_scopes": stats.get("Sema.NumConstraintScopes"),
        "specialized_functions": sum(line.startswith("// specialized ") for line in sil.splitlines()),
    }


def probe(directory, configuration):
    # Compile only the client using the modules built by SwiftPM.
    with tempfile.TemporaryDirectory() as root:
        output = Path(root) / "Client.sil"
        command = ["swiftc", "-swift-version", "6", "-I", f".build/{configuration}/Modules",
                   "-O", "-whole-module-optimization", "-emit-sil", "-stats-output-dir", root,
                   "Sources/Client/main.swift", "-o", str(output)]
        if platform.system() == "Darwin":
            command.extend(["-target", f"{platform.machine()}-apple-macosx13.0"])
        start = time.monotonic()
        subprocess.run(command, cwd=directory, check=True)
        elapsed = time.monotonic() - start
        stats_file, = Path(root).glob("*-swift-frontend-*.json")
        metrics = compiler_metrics(json.loads(stats_file.read_text()), output.read_text())
        return dict(metrics, optimized_sil_seconds=elapsed)


def prepare(directory, checkout, trait, source):
    traits = f', traits: ["{trait}"]' if trait else ""
    sources = directory / "Sources/Client"
    sources.mkdir(parents=True)
    (sources / "main.swift").write_text(source)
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


def measure(directory, configuration, client):
    source = directory / "Sources/Client/main.swift"
    build = ["swift", "build", "--disable-automatic-resolution", "-c", configuration]
    subprocess.run(["swift", "package", "clean"], cwd=directory, check=True)
    # SwiftPM can reorder trait defines when replanning a client-only edit.
    build_env = {**os.environ, **BUILD_ENV}
    samples = []
    rebuilds = []
    for city in ["Paris", "Vienna", "Prague", "Budapest"]:
        source.write_text(client.replace("Paris", city))
        start = time.monotonic()
        result = subprocess.run(build, cwd=directory, env=build_env, stdout=subprocess.PIPE, text=True)
        samples.append(time.monotonic() - start)
        if result.returncode:
            print(result.stdout)
            result.check_returncode()
        if len(samples) > 1 and "Compiling Graphs " in result.stdout:
            rebuilds.append(len(samples) - 1)
            print(f"  SwiftPM recompiled Graphs on edit {len(samples) - 1}", flush=True)
        client_run = subprocess.run([directory / ".build" / configuration / "Client"],
                                    check=True, stdout=subprocess.PIPE, text=True)
        station = client_run.stdout.strip()
        if station != city:
            raise RuntimeError(f"Expected client built for {city}, got {station!r} in {directory}")
    return dict(build_seconds=samples, graphs_rebuilt_on_edits=rebuilds, **probe(directory, configuration))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkouts", nargs="*", type=Path, default=[Path(__file__).resolve().parents[2]])
    parser.add_argument("-c", choices=["debug", "release"], default="debug")
    traits = parser.add_mutually_exclusive_group()
    traits.add_argument("--pathfinding-only", dest="trait", action="store_const", const="Pathfinding")
    traits.add_argument("--full", dest="trait", action="store_const", const="Full")
    parser.add_argument("--generic", action="store_true", help="Also compile a generic routing client")
    parser.add_argument("--output", type=Path, help="Write raw measurements to JSON")
    parser.add_argument("--runs", type=int, default=3)
    args = parser.parse_args()
    if args.runs < 1:
        parser.error("--runs must be positive")

    version = subprocess.check_output(["swift", "--version"], text=True).strip()
    print(version)
    client = fixture(args.generic)
    report = dict(compiler=version, traits=args.trait or "default", generic=args.generic,
                  configuration=args.c, build_environment=BUILD_ENV, checkouts=[])
    print(f"{args.c} seconds, clean / first edit / next two edits", flush=True)
    with tempfile.TemporaryDirectory() as root:
        clients = {}
        for index, checkout in enumerate(args.checkouts):
            directory = Path(root) / str(index)
            prepare(directory, checkout.resolve(), args.trait, client)
            pins = json.loads((directory / "Package.resolved").read_text())["pins"]
            record = dict(path=str(checkout), pins={p["identity"]: p["state"] for p in pins}, runs=[])
            report["checkouts"].append(record)
            clients[directory] = (checkout, record["runs"])
        for run in range(args.runs):
            for directory in (reversed(clients) if run % 2 else clients):
                checkout, samples = clients[directory]
                timings = measure(directory, args.c, client)
                samples.append(timings)
                print(checkout, *(f"{value:.3f}" for value in timings["build_seconds"]), flush=True)
                print({k: v for k, v in timings.items() if k != "build_seconds"}, flush=True)
        for checkout, samples in clients.values():
            print("median", checkout, *(f"{statistics.median(column):.3f}" for column in zip(
                *(sample["build_seconds"] for sample in samples))))
    if args.output:
        args.output.write_text(json.dumps(report, indent=2) + "\n")


if __name__ == "__main__":
    main()
