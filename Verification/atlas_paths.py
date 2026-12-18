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
