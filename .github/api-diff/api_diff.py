"""Compare the public Graphs module in two checkouts using the selected Swift toolchain."""

import argparse
import json
import re
import subprocess
import sys
import tempfile
from collections import Counter, defaultdict
from pathlib import Path

from links import location


TRAITS = {"default": ("Default", []), "full": ("All", ["--enable-all-traits"])}


def tool(name):
    """Prefer the selected Xcode's tools. Linux toolchains put theirs in PATH."""
    return ["xcrun", name] if sys.platform == "darwin" else [name]


def target_flags():
    # New SDKs can build a module for a newer minimum OS than the package declares.
    info = subprocess.check_output([*tool("swiftc"), "-print-target-info"], text=True)
    flags = ["-target", json.loads(info)["target"]["triple"]]
    if sys.platform == "darwin":
        sdk = subprocess.check_output(["xcrun", "--show-sdk-path"], text=True).strip()
        flags = ["-sdk", Path(sdk).resolve(), *flags]
    return flags


def modules(package):
    path = Path(subprocess.check_output(["swift", "build", "--show-bin-path"], cwd=package, text=True).strip())
    # SwiftPM 6.4 puts modules next to the products. Older releases use a subdirectory.
    return path / "Modules" if (path / "Modules").is_dir() else path


def snapshot(package, output, traits=None, module="Graphs"):
    """Extract the test job's existing module, or build a specified configuration."""
    if traits is not None:
        subprocess.run(["swift", "build", "--target", module, "--disable-index-store", *traits], cwd=package,
                       stdout=sys.stderr, check=True)
    flags = ["-I", modules(package), *target_flags()]
    # Clang modules imported by Swift dependencies (e.g. _NumericsShims).
    for module_map in (package / ".build/checkouts").glob("*/Sources/*/include/module.modulemap"):
        flags.extend(["-I", module_map.parent])
    output.mkdir()
    subprocess.run([*tool("swift-symbolgraph-extract"), "-module-name", module, *flags,
                    "-minimum-access-level", "public", "-skip-synthesized-members",
                    "-emit-extension-block-symbols", "-output-dir", output], check=True)
    diagnose(flags, "-module", module, "-dump-sdk", "-o", output / "baseline.json")
    probes = probe_conformances(output, module, flags)
    (output / "conformances.json").write_text(json.dumps(probes))


def os_version(parts):
    return tuple(parts.get(key, 0) for key in ("major", "minor", "patch"))


def display_version(parts):
    major, minor, patch = parts
    return f"{major}.{minor}" + (f".{patch}" if patch else "")


