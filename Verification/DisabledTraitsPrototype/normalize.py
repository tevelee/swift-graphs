"""Classify the prototype's token differences with the Swift 6.3 compiler."""
from collections import Counter
import csv
import json
from pathlib import Path
import re
import subprocess
import sys

work = Path(".build/study")
sources = Path("Sources/Graphs")


def command(*args):
    return subprocess.check_output(args, text=True).strip()


def clean(value):
    """Keep default expressions and attributes but ignore addresses and source positions."""
    if isinstance(value, dict):
        return {k: clean(v) for k, v in value.items() if k not in ("decl_context", "range", "location")}
    if isinstance(value, (tuple, list)):
        return [clean(v) for v in value]
    return value


def inventory(folder, side, flags, wanted):
    # The compiler normally omits unavailable declarations from symbol graphs.
    # Type-check all stand-ins as one primary file so the dump includes them.
    primary = work / f"{side}.swift"
    primary.write_bytes(b"\n".join(p.read_bytes() for p in sorted(folder.glob("*.swift"))))
    result = subprocess.run([
        "swiftc", "-frontend", "-dump-ast", "-dump-ast-format", "json", "-debug-generic-signatures",
        "-primary-file", primary, *flags,
    ], capture_output=True, text=True)
    if result.returncode:
        sys.exit(result.stderr)
    raw = primary.read_bytes()
    canonical = dict(re.findall(
        rf"extension\.[^\n]+?@{re.escape(str(primary))}:(\d+):\d+\nGeneric signature: [^\n]+\nCanonical generic signature: (.*)",
        result.stderr,
    ))
    entries, symbols = {}, {}
    for ext in json.loads(result.stdout)["items"]:
        if ext["_kind"] != "extension_decl":
            continue
        start = ext["range"]["start"]
        header = raw[start:raw.index(b"{", start)].decode()
        owner = header.split()[1]
        for fn in ext.get("members", []):
            if fn["_kind"] != "func_decl":
                continue
            attrs = ext.get("attrs", []) + fn.get("attrs", [])
            message = next((a.get("message", "") for a in attrs if a["_kind"] == "available_attr"), "")
            if not message.startswith("Enable the "):
                continue
            trait = message.split('"')[1].strip("\\").upper()
            name = fn["name"]["base_name"]["name"]
            labels = "".join((arg or "_") + ":" for arg in fn["name"].get("args", []))
            key = f"{trait} {owner}.{name}({labels})"
            symbols[fn["usr"]] = key
            if key not in wanted:
                continue
            # The two SearchAlgorithm families have identical selectors.
            family = ""
            if wanted[key] > 1:
                family = "DisabledSearch" if "DisabledSearch" in fn["interface_type"] else "DisabledAlgorithm"
                symbols[fn["usr"]] += " " + family
            if (key, family) in entries:
                raise ValueError(f"Ambiguous overload: {key} {family}")
            pos = fn["range"]["start"]
            line = str(raw.count(b"\n", 0, pos) + 1)
            signature = raw[pos:fn["range"]["end"]].decode().split("{")[0]
            entries[key, family] = {
                "header": header, "source": signature, "attributes": attrs,
                "type": fn["interface_type"], "generic": fn.get("generic_signature"),
                "canonical": canonical.get(line, ""),
                "priority": any(a["_kind"] == "disfavored_overload_attr" for a in attrs),
                "other": clean([a for a in attrs if a["_kind"] != "disfavored_overload_attr"]),
                "defaults": clean([(p.get("default_arg"), p.get("expression")) for p in fn["params"].get("params", [])]),
            }
    if Counter(key for key, _ in entries) != wanted:
        raise ValueError(f"Could not pair every declaration in {folder}")
    return entries, symbols


def renamed(entry):
    # Only distinguish spelling changes AFTER Swift establishes equivalence.
    source = entry["source"]
    parameters = re.search(r"func \w+<([^>]+)>", source)
    names = {}
    if parameters:
        for i, parameter in enumerate(parameters[1].split(",")):
            names[parameter.split(":")[0].strip()] = f"#{i}"
    source = re.sub(r"(?<!\.)\b\w+\b", lambda m: names.get(m[0], m[0]), source)
    return re.sub(r"\s+", "", entry["header"] + source)


def requirements(signature):
    """Project the canonical constraints onto free parameters for a compiler probe."""
    params, constraints = signature[1:-1].split(" where ")
    params = params.split(", ")
    constraints = re.sub(r"\.\[\w+\]", ".", constraints)
    # Both sides have the same concrete Self for the pairs checked here.
    if constraints.startswith("τ_0_0 == "):
        constraints = re.sub(r"^τ_0_0 == .+?>, ", "", constraints)
        params = params[1:]
    return params, constraints


