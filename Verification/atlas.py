"""Differential checks against NetworkX, using the existing streaming GraphProbe."""
import argparse
import json
from pathlib import Path
import subprocess
import sys

import networkx as nx

from atlas_planarity import check_drawing, check_embedding
from atlas_paths import check_distances, check_eulerian, distance_cases, eulerian, signed_cases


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


def partition(groups):
    return sorted(sorted(group) for group in groups)


def streamed_components(trace):
    if trace["rereads"]:
        raise ValueError(f"reopened a single-pass sequence: {trace['rereads']}")
    groups = trace["stream"]["groups"]
    if trace["eventCounts"] != list(range(len(groups) + 1)):
        raise ValueError("expected one completion per request")
    expected = partition(groups)
    for name in ("tarjan", "kosaraju", "stream"):
        run = trace[name]
        if run["events"] != run["groups"] or partition(run["groups"]) != expected:
            raise ValueError(f"{name} components or completion events disagree with stream")
    return expected


def forest_summary(graph):
    # A spanning forest has the original components and exactly V - C edges.
    # Compare weight, not the particular minimum chosen among tied edges.
    return dict(components=partition(nx.connected_components(graph)),
                edges=graph.number_of_edges(), weight=graph.size(weight="weight"))


def global_cut(graph):
    if len(graph) < 2:
        return None
    if not nx.is_connected(graph):
        return 0
    # Every bipartition separates vertex 0 from at least one other vertex.
    # A flow network needs one capacity per pair, including all parallel links.
    network = nx.Graph()
    for u, v, data in graph.edges(data=True):
        if u != v:
            capacity = network.get_edge_data(u, v, {}).get("capacity", 0)
            network.add_edge(u, v, capacity=capacity + data["weight"])
    return min(nx.minimum_cut_value(network, 0, v) for v in graph if v != 0)