def probe_conformances(directory, module, flags):
    """Ask Swift which local conformances a nonisolated client can use."""
    graph = json.loads((directory / f"{module}.symbols.json").read_text())
    names = {s["identifier"]["precise"]: ".".join(s["pathComponents"]) for s in graph["symbols"]}
    types = {s["identifier"]["precise"] for s in graph["symbols"]
             if s["kind"]["identifier"] in ("swift.struct", "swift.enum", "swift.class", "swift.actor")}
    probes = {}
    for relation in graph["relationships"]:
        if relation["kind"] != "conformsTo" or relation["source"] not in types:
            continue
        target = relation.get("targetFallback") or names.get(relation["target"])
        if not target or target in ("Swift.Copyable", "Swift.Escapable"):
            continue
        owner = names[relation["source"]]
        conditions = constrained("", relation.get("swiftConstraints"))
        probes[f"extension {owner} : {target}{conditions}"] = owner, target, conditions

    # Extraction uses the SDK's default target. A client at the module's actual
    # minimum catches conformances that became unavailable on older systems.
    platform = graph["module"]["platform"]
    os = platform["operatingSystem"]
    if os["name"] == "macosx" and "minimumVersion" in os:
        version = display_version(os_version(os["minimumVersion"]))
        flags = flags.copy()
        flags[flags.index("-target") + 1] = f"{platform['architecture']}-apple-macosx{version}"

    # One line per conformance lets a single compiler invocation test the whole
    # module. An extension supplies Self, including nested and generic types.
    # A diagram type or its protocol can itself require a newer platform.
    # Check the conformance as soon as both declarations can be named.
    introduced = {names[s["identifier"]["precise"]]: os_version(item["introduced"])
                  for s in graph["symbols"] for item in s.get("availability", [])
                  if item["domain"] == "macOS" and "introduced" in item}
    lines = [f"import {module}", "import Foundation"]
    if module == "GraphsSwiftUI":
        lines.extend(["import Graphs", "#if canImport(SwiftUI)", "import SwiftUI", "#endif"])
    declarations = {}
    for declaration, (owner, target, conditions) in sorted(probes.items()):
        n = len(lines) + 1
        declarations[n] = declaration
        minimum = max(introduced.get(owner, ()), introduced.get(target, ()))
        guard = f"@available(macOS {display_version(minimum)}, *) " if minimum else ""
        lines.append(f"{guard}private func require{n}<T: {target}>(_: T.Type) {{}}; "
                     f"{guard}extension {module}.{owner}{conditions} {{ nonisolated fileprivate static func "
                     f"probe{n}() {{ require{n}(Self.self) }} }}")
    result = subprocess.run([*tool("swiftc"), "-swift-version", "6", "-typecheck", "-diagnostic-style", "llvm",
                             *flags, "-"], text=True, input="\n".join(lines), capture_output=True)
    failed = set()
    if result.returncode:
        for error in re.findall(r"^.*?\berror: .*", result.stderr, re.MULTILINE):
            match = re.match(r"^<stdin>:(\d+):\d+: error: ", error)
            if not match or int(match[1]) not in declarations:
                raise RuntimeError(error)
            failed.add(int(match[1]))
        if not failed or result.returncode != 1:
            raise RuntimeError(result.stderr)
    return {declaration: line not in failed for line, declaration in declarations.items()}


def lost_conformances(base, pr, renames):
    before = json.loads((base / "conformances.json").read_text())
    after = json.loads((pr / "conformances.json").read_text())
    # Removed and re-constrained conformances already have declaration edits.
    for declaration, usable in before.items():
        current = rename(declaration, renames) if renames else declaration
        if usable and after.get(current) is False:
            yield f"{current} no longer type-checks in a nonisolated client"


def diagnose(flags, *options):
    result = subprocess.run([*tool("swift-api-digester"), *flags,
                             *options], capture_output=True, text=True)
    print(result.stderr, file=sys.stderr, end="")
    result.check_returncode()
    # The digester can exit successfully even if a module failed to load.
    if re.search(r"^(?:(?:.*: )?error: |Failed to load module)", result.stderr, re.MULTILINE):
        raise RuntimeError("Could not inspect Swift module")
    return re.findall(r"API breakage: (.*?)(?: \[#.*?\])?$", result.stderr, re.MULTILINE)


def compare_snapshots(base, pr, locations=None, renames=None, module="Graphs"):
    breaks = diagnose([], "-diagnose-sdk", "-input-paths", base / "baseline.json",
                      "-input-paths", pr / "baseline.json", "-compiler-style-diags")
    old, new = {}, {}
    before, previous, published_limits, published_requirements = symbols(base, old, module)
    after, current, limits, requirements = symbols(pr, new, module)
    if renames:
        published = {path(owner, name) for owner, _, name in before}
        before = renamed(before, renames)
        breaks = [message for message in breaks if not follows(message, renames, published)]
    breaks.extend(lost_conformances(base, pr, renames))
    breaks.extend(availability_changes(published_limits, limits))
    breaks.extend(conditional_defaults(before, published_requirements, requirements, renames, module))
    edits = changes(before, after)
    if locations is not None:
        for edit in edits:
            owner, before, after = edit
            source = (new if after else old).get((owner, after or before))
            if source:
                locations[edit] = source
    return edits, breaks, surface_changes(previous, current)


def path(owner, name):
    return name if owner == "Graphs" else f"{owner}.{name}"