def directions(pairs, modules):
    # Ask Swift whether the old requirements imply the new ones, then reverse.
    # This includes protocol refinements and associated type requirements.
    lines = ["import Graphs"]
    probes = {}
    for i, (key, (old, new)) in enumerate(pairs.items()):
        for side, caller, target in [("old", old, new), ("new", new, old)]:
            params, given = requirements(caller)
            other, needed = requirements(target)
            if params != other:
                raise ValueError(key)
            name = f"{side}{i}"
            generics = "<" + ", ".join(params) + ">"
            args = "(" + ", ".join(f"_: {p}.Type" for p in params) + ")"
            values = ", ".join(f"{p}.self" for p in params)
            lines.append(f"func target{name}{generics}{args} where {needed} {{}}")
            lines.append(f"func from{name}{generics}{args} where {given} {{ target{name}({values}) }}")
            probes[len(lines)] = (key, side, name)
    path = work / "implications.swift"
    path.write_text("\n".join(lines) + "\n")
    result = subprocess.run(["swiftc", "-typecheck", "-swift-version", "6", "-I", modules,
                             "-diagnostic-style", "llvm", path], capture_output=True, text=True)
    rejected = {key: set() for key in pairs}
    for line in result.stderr.splitlines():
        if "error:" not in line:
            continue
        match = re.search(r"\.swift:(\d+):\d+: error:", line)
        if not match or int(match[1]) not in probes:
            sys.exit(line)
        key, side, name = probes[int(match[1])]
        if f"'target{name}' requires" not in line:
            sys.exit(line)
        rejected[key].add(side)
    if result.returncode != int(any(rejected.values())):
        sys.exit(result.stderr)
    return {k: "stricter" if v == {"old"} else "looser" if v == {"new"} else
            "incomparable" if v else "equivalent" for k, v in rejected.items()}


def main():
    modules = command("Verification/modules-path")
    wanted = Counter(key for rule, key, _ in csv.reader((work / "audit.tsv").read_text().splitlines(), delimiter="\t") if rule != "new")
    review = Counter(line.split("\t")[0] for line in (work / "review.tsv").read_text().splitlines())
    others = sorted(p for p in sources.rglob("*.swift") if "DisabledTraits" not in p.parts and ".docc/" not in str(p))
    sdk = ["-sdk", command("xcrun", "--show-sdk-path")] if sys.platform == "darwin" else []
    flags = ["-module-name", "Graphs", "-I", modules, *sdk, "-swift-version", "6",
             "-DGRAPHS_USES_TRAITS", "-package-name", "swift_graphs", *others]
    old, before = inventory(sources / "DisabledTraits", "handwritten", flags, wanted)
    new, after = inventory(work / "DisabledTraits", "generated", flags, wanted)
    pairs, categories = {}, {}
    for key in sorted(old):
        a, b = old[key], new[key]
        if a["other"] != b["other"] or a["defaults"] != b["defaults"]:
            raise ValueError(f"Review attributes or defaults for {key}")
        if a["type"] != b["type"]:
            categories[key] = "type"
        elif a["generic"] != b["generic"]:
            if not a["canonical"] or not b["canonical"]:
                raise ValueError(f"Missing generic signature for {key}")
            pairs[key] = a["canonical"], b["canonical"]
        elif a["priority"] != b["priority"]:
            categories[key] = "priority only"
        elif key[0] in review:
            categories[key] = "renamed" if renamed(a) == renamed(b) else "equivalent"
    categories.update(directions(pairs, modules))
    if Counter(key for key, _ in categories) != review:
        raise ValueError("The compiler comparison does not account for the original token differences")
    counts = Counter(categories.values())
    print(f"{sum(counts.values())} token differences", dict(counts))
    with (work / "normalized.tsv").open("w") as report:
        writer = csv.writer(report, delimiter="\t", lineterminator="\n")
        writer.writerow(["Change", "Declaration", "Stand-in", "Overload priority", "Handwritten requirements", "Generated requirements",
                         "Handwritten declaration", "Generated declaration"])
        for key in sorted(categories, key=lambda k: (categories[k], k)):
            a, b = old[key], new[key]
            priority = "" if a["priority"] == b["priority"] else ("disfavored" if b["priority"] else "restored")
            writer.writerow([categories[key], *key, priority, a["canonical"], b["canonical"],
                             *[" ".join((x["header"] + " { " + x["source"] + " }").split()) for x in (a, b)]])

    if "--calls" in sys.argv:
        from selections import compare
        priority = [key for key, category in categories.items() if category == "priority only"]
        compare(work, flags, modules, before, after, [old[k] for k in priority], [new[k] for k in priority])


if __name__ == "__main__":
    main()
