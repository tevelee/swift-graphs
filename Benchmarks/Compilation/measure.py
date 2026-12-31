"""Measure SwiftPM builds of a small client against one or more local checkouts."""

import argparse
import json
import os
from pathlib import Path
import platform
import re
import shutil
import statistics
import subprocess
import tempfile
import time


BUILD_ENV = {"SWIFT_DETERMINISTIC_HASHING": "1"}


def fixture(generic, *, core=False, import_only=False, queries=False):
    if import_only:
        return 'import Graphs\nprint("Paris")\n'

    source = Path(__file__).with_name("Core.swift" if core else "main.swift").read_text()
    if generic:
        source += Path(__file__).with_name("Generic.swift").read_text()
    if queries:
        source += "\n" + Path(__file__).with_name("Queries.swift").read_text()
    return source


def with_ranking(source):
    return source + "\n" + Path(__file__).with_name("Ranking.swift").read_text()


def frontend_instructions(stats):
    # The key includes the module, input, target, output kind and optimization level.
    counts = [value for key, value in stats.items()
              if key.startswith("time.swift-frontend.") and key.endswith(".instr")]
    return counts[0] if len(counts) == 1 and counts[0] else None


def consume_build_stats(directory, *, clean):
    modules = {}
    for path in directory.glob("*-swift-frontend-*.json"):
        module = path.name.split("-swift-frontend-", 1)[1].split("-", 1)[0]
        counts = modules.setdefault(module, [])
        counts.append(frontend_instructions(json.loads(path.read_text())))
        path.unlink()
    required = ("Client", "Graphs") if clean else ("Client",)
    for module in required:
        if module not in modules:
            raise RuntimeError(f"No Swift frontend reports for {module} in {directory}")
    return {
        module: {"jobs": len(counts), "instructions": sum(counts) if None not in counts else None}
        for module, counts in sorted(modules.items())
    }