def rename(text, renames):
    """Spell types with their new names. `Old.Member` also matches after the generic arguments of `Old`."""
    roots = sorted({name.partition(".")[0] for name in renames} - {""}, key=len, reverse=True)
    if not roots:
        return text
    pattern = re.compile(rf"(?:(?<![\w.])|(?<=Graphs\.))({'|'.join(map(re.escape, roots))})\b")
    result, position = "", 0
    while match := pattern.search(text, position):
        end = match.end()
        if text.startswith("<", end):
            depth = 0
            for bracket in re.finditer(r"<|(?<!-)>", text[end:]):
                depth += 1 if bracket[0] == "<" else -1
                if depth == 0:
                    end += bracket.end()
                    break
        arguments = rename(text[match.end():end], renames)
        member = re.match(r"\.\w+", text[end:])
        new = renames.get(match[1] + member[0]) if member else None
        if new:
            end += len(member[0])
        owner, dot, last = (new or renames.get(match[1], match[1])).partition(".")
        result += text[position:match.start()] + owner + arguments + dot + last
        position = end
    return result + text[position:]


def renamed(declarations, renames):
    """Move the declarations of a release to the types that replace their owners."""
    result = defaultdict(set)
    found = set()
    for (owner, kind, name), texts in declarations.items():
        old = path(owner, name)
        texts = {rename(text, renames) for text in texts}
        if old in renames:
            found.add(old)
            *parents, new = renames[old].split(".")
            key = ".".join(parents) or "Graphs", kind, new
            if owner != "Graphs":
                # A nested type is declared by its own name alone.
                texts = {re.sub(rf"\b{name}\b", new, text, count=1) for text in texts}
        else:
            key = rename(owner, renames), kind, rename(name, renames)
        # An alias of the type that moved here is not a second declaration.
        moved = f"{key[0]}.{key[2]}"
        result[key] |= {text for text in texts if re.sub(r"<.*>", "", text) != f"typealias {key[2]} = {moved}"}
    if missing := renames.keys() - found:
        raise ValueError(f"The release does not declare {sorted(missing)}")
    return result


def follows(message, renames, published):
    """Whether a diagnostic only follows from a rename. The declarations show every other change to the type."""
    subject = message.split(" ")[1]
    # Swift pairs a name that the release does not have with an unrelated type.
    unpaired = {new for new in renames.values() if new not in published}
    if rename(subject, renames) != subject or any(f"{subject}.".startswith(f"{new}.") for new in unpaired):
        return True
    _, _, change = message.partition(" change from ")
    parts = change.split(" to ")
    return any(rename(" to ".join(parts[:i]), renames) == " to ".join(parts[i:]) for i in range(1, len(parts)))


def compare(base, pr, *, configurations=TRAITS, renames=None):
    results = {}
    for trait, (name, traits) in configurations.items():
        print(f"Comparing {name.lower()} traits", file=sys.stderr, flush=True)
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            # SwiftPM 6.3 diagnose-api-breaking-changes builds only default baselines.
            snapshot(base, root / "base", traits)
            snapshot(pr, root / "pr", traits)
            results[name] = compare_snapshots(root / "base", root / "pr", renames=(renames or {}).get(trait))
    return results


def constrained(declaration, constraints):
    # Swift 6.4 symbol graphs also list Copyable and Escapable when another constraint implies them.
    implied = lambda c: c["kind"] == "conformance" and c["rhs"] in ("Copyable", "Escapable")
    specific = {c["lhs"] for c in constraints or [] if not implied(c)}
    constraints = [c for c in constraints or [] if not implied(c) or c["lhs"] not in specific]
    if not constraints:
        return declaration
    predicates = []
    for constraint in constraints:
        operator = "==" if constraint["kind"] == "sameType" else ":"
        predicates.append(f"{constraint['lhs']} {operator} {constraint['rhs']}")
    return declaration + (", " if " where " in declaration else " where ") + ", ".join(sorted(predicates))


def declaration_attributes(directory):
    # The digester records attributes that the symbol graph omits, including
    # @_disfavoredOverload and the presence of @available(*, noasync).
    def visit(node):
        if "usr" in node and "declAttributes" in node:
            yield node["usr"], node["declAttributes"]
        for child in node.get("children", []):
            yield from visit(child)

    baseline = json.loads((directory / "baseline.json").read_text())
    return dict(visit(baseline["ABIRoot"]))


def source_declaration(fragments):
    # Swift 6.3 prints @export(implementation) in symbol graphs. Like @inlinable,
    # it controls optimization across modules without changing the caller's signature.
    parts = []
    skip_space = False
    for fragment in fragments:
        spelling = fragment["spelling"]
        if spelling == "@export(implementation)" and fragment.get("kind") == "attribute":
            skip_space = True
            continue
        parts.append(spelling.lstrip() if skip_space else spelling)
        skip_space = False
    return "".join(parts)


