"""Surface actual call-site errors, including the ones suppressed inside unavailable functions."""
from pathlib import Path
import re
import subprocess
import sys

work = Path(".build/study")
calls = Path("Tests/GraphsPublicInterfaceTests/TraitMessagesTests.swift").read_text()
client = work / "calls.swift"
client.write_text(calls.replace("@available(*, unavailable)", ""))
extra = Path(__file__).with_name("Probes.swift")


def errors(source, module):
    result = subprocess.run(
        ["swiftc", "-typecheck", "-DGRAPHS_USES_TRAITS", "-I", module, *sys.argv[3:], source],
        capture_output=True, text=True,
    )
    lines = sorted(line for line in result.stderr.splitlines() if re.search(r"\.swift:\d+:\d+: error:", line))
    if result.returncode != 1 or not lines:
        sys.exit(f"Expected client diagnostics for {source}\n{result.stderr}")
    return lines


before, after = sys.argv[1:3]
baseline = errors(client, before)
proposed = errors(client, after)
for name, lines in [("before", baseline), ("after", proposed)]:
    (work / f"{name}.errors").write_text("\n".join(lines) + "\n")
if baseline != proposed or any("is unavailable:" not in line for line in proposed):
    sys.exit("Check .build/study/before.errors and after.errors")
print(f"{len(proposed)} matching Core diagnostics")

expected = ["Pathfinding"] * 3 + ["Generation", "Analysis", "Connectivity", "Analysis",
                                    "Connectivity", "Connectivity", "Optimization"]
for name, module in [("before", before), ("after", after)]:
    lines = errors(extra, module)
    (work / f"probes-{name}.errors").write_text("\n".join(lines) + "\n")
    lines.sort(key=lambda line: int(line.split(".swift:")[1].split(":")[0]))
    names = [re.search(r'Enable the "(\w+)" trait', line) for line in lines]
    actual = [match[1] for match in names if match]
    print(f"{name}: {len(actual)} trait messages for {len(expected)} extra calls")
    if name == "after" and (actual != expected or len(lines) != len(expected)):
        sys.exit("Inspect .build/study/probes-after.errors")

# This client is invalid with Pathfinding enabled too. Show how preserving the
# original generic requirement changes which problem the compiler reports first.
generic = work / "generic.swift"
generic.write_text("""import Graphs
func route<G: IncidenceGraph, W>(_ graph: G, from a: G.VertexDescriptor, to b: G.VertexDescriptor, weight: CostDefinition<G, W>) where G.VertexDescriptor: Hashable {
    _ = graph.shortestPath(from: a, to: b, weight: weight)
}
""")
for name, module in [("before", before), ("after", after)]:
    print(name, *errors(generic, module))