def flow_cases(index, request):
    count = request["count"]
    if count < 2:
        return
    arcs = [dict(edge, capacity=(i + 1) % 4) for i, edge in enumerate(request["edges"])]
    # NetworkX needs a simple network. Aggregate only arcs in the same direction.
    network = nx.DiGraph()
    network.add_nodes_from(request["order"])
    for edge in arcs:
        u, v = edge["source"], edge["target"]
        capacity = network.get_edge_data(u, v, {}).get("capacity", 0)
        network.add_edge(u, v, capacity=capacity + edge["capacity"])
    source = index % count
    target = (source + count // 2) % count
    query = dict(request, source=source, target=target, edges=arcs)
    expected = nx.maximum_flow_value(network, source, target)
    for strategy in ("dinic", "edmondsKarp", "fordFulkerson"):
        yield "flow/" + strategy, index, query, expected


def check_flow(result, request):
    balances = [0] * request["count"]
    for edge, amount in zip(request["edges"], result["flows"], strict=True):
        if type(amount) is not int or not 0 <= amount <= edge["capacity"]:
            raise ValueError(f"invalid flow {amount} on {edge}")
        balances[edge["source"]] -= amount
        balances[edge["target"]] += amount
    balances[request["source"]] += result["value"]
    balances[request["target"]] -= result["value"]
    if any(balances):
        raise ValueError(f"unbalanced flow: {balances}")
    return result["value"]


def cases(atlas):
    for index, simple in atlas:
        directed, request = fixture(index, simple)
        # Each stored arc is one undirected edge, even when it has a reciprocal.
        undirected = directed.to_undirected()
        weak = partition(nx.weakly_connected_components(directed))
        strong = partition(nx.strongly_connected_components(directed))
        for strategy in ("dfs", "unionFind", "weakLabels"):
            yield "components/" + strategy, index, request, weak
        for strategy in ("tarjan", "kosaraju", "strongSinglePass"):
            yield "components/" + strategy, index, request, strong
        yield "euler/singlePass", index, request, eulerian(directed)
        trails = eulerian(undirected)
        yield "euler/undirected", index, request, trails
        yield "euler/split", index, request, trails
        # A bridge always has a single key. Global edge IDs keep reciprocal arcs distinct.
        bridges = [next(iter(undirected[u][v])) for u, v in nx.bridges(undirected)]
        expected = dict(vertices=sorted(nx.articulation_points(simple)), edges=sorted(bridges))
        yield "articulation/tarjan", index, request, expected
        optimum = forest_summary(nx.minimum_spanning_tree(undirected))
        for strategy in ("prim", "kruskal", "boruvka"):
            yield "forest/" + strategy, index, request, optimum
        yield "cut/stoerWagner", index, request, global_cut(undirected)
        yield "cliques/bronKerbosch", index, request, sorted(sorted(c) for c in nx.find_cliques(simple))
        planar = nx.check_planarity(simple)[0]
        for strategy in ("embedding", "leftRight", "eulerFormula"):
            yield "planarity/" + strategy, index, request, planar
        bound = len(simple) < 3 or simple.number_of_edges() <= 3 * len(simple) - 6
        yield "planarity/edgeBound", index, request, bound
        for strategy in ("observedLeftRight", "chrobakPayne"):
            yield "drawing/" + strategy, index, request, len(simple) if planar else None
        yield from flow_cases(index, request)
        yield from signed_cases(index, request)
        yield from distance_cases(index, directed, undirected, request)


def selected_links(result, request):
    ids = result["edges"]
    if len(set(ids)) != len(ids) or any(i not in range(len(request["edges"])) for i in ids):
        raise ValueError(f"unknown or repeated link in {ids}")
    expected = sorted(i for edge in ids for i in (2 * edge, 2 * edge + 1))
    if sorted(result["members"]) != expected:
        raise ValueError(f"expected incidences {expected}, got {result['members']}")
    return [request["edges"][i] for i in ids]


def normalize(operation, result, request):
    if operation == "components/strongSinglePass":
        return streamed_components(result)
    if operation.startswith("components/"):
        return partition(result)
    if operation.startswith("flow/"):
        return check_flow(result, request)
    if operation in ("distance/bellmanFord", "distance/spfa"):
        return check_distances(result, request, request["source"])
    if operation in ("distance/johnson", "distance/floydWarshall"):
        if len(result) != request["count"]:
            raise ValueError("incomplete distance matrix")
        return [check_distances(row, request, source) for source, row in enumerate(result)]
    if operation.startswith("euler/"):
        return check_eulerian(result, request, undirected=operation in ("euler/undirected", "euler/split"))
    if operation.startswith("forest/"):
        if sorted(result["vertices"]) != list(range(request["count"])):
            raise ValueError("incorrect forest vertices")
        graph = nx.MultiGraph()
        graph.add_nodes_from(result["vertices"])
        for edge in selected_links(result, request):
            graph.add_edge(edge["source"], edge["target"], weight=edge["weight"])
        summary = forest_summary(graph)
        if result["weight"] != summary["weight"]:
            raise ValueError("forest weight disagrees with selected links")
        return summary
    if operation == "cut/stoerWagner":
        if result is None:
            return None
        left, right = result["left"], result["right"]
        if not left or not right or sorted(left + right) != list(range(request["count"])):
            raise ValueError("invalid cut partition")
        crossing = [i for i, edge in enumerate(request["edges"])
                    if (edge["source"] in left) != (edge["target"] in left)]
        if sorted(result["edges"]) != crossing:
            raise ValueError(f"incorrect crossing links, expected {crossing}")
        if result["weight"] != sum(e["weight"] for e in selected_links(result, request)):
            raise ValueError("cut weight disagrees with crossing links")
        return result["weight"]
    if operation == "articulation/tarjan":
        selected_links(result, request)
        return {key: sorted(result[key]) for key in ("vertices", "edges")}
    if operation == "cliques/bronKerbosch":
        return sorted(sorted(clique) for clique in result)
    if operation.startswith("drawing/"):
        return check_drawing(result, request)
    if operation == "planarity/embedding":
        return check_embedding(result, request)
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
            actual = normalize(operation, json.loads(lines[i]), request)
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