def symbols(directory, locations, module="Graphs"):
    # Extensions on types from other modules have their own symbol graphs.
    paths = [directory / f"{module}.symbols.json", *directory.glob(f"{module}@*.symbols.json")]
    attributes = declaration_attributes(directory)
    declarations = defaultdict(set)
    protocols, visible, foreign = set(), set(), set()
    names = {}
    sources = {}
    availability = {}
    requirements = {}
    implementations = defaultdict(dict)
    extensions = {}
    relationships = []
    for path in paths:
        graph = json.loads(path.read_text())
        relationships.extend(graph["relationships"])
        defaults, required = defaultdict(set), set()
        for relation in graph["relationships"]:
            if relation["kind"] == "defaultImplementationOf":
                defaults[relation["source"]].add(relation["target"])
            elif relation["kind"] == "requirementOf":
                required.add(relation["source"])
        inherited = {
            tuple(s["pathComponents"]): s["swiftGenerics"].get("constraints", [])
            for s in graph["symbols"] if "swiftGenerics" in s and "swiftExtension" not in s
        }
        for symbol in graph["symbols"]:
            *parents, name = symbol["pathComponents"]
            identifier = symbol["identifier"]["precise"]
            # For an external type the conformance originates on its extension.
            # Compare the conformance, not how its members are grouped into blocks.
            if symbol["kind"]["identifier"] == "swift.extension":
                extensions[identifier] = symbol
                continue
            names[identifier] = ".".join(symbol["pathComponents"])
            key = ".".join(parents) or module, symbol["kind"]["identifier"], name
            declaration = source_declaration(symbol["declarationFragments"])
            modifiers = attributes.get(identifier, [])
            if "DisfavoredOverload" in modifiers:
                declaration = "@_disfavoredOverload " + declaration
            constraints = symbol.get("swiftExtension", {}).get("constraints", [])
            extra = [c for c in constraints if c not in inherited.get(tuple(parents), [])]
            declaration = constrained(declaration, extra)
            if identifier in defaults:
                declaration += " // default implementation"
                for requirement in defaults[identifier]:
                    implementations[requirement][identifier] = extra
            if identifier in required:
                requirements[key[0], declaration] = identifier
            declarations[key].add(declaration)
            limits = symbol.get("availability", [])
            domains = {item["domain"]: item for item in limits}
            # The digester calls every availability attribute "Available".
            # Compare only the excess over the symbol graph's platform entries.
            unreported = max(0, modifiers.count("Available") - len(limits))
            availability[identifier] = key[0], declaration, domains, unreported
            if key[1] == "swift.protocol":
                protocols.add(identifier)
            if "/DisabledTraits/" not in symbol.get("location", {}).get("uri", "") and not any(
                a.get("isUnconditionallyUnavailable") or a.get("isUnconditionallyDeprecated")
                for a in symbol.get("availability", [])
            ):
                visible.add((*key, declaration))
                if path.name.startswith(f"{module}@"):
                    foreign.add((*key, declaration))
            source = location(symbol)
            if source:
                sources[identifier] = source
                locations[key[0], declaration] = source

    # A conformance can change without any member declaration changing.
    for relation in relationships:
        if "targetFallback" in relation:
            names[relation["target"]] = relation["targetFallback"]
            if relation["kind"] == "extensionTo":
                names[relation["source"]] = relation["targetFallback"]
    for relation in relationships:
        if relation["kind"] != "conformsTo":
            continue
        source = names.get(relation["source"])
        target = names.get(relation["target"])
        if not source or not target or target in ("Swift.Copyable", "Swift.Escapable"):
            continue
        declaration = f"extension {source} : {target}"
        declaration = constrained(declaration, relation.get("swiftConstraints"))
        declarations[source, "conformance", target].add(declaration)
        identifier = relation["source"]
        if identifier in extensions:
            block = extensions[identifier]
            domains = {item["domain"]: item for item in block.get("availability", [])}
            availability[declaration] = source, declaration, domains, 0
            if position := location(block):
                locations[source, declaration] = position
        elif identifier in sources:
            locations[source, declaration] = sources[identifier]
    # Follow protocol refinements so new graph capabilities are included automatically.
    def refinements(root):
        owners = {root}
        while True:
            count = len(owners)
            for relation in relationships:
                if relation["kind"] in ("conformsTo", "inheritsFrom") and relation["source"] in protocols:
                    if names.get(relation["target"]) in owners:
                        owners.add(names[relation["source"]])
            if len(owners) == count:
                return owners

    graphs, strategies = refinements("Graph"), refinements("AlgorithmObserving")
    methods = {item for item in visible if item[0] in graphs and item[1] == "swift.method"}
    properties = {name for owner, kind, name, _ in visible if owner in graphs and kind == "swift.property"}
    factories = {item for item in visible if item[0] in strategies and item[1] == "swift.type.method"}
    # Count overloads by receiver and selector. A changed return type or
    # constraint alone should not be presented as a new entry point.
    def selectors(items):
        return Counter((owner, kind, name) for owner, kind, name, _ in items)

    surface = selectors(methods), properties, selectors(factories), selectors(foreign)

    def default_problem(requirement):
        # The digester already flags requirements without any default.
        if requirement not in implementations:
            return None
        candidates = [source for source, extra in implementations[requirement].items() if not extra]
        if not candidates:
            return "has only conditional default implementations"
        # A specialized overload is harmless if every conformer has a fallback.
        _, _, required_domains, _ = availability[requirement]
        for source in candidates:
            _, _, domains, _ = availability[source]
            if not any(availability_restrictions(required_domains, domains)):
                return None
        return "has no unconstrained default covering its platform availability"

    return declarations, surface, availability, {key: default_problem(value) for key, value in requirements.items()}


