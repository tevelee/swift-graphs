"""Measure checked-out revisions and repeat advisory wall-clock regressions."""

import argparse
import csv
from dataclasses import dataclass
import json
import os
from pathlib import Path
import re
import shutil
from statistics import median
import subprocess
from typing import Optional
import uuid


THRESHOLD = 10


@dataclass(frozen=True)
class Sample:
    p25: int
    p50: int
    p75: int
    iterations: int
    allocations: Optional[int] = None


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
                or sample.iterations < 1 or (sample.allocations is not None and sample.allocations < 0)):
            raise ValueError(f"Invalid measurements for {name}")
        samples[name] = sample
    return samples


def medians(samples):
    return {name: sample.p50 for name, sample in samples.items()}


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


def measure(root, output, side, cases=None):
    package = root.resolve() / "Benchmarks"
    label = side if cases is None else side + "-repeat"
    name = f"ci-{uuid.uuid4().hex}"
    command = ["swift", "package", "--package-path", str(package),
               "--disable-automatic-resolution", "--allow-writing-to-package-directory",
               "benchmark", "baseline"]
    flags = ["--benchmark-build-configuration", "release", "--no-progress",
             "--time-units", "nanoseconds"]
    # Apply the same instrumentation even when a fixture changes its local defaults.
    for metric in ("wallClock", "cpuTotal", "mallocCountTotal", "peakMemoryResident", "throughput"):
        flags.extend(["--metric", metric])
    if cases:
        flags.extend(["--filter", "|".join(map(re.escape, cases))])
    print(f"Measuring {label}", flush=True)
    subprocess.run(command + ["update", name] + flags, check=True)
    directory = package / ".benchmarkBaselines"
    baseline = directory / "GraphsBenchmarks" / name / "results.json"
    shutil.copyfile(baseline, output / f"{label}.json")
    subprocess.run(command + ["read", name, "--format", "influx", "--path", str(directory)]
                   + flags, check=True)
    export = directory / f"{name}.influx.csv"
    shutil.move(export, output / f"{label}.csv")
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
    result = dict(control=control, threshold_percent=THRESHOLD, base_ns=medians(base), head_ns=medians(head),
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
        result.update(repeat_base_ns=medians(second_base), repeat_head_ns=medians(second_head),
                      reproduced=reproduced,
                      separated=[n for n in reproduced if separated(base[n], head[n])
                                 and separated(second_base[n], second_head[n])])
    return result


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
        lines.append(f"**{len(reproduced)} of {len(flagged)}** slowdowns repeated in reverse order.")
    if reproduced:
        lines += [f"**{len(clear)} of {len(reproduced)}** also had head p25 more than {THRESHOLD}% above "
                  "base p75 on both passes with at least four observations per run.",
                  "", "Repeated slowdowns, up to 15 cases. Wall-clock timings are advisory.", "",
                  "| Case | Base (µs) | Head (µs) | Change | Repeat | Evidence |",
                  "| --- | ---: | ---: | ---: | ---: | --- |"]
        ordered = sorted(reproduced, key=lambda n: (n not in clear, -head[n] / base[n]))
        for name in ordered[:15]:
            change = head[name] / base[name] - 1
            again = result["repeat_head_ns"][name] / result["repeat_base_ns"][name] - 1
            label = name.replace("|", r"\|").replace("`", "'")[:180]
            evidence = "Quartiles separated" if name in clear else "Medians only"
            lines.append(f"| `{label}` | {base[name]/1000:.3f} | {head[name]/1000:.3f} "
                         f"| {change:+.1%} | {again:+.1%} | {evidence} |")
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", type=Path)
    parser.add_argument("--head", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    os.environ["SWIFT_DETERMINISTIC_HASHING"] = "1"

    def run(side, cases=None):
        return measure(getattr(args, side), args.output, side, cases)

    if args.base:
        control = same_inputs(args.base, args.head)
        report = compare(run("base"), run("head"), run, control=control)
        body = summary(report)
    else:
        head = run("head")
        report = {"head_ns": medians(head)}
        body = f"## Benchmark baseline\n\nRecorded {len(head)} release benchmarks."
    (args.output / "report.json").write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    (args.output / "summary.md").write_text(body + "\n")
    print(body)


if __name__ == "__main__":
    main()
