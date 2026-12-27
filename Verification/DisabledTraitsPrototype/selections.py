"""Measure which unavailable member Swift chooses for each trait example."""
import csv
import json
from pathlib import Path
import subprocess
import tempfile

client = Path("Tests/GraphsPublicInterfaceTests/TraitMessagesTests.swift")


def toggle(source, entries, destination):
    # Overload priority is absent from a Swift declaration's USR. Toggling
    # only this attribute preserves the identifier used to track each call.
    data = source.read_bytes()
    marker = b"@_disfavoredOverload"
    edits = []
    for entry in entries:
        remove = entry["priority"]
        kind = "disfavored_overload_attr" if remove else "access_control_attr"
        attr = next(a for a in entry["attributes"] if a["_kind"] == kind)
        edits.append((attr["range"]["start"], marker if remove else b"", b"" if remove else marker + b" "))
    for offset, old, new in sorted(edits, reverse=True):
        if data[offset:offset + len(old)] != old:
            raise ValueError(f"Unexpected attribute in {source} at {offset}")
        data = data[:offset] + new + data[offset + len(old):]
    destination.write_bytes(data)
    return destination


def selections(primary, symbols, flags, modules):
    with tempfile.TemporaryDirectory() as folder:
        subprocess.run(["swiftc", "-frontend", "-emit-module", "-experimental-skip-non-inlinable-function-bodies-without-types",
                        primary, *flags, "-o", Path(folder) / "Graphs.swiftmodule"], check=True)
        ast = json.loads(subprocess.check_output([
            "swiftc", "-dump-ast", "-dump-ast-format", "json", "-DGRAPHS_USES_TRAITS",
            "-I", folder, "-I", modules, client,
        ]))
    calls = {}

    def visit(node, offset=None):
        if isinstance(node, dict):
            if "range" in node:
                offset = node["range"]["start"]
            usr = node.get("decl_usr")
            if usr in symbols:
                calls.setdefault(offset, set()).add(symbols[usr])
            for value in node.values():
                visit(value, offset)
        elif isinstance(node, list):
            for value in node:
                visit(value, offset)

    visit(ast)
    if not calls:
        raise ValueError("No unavailable member references in the client AST")
    return calls


def compare(work, flags, modules, before, after, original_entries, generated_entries):
    old, new = work / "handwritten.swift", work / "generated.swift"
    variants = [
        ("Handwritten", old, before),
        ("Handwritten with generated priority", toggle(old, original_entries, work / "priority.swift"), before),
        ("Generated", new, after),
        ("Generated with handwritten priority", toggle(new, generated_entries, work / "restored.swift"), after),
    ]
    choices = [selections(source, symbols, flags, modules) for _, source, symbols in variants]
    positions = sorted(set().union(*choices))
    lines = client.read_bytes()
    changes = [0] * len(choices)
    with (work / "selections.tsv").open("w") as report:
        writer = csv.writer(report, delimiter="\t", lineterminator="\n")
        writer.writerow(["Line", "Call", *(name for name, _, _ in variants)])
        for pos in positions:
            names = [" | ".join(sorted(c.get(pos, ()))) for c in choices]
            if len(set(names)) == 1:
                continue
            line = lines.count(b"\n", 0, pos) + 1
            writer.writerow([line, lines.splitlines()[line - 1].decode().strip(), *names])
            for index, name in enumerate(names):
                changes[index] += int(name != names[0])
    for (name, _, _), count in zip(variants, changes):
        print(name, count, "changed selections")