def conditional_defaults(before, published, requirements, renames, module):
    """The digester accepts a default even if its extension excludes some conformers."""
    protocols = {name if owner == module else f"{owner}.{name}"
                 for owner, kind, name in before if kind == "swift.protocol"}
    if renames:
        published = {(rename(owner, renames), rename(declaration, renames)) for owner, declaration in published}
    for (owner, declaration), problem in sorted(requirements.items()):
        if problem and owner in protocols and (owner, declaration) not in published:
            yield f"{owner}: new requirement {declaration} {problem}"


def availability_changes(before, after):
    """The same overload can stop compiling on one platform without changing its declaration."""
    for identifier in sorted(before.keys() & after.keys()):
        owner, declaration, domains, unreported = after[identifier]
        _, _, previous, old_unreported = before[identifier]
        subject = f"{owner}: {declaration}"
        if unreported > old_unreported:
            yield f"{subject} has an additional availability attribute missing from the symbol graph"
        for restriction in availability_restrictions(previous, domains):
            yield f"{subject} {restriction}"


def availability_restrictions(previous, domains):
    for domain, current in sorted(domains.items()):
        old = previous.get(domain, {})
        if old.get("isUnconditionallyUnavailable"):
            continue
        if current.get("isUnconditionallyUnavailable"):
            yield f"is now unavailable on {domain}"
            continue
        start = os_version(current.get("introduced", {}))
        if start > os_version(old.get("introduced", {})):
            yield f"now requires {domain} {display_version(start)}"
        end = os_version(current.get("obsoleted", {}))
        if "obsoleted" in current and ("obsoleted" not in old or end < os_version(old.get("obsoleted", {}))):
            yield f"is now obsolete from {domain} {display_version(end)}"


def surface_changes(previous, current):
    """A graph name leaves only when no method or property on any refinement still uses it."""
    old_methods, old_properties, old_factories, old_foreign = previous
    methods, properties, factories, foreign = current
    existing = {name.split("(")[0] for _, _, name in old_methods}
    remaining = {name.split("(")[0] for _, _, name in methods}
    added = [name.split("(")[0] for _, _, name in (methods - old_methods).elements()]
    return {
        "New graph methods": sorted(set(added) - existing),
        "New graph properties": sorted(properties - old_properties),
        "Graph names no longer exposed": sorted((existing | old_properties) - (remaining | properties)),
        "Overloads on existing names": sorted(name for name in added if name in existing),
        "Strategy factories": sorted(name.split("(")[0] for _, _, name in (factories - old_factories).elements()),
        "Extensions on foreign types": sorted(owner for owner, *_ in (foreign - old_foreign).elements()),
    }


