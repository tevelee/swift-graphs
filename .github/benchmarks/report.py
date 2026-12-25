"""Measure checked-out revisions and repeat advisory wall-clock regressions."""

import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
from dataclasses import dataclass
import json
import os
from pathlib import Path
import re
import shutil
from statistics import median
import subprocess
import tempfile
import time
from typing import Optional
import uuid


THRESHOLD = 10
PAIRS = 8
REQUIRED = 7
METRICS = ("wallClock", "cpuTotal", "mallocCountTotal", "peakMemoryResident", "throughput")
MEDIANS = {"ns": "p50", "cpu_ns": "cpu_ns", "peak_bytes": "peak_bytes", "allocations": "allocations"}


@dataclass(frozen=True)
class Sample:
    p25: int
    p50: int
    p75: int
    iterations: int
    allocations: Optional[int] = None
    cpu_ns: Optional[int] = None
    peak_bytes: Optional[int] = None


def read_samples(stream):
    """Read raw percentile values. The plugin's K/M suffixes are display units."""
    cases = {}
    for row in csv.DictReader(line for line in stream if not line.startswith("#")):
        name = row["test"]
        values = cases.setdefault(name, {})
        metric, percentile = row["metric"], float(row["percentile"])
        if metric == "Time(wallclock)" and percentile in (25, 50, 75):
            if row["unit"] != "ns":
                raise ValueError(f"Expected nanoseconds for {name}")
            key = f"p{int(percentile)}"
            if percentile == 50:
                values["iterations"] = int(row["iterations"])
        elif metric == "Malloc(total)" and percentile == 50:
            key = "allocations"
        elif metric == "Time(totalCPU)" and percentile == 50:
            if row["unit"] != "ns":
                raise ValueError(f"Expected CPU nanoseconds for {name}")
            key = "cpu_ns"
        elif metric == "Memory(residentpeak)" and percentile == 50:
            key = "peak_bytes"
        else:
            continue
        if key in values:
            raise ValueError(f"Duplicate {key} for {name}")
        values[key] = int(row["value"])

    if not cases:
        raise ValueError("No benchmarks")
    samples = {}
    for name, values in cases.items():
        try:
            sample = Sample(**values)
        except TypeError as error:
            raise ValueError(f"Incomplete measurements for {name}") from error
        if (not name or not 0 < sample.p25 <= sample.p50 <= sample.p75
                or sample.iterations < 1 or any(value is not None and value < 0
                                               for value in (sample.allocations, sample.cpu_ns, sample.peak_bytes))):
            raise ValueError(f"Invalid measurements for {name}")
        samples[name] = sample
    return samples


def medians(side, samples):
    return {f"{side}_{metric}": {name: getattr(row, field) for name, row in samples.items()}
            for metric, field in MEDIANS.items()}


def validate_baseline(data, values, check_threshold):
    # package-benchmark 1.33 encodes Swift dictionaries with non-string keys
    # as alternating keys and values. BenchmarkResult.Percentile.p50 is 2.
    results = data["results"]
    names = set()
    for key, metrics in zip(results[::2], results[1::2]):
        name = key["name"]
        names.add(name)
        if check_threshold:
            wall = next(m for m in metrics if "wallClock" in m["metric"])
            relative = wall.get("thresholds", {}).get("relative", [])
            if dict(zip(relative[::2], relative[1::2])).get(2) != THRESHOLD:
                raise ValueError(f"Unexpected or missing p50 threshold for {name}")
    if len(results) != 2 * len(values) or names != values.keys():
        raise ValueError("CSV and saved baseline have different cases")


def measurement_flags(cases):
    # Apply the same instrumentation even when a fixture changes its local defaults.
    flags = ["--no-progress", "--time-units", "nanoseconds"]
    for metric in METRICS:
        flags.extend(["--metrics", metric])
    if cases:
        flags.extend(["--filter", "|".join(map(re.escape, cases))])
    return flags


def build(root):
    """Build the benchmarks and the tool that runs them. Listing them makes the plugin do both."""
    package = root.resolve() / "Benchmarks"
    command = ["swift", "package", "--package-path", str(package), "--disable-automatic-resolution",
               "benchmark", "list", "--benchmark-build-configuration", "release"]
    result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if result.returncode:
        print(result.stdout, flush=True)
        raise subprocess.CalledProcessError(result.returncode, command)


