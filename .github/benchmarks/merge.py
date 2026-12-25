"""Combine the reports of a sharded benchmark run."""

import argparse
import json
from pathlib import Path

from report import write_report


def merge(reports):
    if len({"base_ns" in report for report in reports}) != 1:
        raise ValueError("Some shards compared two revisions and others measured one")
    merged = {}
    for field in sorted(set().union(*reports)):
        # Only shards that repeated a slowdown have the fields for it.
        values = [report[field] for report in reports if field in report or not field.startswith("repeat_")]
        if field in ("control", "threshold_percent"):
            if any(value != values[0] for value in values):
                raise ValueError(f"Shards disagree on {field}")
            merged[field] = values[0]
        elif isinstance(values[0], dict):
            merged[field] = {name: value for part in values for name, value in part.items()}
            if len(merged[field]) != sum(map(len, values)):
                raise ValueError(f"Shards repeat a case in {field}")
        elif isinstance(values[0], list):
            merged[field] = sorted(name for part in values for name in part)
        else:
            merged[field] = sum(values)
    return merged


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--count", required=True, type=int, help="Number of shards measured")
    parser.add_argument("results", type=Path, help="Directory with the downloaded shard results")
    args = parser.parse_args()
    paths = sorted(args.results.rglob("report.json"))
    if len(paths) != args.count:
        raise ValueError(f"Expected {args.count} shard reports and found {len(paths)}")
    write_report(merge([json.loads(path.read_text()) for path in paths]), args.results)


if __name__ == "__main__":
    main()