def changes(before, after):
    result = []
    for key in sorted(before.keys() | after.keys()):
        old, new = before.get(key, set()), after.get(key, set())
        removed, added = old - new, new - old
        # A signature edit can change the compiler identifier. Only pair
        # overloads if exactly one candidate remains on each side.
        # Swift also reports conditional copies of a conformance inherited
        # through refinements. If the unconditional conformance remains,
        # two unrelated refinements can each contribute one of those copies.
        inherited = key[1] == "conformance" and f"extension {key[0]} : {key[2]}" in old & new
        if not inherited and len(removed) == len(added) == 1:
            result.append((key[0], removed.pop(), added.pop()))
        else:
            result.extend((key[0], text, "") for text in sorted(removed))
            result.extend((key[0], "", text) for text in sorted(added))
    return result


def render(results, links=None):
    diff, diagnostics = defaultdict(list), defaultdict(list)
    for traits, (edits, warnings, _) in results.items():
        for edit in edits:
            diff[edit].append(traits)
        for warning in sorted(set(warnings)):
            diagnostics[warning].append(traits)

    def label(configs):
        return "Default and all traits" if len(configs) == 2 else configs[0] + " traits only"

    added = sum(not old for _, old, new in diff)
    removed = sum(not new for _, old, new in diff)
    modified = len(diff) - added - removed
    lines = ["## Public API changes", "",
             f"**{added} added · {modified} modified · {removed} removed**" if diff
             else "No declaration changes detected with default or all traits." if diagnostics
             else "No public API changes detected with default or all traits.", ""]
    if diagnostics:
        lines.extend(["> [!WARNING]", "> Swift detected potential breaking changes.", ""])
    else:
        lines.extend(["✅ No breaking changes detected by Swift.", ""])

    groups = defaultdict(list)
    for (owner, old, new), configs in sorted(diff.items()):
        link = (links or {}).get((owner, old, new))
        group = groups[label(configs), owner, link]
        if old:
            group.append("- " + old)
        if new:
            group.append("+ " + new)

    # Keep whole Markdown fences and reserve space for the comment marker and link.
    budget = 57000
    omitted = 0

    def append_block(title, language, entries):
        nonlocal budget, omitted
        header = f"{title}\n\n```{language}"
        budget -= len(header.encode()) + 8
        visible = []
        for entry in entries:
            size = len(entry.encode()) + 1
            if size > budget:
                omitted += 1
            else:
                visible.append(entry)
                budget -= size
        if visible:
            lines.extend([header, *visible, "```", ""])

    for traits, (_, _, summary) in results.items():
        if any(summary.values()):
            lines.extend([f"### API surface · {traits} traits", ""])
            for category, items in summary.items():
                if not items:
                    continue
                examples = sorted(set(items))
                preview = ", ".join(f"`{name}`" for name in examples[:8])
                if len(examples) > 8:
                    preview += ", …"
                entry = f"- **{category}** · {len(items)}" + (f" — {preview}" if preview else "")
                budget -= len(entry.encode()) + 1
                lines.append(entry)
            lines.append("")
    if diagnostics:
        append_block("### Compatibility", "", [f"{label(configs)} — {message}" for message, configs in diagnostics.items()])
    for (config, owner, link), entries in groups.items():
        title = f"**`{owner}`** · {config}"
        append_block(f"{title} · {link}" if link else title, "diff", entries)
    if omitted:
        lines.append(f"_{omitted} lines omitted due to the comment size limit._")
    return "\n".join(lines)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path)
    parser.add_argument("pr", type=Path)
    parser.add_argument("--github-output", type=Path)
    args = parser.parse_args(argv)
    results = compare(args.base.resolve(), args.pr.resolve())
    report(results, args.github_output)


def report(results, github_output, links=None):
    print(render(results, links))
    if github_output:
        has_changes = any(edits or warnings for edits, warnings, _ in results.values())
        with github_output.open("a") as output:
            print(f"has_changes={str(has_changes).lower()}", file=output)


if __name__ == "__main__":
    main()