def list_cases(root):
    package = root.resolve() / "Benchmarks"
    products = package / ".build/release"
    listing = subprocess.run([str(products / "BenchmarkTool"), "--command", "list", "--format", "text",
                              "--grouping", "benchmark", "--baseline-storage-path", str(package),
                              "--benchmark-executable-paths", str(products / "GraphsBenchmarks")],
                             check=True, stdout=subprocess.PIPE, text=True).stdout
    return parse_cases(listing)


def parse_cases(listing):
    header = "Target 'GraphsBenchmarks' available benchmarks:"
    lines = listing.splitlines()
    if lines.count(header) != 1:
        raise ValueError("Unexpected benchmark listing")
    names = [line for line in lines[lines.index(header) + 1:] if line]
    if not names or len(set(names)) != len(names):
        raise ValueError("Missing or duplicate benchmark names")
    return set(names)


def shard_cases(sides, shard, count):
    """Give neighboring names to different shards, because a family's cases take similar time."""
    selected = set(sorted(set().union(*sides.values()))[shard - 1::count])
    cases = {side: sorted(names & selected) for side, names in sides.items()}
    # An empty filter would select every benchmark.
    if not all(cases.values()):
        raise ValueError(f"Shard {shard} of {count} has no cases on one side")
    return cases


def baseline_commands(package, name, cases):
    """Reuse the plugin's release products. The plugin would compile the benchmarks again on every call."""
    products = package / ".build/release"
    tool = [str(products / "BenchmarkTool"), "--command", "baseline", "--baseline", name,
            "--grouping", "benchmark", "--baseline-storage-path", str(package),
            "--targets", "GraphsBenchmarks"] + measurement_flags(cases)
    update = tool + ["--baseline-operation", "update", "--format", "text",
                     "--benchmark-executable-paths", str(products / "GraphsBenchmarks")]
    export = tool + ["--baseline-operation", "read", "--format", "influx",
                     "--path", str(package / ".benchmarkBaselines")]
    return update, export


def measure(root, output, side, cases=None, *, repeat=False):
    package = root.resolve() / "Benchmarks"
    label = side + "-repeat" if repeat else side
    name = f"ci-{uuid.uuid4().hex}"
    update, export = baseline_commands(package, name, cases)
    print(f"Measuring {label}", flush=True)
    subprocess.run(update, check=True)
    directory = package / ".benchmarkBaselines"
    baseline = directory / "GraphsBenchmarks" / name / "results.json"
    shutil.copyfile(baseline, output / f"{label}.json")
    subprocess.run(export, check=True)
    shutil.move(directory / f"{name}.influx.csv", output / f"{label}.csv")
    baseline.unlink()
    baseline.parent.rmdir()
    with (output / f"{label}.csv").open(newline="") as stream:
        values = read_samples(stream)
    validate_baseline(json.loads((output / f"{label}.json").read_text()), values, side == "head")
    return values


def above_threshold(before, after):
    return after * 100 > before * (100 + THRESHOLD)


def separated(before, after):
    # A conservative triage rule, not a significance test. Require at least
    # four observations so that each quartile can contain an observation.
    return (min(before.iterations, after.iterations) >= 4
            and above_threshold(before.p75, after.p25))


def same_inputs(base, head):
    """Compare the files SwiftPM will use after prepare_base, including local edits."""
    def paths(root):
        patterns = ("Package*.swift", "Benchmarks/Package*.swift", "Sources/**/*",
                    "Benchmarks/GraphsBenchmarks/**/*")
        return {p.relative_to(root) for pattern in patterns for p in root.glob(pattern) if p.is_file()}

    inputs = paths(base)
    if not inputs or inputs != paths(head):
        return False
    if any((base / p).read_bytes() != (head / p).read_bytes() for p in sorted(inputs)):
        return False
    # prepare_base serializes the lockfile with different whitespace.
    lock = "Benchmarks/Package.resolved"
    return json.loads((base / lock).read_text()) == json.loads((head / lock).read_text())