def compiler_metrics(stats, sil):
    return {
        "frontend_instructions": frontend_instructions(stats),
        "semantic_instructions": stats.get("time.swift.perform-sema.instr"),
        "sil_optimization_instructions": stats.get("time.swift.SIL optimization.instr"),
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
    if trait == "core":
        traits = ", traits: []"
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


def text_bytes(sections):
    match = re.search(r"^\s*(?:Section __text:|\.text)\s+(\d+)", sections, re.MULTILINE)
    if not match:
        raise ValueError("No text section in size output")
    return int(match[1])


def executable_sizes(binary):
    darwin = platform.system() == "Darwin"
    with tempfile.TemporaryDirectory() as root:
        copy = Path(root) / "Client"
        shutil.copyfile(binary, copy)
        flags = ["-S", "-x"] if darwin else ["--strip-unneeded"]
        subprocess.check_call(["strip", *flags, str(copy)])
        sections = subprocess.check_output(["size", "-m" if darwin else "-A", str(copy)], text=True)
        return dict(linked=binary.stat().st_size, stripped=copy.stat().st_size, text=text_bytes(sections))


def view_timings(binary, station):
    output = subprocess.check_output([binary, "--time-views"], env={**os.environ, **BUILD_ENV}, text=True)
    first, *rows = output.splitlines()
    if first != station:
        raise RuntimeError(f"Expected {station}, got {first}")
    samples = {}
    for row in rows:
        name, elapsed = row.split()
        samples.setdefault(name, []).append(int(elapsed))
    if not samples or any(len(values) != 9 for values in samples.values()):
        raise RuntimeError("Incomplete view timings")
    return samples


def measure(directory, configuration, client, build_stats=False, *, views=False):
    source = directory / "Sources/Client/main.swift"
    build = ["swift", "build", "--disable-automatic-resolution", "-c", configuration]
    subprocess.run(["swift", "package", "clean"], cwd=directory, check=True)
    # SwiftPM can reorder trait defines when replanning a client-only edit.
    build_env = {**os.environ, **BUILD_ENV}
    reports = []
    if build_stats:
        # Keep the compiler flags identical across edits to preserve incremental builds.
        stats = Path(tempfile.mkdtemp(dir=directory))
        build.extend(["-Xswiftc", "-stats-output-dir", "-Xswiftc", str(stats)])
    binary = directory / ".build" / configuration / "Client"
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
        if build_stats:
            reports.append(consume_build_stats(stats, clean=len(samples) == 1))
        recompiled = "Compiling Graphs " in result.stdout or (build_stats and "Graphs" in reports[-1])
        if len(samples) > 1 and recompiled:
            rebuilds.append(len(samples) - 1)
            print(f"  SwiftPM recompiled Graphs on edit {len(samples) - 1}", flush=True)
        client_run = subprocess.run([binary],
                                    check=True, stdout=subprocess.PIPE, text=True)
        station = client_run.stdout.strip()
        if station != city:
            raise RuntimeError(f"Expected client built for {city}, got {station!r} in {directory}")
    result = dict(build_seconds=samples, graphs_rebuilt_on_edits=rebuilds, **probe(directory, configuration))
    if configuration == "release" and platform.system() in ("Darwin", "Linux"):
        result["executable_bytes"] = executable_sizes(binary)
    if views:
        result["view_nanoseconds"] = view_timings(binary, station)
    if build_stats:
        result["build_frontends"] = reports
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkouts", nargs="*", type=Path, default=[Path(__file__).resolve().parents[2]])
    parser.add_argument("-c", choices=["debug", "release"], default="debug")
    traits = parser.add_mutually_exclusive_group()
    traits.add_argument("--core", dest="trait", action="store_const", const="core",
                        help="Disable default traits and use only unweighted routes")
    traits.add_argument("--pathfinding-only", dest="trait", action="store_const", const="Pathfinding")
    traits.add_argument("--full", dest="trait", action="store_const", const="Full")
    parser.add_argument("--import-only", action="store_true", help="Import Graphs without making any graph calls")
    views = parser.add_mutually_exclusive_group()
    views.add_argument("--memoized-views", action="store_true", help="Compare cache operations across six graph types")
    views.add_argument("--views", action="store_true", help="Exercise and time graph views in a Release client")
    parser.add_argument("--generic", action="store_true", help="Also compile a generic routing client")
    parser.add_argument("--queries", action="store_true", help="Compile generic multi-source, distance and flow queries (requires --full)")
    parser.add_argument("--products", action="store_true", help="Also compile mixed tensor and strong product rows")
    parser.add_argument("--build-stats", action="store_true", help="Collect per-module frontend work during builds")
    parser.add_argument("--ranking", action="store_true", help="Also compile weighted ranking queries (requires --full)")
    parser.add_argument("--output", type=Path, help="Write raw measurements to JSON")
    parser.add_argument("--runs", type=int, default=3)
    args = parser.parse_args()
    time_views = args.views or args.memoized_views
    if args.import_only and (args.generic or args.queries or args.products or args.ranking or time_views):
        parser.error("--import-only cannot be combined with a query fixture")
    if time_views and args.c != "release":
        parser.error("timing graph views requires -c release")
    if args.queries and args.trait != "Full":
        parser.error("--queries requires --full to enable Analysis and Optimization")
    if args.ranking and args.trait != "Full":
        parser.error("--ranking requires --full to enable Analysis alongside Pathfinding")
    if args.runs < 1:
        parser.error("--runs must be positive")

    if args.generic and args.trait == "core":
        parser.error("--generic requires Pathfinding and cannot be combined with --core")

    version = subprocess.check_output(["swift", "--version"], text=True).strip()
    print(version)
    client = fixture(args.generic, core=args.trait == "core", import_only=args.import_only, queries=args.queries)
    if time_views:
        filename = "MemoizedViews.swift" if args.memoized_views else "Views.swift"
        client += "\n" + Path(__file__).with_name(filename).read_text()
    report = dict(compiler=version, traits=args.trait or "default", generic=args.generic,
                  configuration=args.c, import_only=args.import_only, views=args.views, memoized_views=args.memoized_views,
                  build_stats=args.build_stats, build_environment=BUILD_ENV, checkouts=[])
    report["queries"] = args.queries
    report["products"] = args.products
    if args.products:
        directory = Path(__file__).parent
        client += "\n" + (directory.parent / "GraphsBenchmarks" / "ProductFactors.swift").read_text()
        client += "\n" + (directory / "Products.swift").read_text()
    print(f"{args.c} seconds, clean / first edit / next two edits", flush=True)
    report["ranking"] = args.ranking
    if args.ranking:
        client = with_ranking(client)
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
                timings = measure(directory, args.c, client, args.build_stats, views=time_views)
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
