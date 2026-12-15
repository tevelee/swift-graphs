"""Measure checked-out revisions and repeat advisory wall-clock regressions."""

import argparse
import csv
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import uuid


THRESHOLD = 10


def medians(stream):
    """Use the plugin's unrounded percentiles, including cases without throughput."""
    values = {}
    names = set()
    for row in csv.DictReader(line for line in stream if not line.startswith("#")):
        name = row["test"]
        names.add(name)
        if row["metric"] == "Time(wallclock)" and float(row["percentile"]) == 50:
            value = int(row["value"])
            if not name or name in values or value <= 0 or row["unit"] != "ns":
                raise ValueError(f"Invalid or duplicate wall-clock median for {name}")
            values[name] = value
    if not values or names != values.keys():
        raise ValueError(f"Missing wall-clock medians: {names - values.keys()}")
    return values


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
        values = medians(stream)
    validate_baseline(json.loads((output / f"{label}.json").read_text()), values, side == "head")
    return values


def compare(base, head, repeat):
    if base.keys().isdisjoint(head):
        raise ValueError("No matching benchmarks")

    def regressions(before, after):
        return [name for name in sorted(before.keys() & after.keys())
                if after[name] * 100 > before[name] * (100 + THRESHOLD)]

    flagged = regressions(base, head)
    result = dict(threshold_percent=THRESHOLD, base_ns=base, head_ns=head,
                  added=sorted(head.keys() - base.keys()), removed=sorted(base.keys() - head.keys()),
                  flagged=flagged, reproduced=[])
    if flagged:
        # Reverse the order to reduce bias from runner warmup or throttling.
        second_head = repeat("head", flagged)
        second_base = repeat("base", flagged)
        if second_head.keys() != set(flagged) or second_base.keys() != set(flagged):
            raise ValueError("Repeat did not measure exactly the flagged cases")
        result.update(repeat_base_ns=second_base, repeat_head_ns=second_head,
                      reproduced=regressions(second_base, second_head))
    return result


def summary(result):
    base, head = result["base_ns"], result["head_ns"]
    common = base.keys() & head.keys()
    flagged, reproduced = result["flagged"], result["reproduced"]
    outcome = (f"**{len(reproduced)} of {len(flagged)}** initial slowdowns above {THRESHOLD}% "
               "repeated on the second run." if flagged else f"No slowdowns above {THRESHOLD}%.")
    lines = ["## Benchmark comparison", "",
             f"{len(common)} shared cases, {len(result['added'])} added, {len(result['removed'])} removed.",
             f"{outcome} Wall-clock medians are advisory.", ""]
    if flagged:
        lines += ["Largest repeated slowdowns first, up to 15 cases.", "",
                  "| Case | Base (µs) | Head (µs) | Change | Repeat |",
                  "| --- | ---: | ---: | ---: | ---: |"]
        ordered = sorted(flagged, key=lambda n: (n not in reproduced, -head[n] / base[n]))
        for name in ordered[:15]:
            change = head[name] / base[name] - 1
            again = result["repeat_head_ns"][name] / result["repeat_base_ns"][name] - 1
            label = name.replace("|", "\\|").replace("`", "'")[:180]
            lines.append(f"| `{label}` | {base[name]/1000:.3f} | {head[name]/1000:.3f} "
                         f"| {change:+.1%} | {again:+.1%} |")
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
        report = compare(run("base"), run("head"), run)
        body = summary(report)
    else:
        head = run("head")
        report = {"head_ns": head}
        body = f"## Benchmark baseline\n\nRecorded {len(head)} release benchmarks."
    (args.output / "report.json").write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    (args.output / "summary.md").write_text(body + "\n")
    print(body)


if __name__ == "__main__":
    main()
