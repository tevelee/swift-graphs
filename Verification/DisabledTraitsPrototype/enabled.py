"""Check the stricter stand-ins against Full, including inferred requirements."""
import csv
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile

from normalize import command, requirements, sources, work


def compile_module(folder, modules, full):
    # Build fresh modules independently of the active SwiftPM trait configuration.
    folder.mkdir()
    flags = ["-DGRAPHS_USES_TRAITS"]
    files = sorted(p for p in sources.rglob("*.swift") if ".docc/" not in str(p) and "DisabledTraits" not in p.parts)
    if full:
        manifest = Path("Package@swift-6.2.swift").read_text()
        flags += ["-D" + t for t in re.findall(r'\.define\("(GRAPHS_\w+)", \.when\(traits:', manifest)]
        flags += ["-debug-generic-signatures"]
    else:
        files += sorted((work / "DisabledTraits").glob("*.swift"))
    sdk = ["-sdk", command("xcrun", "--show-sdk-path")] if sys.platform == "darwin" else []
    result = subprocess.run([
        "swiftc", "-frontend", "-emit-module", "-experimental-skip-non-inlinable-function-bodies-without-types",
        "-module-name", "Graphs", "-I", modules, *sdk, "-swift-version", "6", "-package-name", "swift_graphs",
        *flags, *files, "-o", folder / "Graphs.swiftmodule",
    ], stderr=subprocess.PIPE, text=True)
    if result.returncode:
        sys.exit(result.stderr)
    return result.stderr


def probe(index, key, signature):
    # Supply exactly the generic capabilities inferred for the enabled declaration.
    params, constraints = requirements(signature)
    owner, selector = key.split()[1].split(".")
    name, arguments = selector[:-1].split("(")
    graph = params[0]
    inputs = [f"graph: {graph}"]
    values = dict(maxIterations="10", tolerance="0.01", resolution="1.0", edgesPerVertex="2",
                  edgeProbability="0.1", averageDegree="2.0", rewiringProbability="0.1", maximumEdgeWeight="1",
                  to="v", until="{ _ in true }", k="2", weight="weight", fromAnyOf="sources")
    values["from"] = "v"
    if owner == "IncidenceGraph":
        inputs.append(f"v: {graph}.VertexDescriptor")
    if "weight:" in arguments:
        weight = params[1] if len(params) > 1 else "Int"
        inputs.append(f"weight: CostDefinition<{graph}, {weight}>")
    if "fromAnyOf:" in arguments:
        inputs.append(f"sources: {params[2]}")
    args = ", ".join(f"{label}: {values[label]}" for label in arguments.split(":")[:-1])
    call = f".{name}({args})"
    if owner == "ShortestPathsForAllPairsAlgorithm":
        call += ".allPairs()"
    if owner == "IncidenceGraph":
        body = "_ = graph" + call
    else:
        body = f"func accept<A: {owner}>(_ a: A) where A.Graph == {graph} {{}}; accept({call})"
    return f"func probe{index}<{', '.join(params)}>({', '.join(inputs)}) where {constraints} {{ {body} }}"


def references(node):
    if isinstance(node, dict):
        if node.get("_kind") == "decl_ref":
            yield node
        for value in node.values():
            yield from references(value)
    elif isinstance(node, list):
        for value in node:
            yield from references(value)


def check_calls(keys, lines, folder, modules, full):
    path = work / "enabled-calls.swift"
    path.write_text("import Graphs\n" + "\n".join(lines) + "\n")
    compiler = ["swiftc", "-swift-version", "6", "-I", folder, "-I", modules]
    if not full:
        result = subprocess.run([*compiler, "-typecheck", "-diagnostic-style", "llvm", path], capture_output=True, text=True)
        errors = [line for line in result.stderr.splitlines() if "error:" in line]
        if result.returncode != 1 or len(errors) != len(keys):
            sys.exit(result.stderr or "Expected unavailable declarations")
        for line in errors:
            index = int(line.split(".swift:")[1].split(":")[0]) - 2
            trait = keys[index].split()[0].capitalize()
            if f'is unavailable: Enable the "{trait}" trait' not in line:
                sys.exit(line)
        if len(set(line.split(".swift:")[1].split(":")[0] for line in errors)) != len(keys):
            sys.exit("Missing a trait diagnostic")
        # Unavailable functions can reference unavailable members. Inspect the
        # actual overload Swift picked, including when several factories share a name.
        path = work / "disabled-calls.swift"
        path.write_text("import Graphs\n" + "".join(f"@available(*, unavailable) {line}\n" for line in lines))
    ast = json.loads(subprocess.check_output([*compiler, "-dump-ast", "-dump-ast-format", "json", path]))
    functions = [f for f in ast["items"] if f["_kind"] == "func_decl"]
    if len(functions) != len(keys):
        sys.exit("Incomplete client AST")
    for fn, key in zip(functions, keys):
        owner, name = key.split()[1].split("(")[0].split(".")
        refs = [r["decl_usr"] for r in references(fn) if r.get("base_name") == name]
        if len(refs) != 1 or not refs[0].startswith(f"s:6Graphs{len(owner)}{owner}P"):
            sys.exit(f"Unexpected resolution for {key}: {refs}")


def main(root):
    modules = command("Verification/modules-path")
    with (work / "normalized.tsv").open() as report:
        rows = {r["Declaration"]: r["Generated requirements"] for r in csv.DictReader(report, delimiter="\t")
                if r["Change"] == "stricter"}
    with (work / "audit.tsv").open() as report:
        paths = {k: path for _, k, path in csv.reader(report, delimiter="\t")}
    lookup = {(k.split()[1], paths[k]): k for k in rows}
    trace = compile_module(root / "full", modules, True)
    full = {}
    pattern = (r"^Graphs\.\(file\)\.(\w+) extension\.([^@\n]*)@Sources/Graphs/([^:]+):\d+:\d+\n"
               r"Generic signature: [^\n]+\nCanonical generic signature: (.*)")
    for owner, selector, path, signature in re.findall(pattern, trace, re.M):
        key = lookup.get((owner + "." + selector, path))
        if key in full:
            sys.exit(f"Ambiguous enabled declaration: {key}")
        if key:
            full[key] = signature
    if not rows or rows.keys() != full.keys():
        sys.exit(f"Missing enabled declarations: {rows.keys() - full.keys()}")
    lines = [probe(i, k, full[k]) for i, k in enumerate(rows)]
    check_calls(list(rows), lines, root / "full", modules, True)
    compile_module(root / "core", modules, False)
    check_calls(list(rows), lines, root / "core", modules, False)
    print(f"{len(rows)} Full calls passed with the expected owner and Core diagnostic")
    with (work / "enabled.tsv").open("w") as report:
        writer = csv.writer(report, delimiter="\t", lineterminator="\n")
        writer.writerow(["Declaration", "Full requirements", "Generated requirements", "Missing from stand-in"])
        for key, generated in rows.items():
            params, expected = requirements(full[key])
            other, actual = requirements(generated)
            if params != other or not set(actual.split(", ")).issubset(expected.split(", ")):
                sys.exit(f"Review additional requirements for {key}")
            delta = sorted(set(expected.split(", ")) - set(actual.split(", ")))
            if delta:
                print(key, delta)
            writer.writerow([key, expected, actual, ", ".join(delta)])


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as folder:
        main(Path(folder))
