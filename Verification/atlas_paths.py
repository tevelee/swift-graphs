"""NetworkX references and edge-by-edge checks for paths returned by GraphProbe."""
import networkx as nx


def route_edges(route, request, *, undirected=False):
    """Resolve the worker's oriented edge IDs back to input edges, preserving parallel arcs."""
    vertices, ids = route["vertices"], route["edges"]
    if (len(vertices) != len(ids) + 1 or vertices[0] != route["source"] or vertices[-1] != route["destination"]
            or any(v not in range(request["count"]) for v in vertices)):
        raise ValueError("invalid route vertices or endpoints")
    edges = request["edges"]
    for u, v, encoded in zip(vertices, vertices[1:], ids):
        if encoded not in range(len(edges) * (2 if undirected else 1)):
            raise ValueError(f"unknown edge {encoded}")
        flipped, i = divmod(encoded, len(edges))
        edge = edges[i]
        if (edge["source"], edge["target"]) != ((v, u) if flipped else (u, v)):
            raise ValueError(f"edge {encoded} does not connect {u} to {v}")
        yield i


def eulerian(graph):
    # Swift ignores isolates. Every nonempty Atlas fixture has at least one edge.
    active = graph.subgraph([v for v, degree in graph.degree if degree])
    if not active:
        return False, False
    return nx.has_eulerian_path(active), nx.is_eulerian(active)


def check_eulerian(result, request, *, undirected):
    if result["rereads"]:
        raise ValueError(f"single-pass input read twice: {result['rereads']}")
    for kind in ("Path", "Cycle"):
        route = result.get(kind.lower())
        if any(result[prefix + kind] != (route is not None) for prefix in ("has", "bfs", "dfs")):
            raise ValueError(f"Eulerian {kind} disagrees with eligibility checks")
        if route is None:
            continue
        if kind == "Cycle" and route["source"] != route["destination"]:
            raise ValueError("open Eulerian cycle")
        if sorted(route_edges(route, request, undirected=undirected)) != list(range(len(request["edges"]))):
            raise ValueError("Eulerian walk must use each original edge once")
    return result["hasPath"], result["hasCycle"]


def signed_cases(index, request):
    if not request["count"]:
        return
    # Vertex potential differences cancel around every cycle, so finite shortest
    # paths still exist even where the transformed arc costs are negative.
    arcs = [dict(e, weight=e["weight"] + 3 * (e["target"] - e["source"])) for e in request["edges"]]
    signed = dict(request, source=0, target=0, edges=arcs)
    graph = nx.MultiDiGraph()
    graph.add_nodes_from(request["order"])
    graph.add_weighted_edges_from((e["source"], e["target"], e["weight"]) for e in arcs)
    matrix = []
    for source in graph:
        costs = nx.single_source_bellman_ford_path_length(graph, source)
        row = [costs.get(v) for v in graph]
        matrix.append(row)
        for strategy in ("bellmanFord", "spfa"):
            yield "distance/" + strategy, index, dict(signed, source=source), row
    for strategy in ("bellmanFordRows", "spfaRows"):
        yield "distance/" + strategy, index, dict(signed, order=list(reversed(request["order"]))), matrix
    for strategy in ("johnson", "floydWarshall"):
        yield "distance/" + strategy, index, signed, matrix

    # Alternate cycle-free inputs with a negative return trip. Only sources
    # that can reach the trip should report a negative cycle.
    if index % 2:
        first = arcs[0]
        back = dict(source=first["target"], target=first["source"], weight=-1 - first["weight"], capacity=1)
        graph.add_edge(back["source"], back["target"], weight=back["weight"])
        signed = dict(signed, edges=arcs + [back])
    for source in graph:
        try:
            nx.single_source_bellman_ford_path_length(graph, source)
            cycle = False
        except nx.NetworkXUnbounded:
            cycle = True
        for strategy in ("negativeCycleBellmanFord", "negativeCycleSPFA"):
            yield "distance/" + strategy, index, dict(signed, source=source), cycle


def check_distances(row, request, source):
    if len(row) != request["count"]:
        raise ValueError("incomplete distance row")
    for destination, cell in enumerate(row):
        path, distance = cell.get("path"), cell.get("distance")
        if (path is None) != (distance is None):
            raise ValueError("finite distance and route must appear together")
        if path is None:
            continue
        if path["source"] != source or path["destination"] != destination:
            raise ValueError("shortest path has incorrect endpoints")
        if len(set(path["vertices"])) != len(path["vertices"]):
            raise ValueError("shortest path repeats a vertex")
        if sum(request["edges"][i]["weight"] for i in route_edges(path, request)) != distance:
            raise ValueError("route cost disagrees with distance")
    return [cell.get("distance") for cell in row]


def distance_cases(index, graph, undirected, request):
    # The matrix supports one edge per ordered pair. The multigraph remains
    # the reference, so retaining the wrong parallel cost changes the answer.
    cheapest = {}
    for edge in request["edges"]:
        pair = edge["source"], edge["target"]
        if pair not in cheapest or edge["weight"] < cheapest[pair]["weight"]:
            cheapest[pair] = edge
    matrix = dict(request, edges=list(cheapest.values()))
    reverse = graph.reverse(copy=False)
    for source in graph:
        query = dict(request, source=source, target=source)

        def distances(view):
            costs = nx.single_source_dijkstra_path_length(view, source)
            return [costs.get(v) for v in graph]

        expected = distances(graph)
        for strategy in ("weighted", "dial", "csr", "coo"):
            yield "distance/" + strategy, index, query, expected
        yield "distance/matrix", index, dict(matrix, source=source, target=source), expected
        yield "distance/reversed", index, query, distances(reverse)
        yield "distance/undirected", index, query, distances(undirected)
        hops = nx.single_source_shortest_path_length(graph, source)
        yield "distance/hops", index, query, [hops.get(v) for v in graph]