def compare(base, head, repeat, *, control=False):
    common = sorted(base.keys() & head.keys())
    if not common:
        raise ValueError("No matching benchmarks")

    flagged = [n for n in common if above_threshold(base[n].p50, head[n].p50)]
    faster = [n for n in common if head[n].p50 * 100 < base[n].p50 * (100 - THRESHOLD)]
    measured = [n for n in common if base[n].allocations is not None and head[n].allocations is not None]
    allocations = {n: [base[n].allocations, head[n].allocations] for n in measured
                   if base[n].allocations != head[n].allocations}
    result = dict(control=control, threshold_percent=THRESHOLD, **medians("base", base), **medians("head", head),
                  added=sorted(head.keys() - base.keys()), removed=sorted(base.keys() - head.keys()),
                  faster=faster, allocation_changes=allocations, allocation_cases=len(measured),
                  flagged=flagged, reproduced=[], separated=[])
    if flagged:
        # Reverse the order to reduce bias from runner warmup or throttling.
        second_head = repeat("head", flagged)
        second_base = repeat("base", flagged)
        if second_head.keys() != set(flagged) or second_base.keys() != set(flagged):
            raise ValueError("Repeat did not measure exactly the flagged cases")
        reproduced = [n for n in flagged if above_threshold(second_base[n].p50, second_head[n].p50)]
        result.update(**medians("repeat_base", second_base), **medians("repeat_head", second_head),
                      reproduced=reproduced,
                      separated=[n for n in reproduced if separated(base[n], head[n])
                                 and separated(second_base[n], second_head[n])])
    return result


def measure_one(root, name):
    print(f"Measuring {name} in {root}", flush=True)
    products = root.resolve() / "Benchmarks/.build/release"
    with tempfile.TemporaryDirectory() as directory:
        command = [str(products / "BenchmarkTool"), "--benchmark-executable-paths",
                   str(products / "GraphsBenchmarks"), "--command", "run", "--format", "influx",
                   "--grouping", "benchmark", "--baseline-storage-path", directory,
                   "--path", directory] + measurement_flags([name])
        subprocess.run(command, check=True, stdout=subprocess.DEVNULL)
        with (Path(directory) / "Current_run.influx.csv").open(newline="") as stream:
            samples = read_samples(stream)
        if samples.keys() != {name}:
            raise ValueError(f"Expected only {name} in paired measurement")
        return samples[name]


def pair_hits(pairs):
    return sum(above_threshold(base, head) for base, head in pairs)


def ranked(result):
    return sorted(result["reproduced"], key=lambda n: (
        n not in result["separated"], -result["head_ns"][n] / result["base_ns"][n]))


def check_pairs(result, measure, budget=600):
    """Use fresh processes for confirmation. Neither screening pass gets a vote."""
    deadline = time.monotonic() + budget
    for metric in MEDIANS:
        result[f"pairs_{metric}"] = {}
    for name in ranked(result):
        if time.monotonic() >= deadline:
            break
        pairs = []
        for i in range(PAIRS):
            order = ("base", "head") if i % 2 == 0 else ("head", "base")
            values = {side: measure(side, name) for side in order}
            pairs.append((values["base"], values["head"]))
        for metric, field in MEDIANS.items():
            result[f"pairs_{metric}"][name] = [
                [getattr(base, field), getattr(head, field)] for base, head in pairs
            ]
    consistent = [n for n, pairs in result["pairs_ns"].items() if pair_hits(pairs) >= REQUIRED]
    result.update(consistent=consistent, regressions=[] if result["control"] else consistent)


