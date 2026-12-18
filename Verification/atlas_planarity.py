"""Validate the witnesses returned by Swift Graphs on the simple projection."""
from itertools import combinations

import networkx as nx


def projection(request):
    graph = nx.Graph()
    graph.add_nodes_from(range(request["count"]))
    graph.add_edges_from((e["source"], e["target"]) for e in request["edges"] if e["source"] != e["target"])
    return graph


def check_embedding(result, request):
    graph = projection(request)
    rotation = result.get("rotation")
    if rotation is not None:
        if len(rotation) != len(graph) or any(sorted(rotation[v]) != sorted(graph[v]) for v in graph):
            raise ValueError("rotation does not match the simple projection")
        # Validate this rotation, even if NetworkX would choose a different one.
        embedding = nx.PlanarEmbedding()
        embedding.add_nodes_from(graph)
        try:
            embedding.set_data(dict(enumerate(rotation)))
            embedding.check_structure()
        except nx.NetworkXException as error:
            raise ValueError(f"invalid rotation: {error}") from error
        return True

    kind = result.get("kind")
    if kind not in ("K5", "K33"):
        raise ValueError("missing embedding or obstruction")
    witness = nx.Graph()
    for u, v in result["edges"]:
        if not graph.has_edge(u, v) or witness.has_edge(u, v):
            raise ValueError("unknown or repeated obstruction edge")
        witness.add_edge(u, v)
    # Suppress the internal vertices of the subdivided edges. Two paths
    # between the same branches cannot stand for two distinct simple edges.
    for vertex in list(witness):
        if witness.degree(vertex) == 2:
            u, v = witness[vertex]
            if witness.has_edge(u, v):
                raise ValueError("duplicate branch connection")
            witness.remove_node(vertex)
            witness.add_edge(u, v)
    expected = nx.complete_graph(5) if kind == "K5" else nx.complete_bipartite_graph(3, 3)
    if sorted(result["branches"]) != sorted(witness) or not nx.is_isomorphic(witness, expected):
        raise ValueError(f"invalid {kind} subdivision")
    return False


def check_drawing(points, request):
    if points is None:
        return None
    if len(points) != request["count"] or any(len(p) != 2 or any(type(c) is not int for c in p) for p in points):
        raise ValueError("expected one grid point per vertex")
    if len(set(map(tuple, points))) != len(points):
        raise ValueError("coincident vertices")
    graph = projection(request)

    def side(u, v, w):
        x, y = points[u]
        return (points[v][0] - x) * (points[w][1] - y) - (points[v][1] - y) * (points[w][0] - x)

    # A vertex on an edge also catches overlapping collinear segments.
    for u, v in graph.edges:
        for w in graph:
            if w != u and w != v and side(u, v, w) == 0:
                if min(points[u], points[v]) < points[w] < max(points[u], points[v]):
                    raise ValueError(f"vertex {w} lies on edge {u}-{v}")
    for (u, v), (a, b) in combinations(graph.edges, 2):
        if side(u, v, a) * side(u, v, b) < 0 and side(a, b, u) * side(a, b, v) < 0:
            raise ValueError(f"edges {u}-{v} and {a}-{b} cross")
    return len(points)
