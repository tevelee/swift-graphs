"""Differential checks against NetworkX, using the existing streaming GraphProbe."""
import argparse
import json
from pathlib import Path
import subprocess
import sys

import networkx as nx


def fixture(index, simple):
    """Assign direction, multiplicity and cost without changing the underlying simple graph."""
    graph = nx.MultiDiGraph()
    graph.add_nodes_from(range(len(simple)))
    edges = []

    def add(u, v, weight):
        graph.add_edge(u, v, key=len(edges), weight=weight)
        edges.append(dict(source=u, target=v, weight=weight, capacity=1))

    for i, (u, v) in enumerate(sorted(simple.edges)):
        if (index + i) % 2:
            u, v = v, u
        add(u, v, 1 + (u + 2 * v) % 7)
        if i % 4 == 0:
            add(u, v, 0)
        if i % 5 == 1:
            add(v, u, 2)
    if graph:
        add(0, 0, 0)
    request = dict(count=len(graph), edges=edges, order=list(graph), parameter=0)
    return graph, request


def cases(atlas):
    for index, simple in atlas:
        directed, request = fixture(index, simple)
        # Each stored arc is one undirected edge, even when it has a reciprocal.
        undirected = directed.to_undirected()
        # A bridge always has a single key. Global edge IDs keep reciprocal arcs distinct.
        bridges = [next(iter(undirected[u][v])) for u, v in nx.bridges(undirected)]
        expected = dict(vertices=sorted(nx.articulation_points(simple)), edges=sorted(bridges))
        yield "articulation/tarjan", index, request, expected
        yield "cliques/bronKerbosch", index, request, sorted(sorted(c) for c in nx.find_cliques(simple))
        planar = nx.check_planarity(simple)[0]
        for strategy in ("embedding", "leftRight", "eulerFormula"):
            yield "planarity/" + strategy, index, request, planar
        bound = len(simple) < 3 or simple.number_of_edges() <= 3 * len(simple) - 6
        yield "planarity/edgeBound", index, request, bound
        yield "drawing/observedLeftRight", index, request, len(simple) if planar else None
        for source in directed:
            distances = nx.single_source_dijkstra_path_length(directed, source)
            yield "distance/weighted", index, dict(request, source=source, target=source), [distances.get(v) for v in directed]


def normalize(operation, result):
    if operation == "articulation/tarjan":
        return {key: sorted(result[key]) for key in ("vertices", "edges")}
    if operation == "cliques/bronKerbosch":
        return sorted(sorted(clique) for clique in result)
    if operation == "drawing/observedLeftRight":
        if result is None:
            return None
        if not isinstance(result, list) or not all(isinstance(p, list) and len(p) == 2 for p in result):
            raise ValueError("invalid drawing")
        if len(set(map(tuple, result))) != len(result):
            raise ValueError("coincident vertices")
        return len(result)
    if operation == "planarity/embedding":
        if result.get("rotation") is not None:
            return True
        if result.get("kind") in ("K5", "K33"):
            return False
        raise ValueError("missing embedding or obstruction")
    return result


def compare(probe, operation, batch):
    # Bound each worker and retain the first unacknowledged input if it stops.
    data = b"".join(json.dumps(request).encode() + b"\n" for _, request, _ in batch)
    try:
        process = subprocess.run([probe, operation, "--stream"], input=data, stdout=subprocess.PIPE, timeout=90)
        lines = process.stdout.splitlines()
        status = process.returncode
    except subprocess.TimeoutExpired as error:
        lines = (error.stdout or b"").splitlines()
        status = "timeout"
    for i, (index, request, expected) in enumerate(batch):
        try:
            actual = normalize(operation, json.loads(lines[i]))
        except (IndexError, ValueError, TypeError, KeyError, AttributeError) as error:
            actual = f"invalid or missing response ({error}), worker status {status}"
        if actual != expected:
            sys.exit(f"atlas {index}, {operation}, expected {expected}, got {actual}\n"
                     f"Replay with GraphProbe {operation} on stdin\n{json.dumps(request)}")
    if status or len(lines) != len(batch):
        sys.exit(f"{operation} returned {len(lines)} responses for {len(batch)} queries, status {status}")
    print(f"{operation} passed {len(batch)} queries", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--probe", type=Path, default=Path(__file__).parent / ".build/debug/GraphProbe")
    parser.add_argument("--index", type=int, help="replay just this Graph Atlas entry")
    args = parser.parse_args()
    graphs = nx.graph_atlas_g()
    if args.index is not None and not 0 <= args.index < len(graphs):
        parser.error(f"--index must be in 0..{len(graphs) - 1}")
    atlas = enumerate(graphs) if args.index is None else [(args.index, graphs[args.index])]
    batches = {}
    for operation, index, request, expected in cases(atlas):
        batches.setdefault(operation, []).append((index, request, expected))
    print(f"NetworkX {nx.__version__}", flush=True)
    for operation, batch in batches.items():
        compare(args.probe, operation, batch)


if __name__ == "__main__":
    main()