def summary(result):
    base, head = result["base_ns"], result["head_ns"]
    common = base.keys() & head.keys()
    flagged, reproduced = result["flagged"], result["reproduced"]
    clear = result["separated"]
    changes = [head[n] / base[n] - 1 for n in common]
    allocations = result["allocation_changes"]
    increases = sum(b > a for a, b in allocations.values())
    lines = ["## Benchmark comparison", ""]
    if result["control"]:
        lines += ["**Control run.** Library and benchmark sources, manifests and dependency pins match. "
                      "Use these timings to assess measurement variability.", ""]
    lines += [f"{len(common)} shared cases, {len(result['added'])} added, {len(result['removed'])} removed.",
             "",
             f"- Wall time beyond ±{THRESHOLD}% on the first pass — {len(flagged)} slower, "
             f"{len(result['faster'])} faster.",
             f"- Median change across cases {median(changes):+.1%}, "
             f"median absolute change {median(map(abs, changes)):.1%}.",
             f"- Median allocation counts — {increases} increased, {len(allocations) - increases} decreased, "
             f"{result['allocation_cases'] - len(allocations)} unchanged, "
             f"{len(common) - result['allocation_cases']} unavailable.", ""]
    if not flagged:
        lines.append(f"No slowdowns above {THRESHOLD}%.")
    else:
        lines.append(f"**{len(reproduced)} of {len(flagged)}** initial gaps repeated in reverse order.")
    if reproduced:
        lines.append(f"**{len(clear)} of {len(reproduced)}** also had head p25 more than {THRESHOLD}% above "
                     "base p75 on both passes with at least four observations per run.")
        measurements = result["pairs_ns"]
        consistent = result["consistent"]
        unverified = len(reproduced) - len(measurements)
        lines += ["", "### " + ("Control variability" if result["control"] else "Paired measurements"), ""]
        if result["control"]:
            lines.append("Identical inputs. The paired results show how much timings vary between runs.")
        else:
            lines.append(f"**{len(result['regressions'])} potential regressions** for investigation.")
        lines += [f"{len(consistent)} of {len(measurements)} checked cases exceeded {THRESHOLD}% in at least "
                  f"{REQUIRED} of {PAIRS} fresh pairs. {unverified} unverified.",
                  "", "Each pair runs the same case back to back, alternating which build goes first. "
                  "The paired change is the median of the individual percentage changes. Up to 15 cases shown.",
                  "", "| Case | Base (µs) | Head (µs) | Initial | Repeat | Paired change | Pairs over threshold |",
                  "| --- | ---: | ---: | ---: | ---: | ---: | ---: |"]
        ordered = sorted(ranked(result), key=lambda n: (n not in consistent, n not in measurements))
        for name in ordered[:15]:
            change = head[name] / base[name] - 1
            again = result["repeat_head_ns"][name] / result["repeat_base_ns"][name] - 1
            label = name.replace("|", r"\|").replace("`", "'")[:180]
            pairs = measurements.get(name)
            if pairs:
                shift = median(h / b - 1 for b, h in pairs)
                evidence = f"{shift:+.1%} | {pair_hits(pairs)}/{len(pairs)}"
            else:
                evidence = "Unverified | —"
            lines.append(f"| `{label}` | {base[name]/1000:.3f} | {head[name]/1000:.3f} "
                         f"| {change:+.1%} | {again:+.1%} | {evidence} |")
    return "\n".join(lines)


def describe(result):
    if "base_ns" in result:
        return summary(result)
    return f"## Benchmark baseline\n\nRecorded {len(result['head_ns'])} release benchmarks."


def write_report(result, output):
    body = describe(result)
    (output / "report.json").write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    (output / "summary.md").write_text(body + "\n")
    print(body)


def shard_argument(value):
    match = re.fullmatch(r"([1-9]\d*)/([1-9]\d*)", value)
    if not match or int(match[1]) > int(match[2]):
        raise argparse.ArgumentTypeError("Expected SHARD/COUNT, such as 1/4")
    return int(match[1]), int(match[2])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", type=Path)
    parser.add_argument("--head", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    selection = parser.add_mutually_exclusive_group()
    selection.add_argument("--case", dest="cases", action="append", help="Exact benchmark name, repeatable")
    selection.add_argument("--shard", type=shard_argument, help="Measure one part of the cases, such as 1/4")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    os.environ["SWIFT_DETERMINISTIC_HASHING"] = "1"

    roots = {side: getattr(args, side) for side in ("base", "head") if getattr(args, side)}
    # Finish both builds before measuring anything.
    with ThreadPoolExecutor() as pool:
        list(pool.map(build, roots.values()))
    shard = {}
    # A single shard needs no filter.
    if args.shard and args.shard[1] > 1:
        shard = shard_cases({side: list_cases(root) for side, root in roots.items()}, *args.shard)

    def run(side, cases=None):
        selected = cases or args.cases or shard.get(side)
        values = measure(getattr(args, side), args.output, side, selected, repeat=cases is not None)
        if selected and values.keys() != set(selected):
            raise ValueError(f"Unexpected or missing {side} cases: {set(selected) ^ values.keys()}")
        return values

    if args.base:
        control = same_inputs(args.base, args.head)
        report = compare(run("base"), run("head"), run, control=control)
        check_pairs(report, lambda side, name: measure_one(getattr(args, side), name))
    else:
        report = medians("head", run("head"))
    write_report(report, args.output)


if __name__ == "__main__":
    main()
