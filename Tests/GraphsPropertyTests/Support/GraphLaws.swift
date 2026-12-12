import Graphs
import Testing

/// The endpoints of one edge. Representations are compared as multisets of these.
struct Endpoints<Vertex: Hashable>: Hashable, CustomStringConvertible {
    var source: Vertex
    var destination: Vertex

    init(_ source: Vertex, _ destination: Vertex) {
        self.source = source
        self.destination = destination
    }

    var description: String { "\(source)→\(destination)" }
}

func multiset<Element: Hashable>(_ elements: some Sequence<Element>) -> [Element: Int] {
    elements.reduce(into: [:]) { $0[$1, default: 0] += 1 }
}

/// Broken laws gathered by ``GraphLaws/violations(_:)`` instead of being recorded as issues.
final class LawViolations: @unchecked Sendable {
    var messages: [String] = []
}

/// Protocol laws checked against a graph's mathematical definition.
///
/// Every requirement of a protocol must agree with the expected vertices and edges, and with the
/// other requirements: an outgoing edge starts at its vertex, a degree counts its edges, and an
/// edge lookup succeeds exactly for an existing pair.
///
/// A broken law is recorded as a test issue, unless it happens inside ``violations(_:)``.
enum GraphLaws {
    @TaskLocal static var collector: LawViolations?

    /// Runs `body` and returns the laws it broke, without recording issues.
    ///
    /// Exhaustive checks use this to stop at the first graph that breaks a law.
    static func violations(_ body: () -> Void) -> [String] {
        let collector = LawViolations()
        $collector.withValue(collector, operation: body)
        return collector.messages
    }

    private static func check(_ holds: Bool, _ message: @autoclosure () -> String, _ sourceLocation: SourceLocation) {
        guard !holds else { return }
        if let collector {
            collector.messages.append(message())
        } else {
            Issue.record(Comment(rawValue: message()), sourceLocation: sourceLocation)
        }
    }

    /// `IncidenceGraph` and `VertexListGraph`: vertices are distinct and outgoing edges match `arcs`.
    static func incidence<G: IncidenceGraph & VertexListGraph>(
        _ graph: G,
        vertices expected: [G.VertexDescriptor],
        arcs: [Endpoints<G.VertexDescriptor>],
        _ name: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) where G.VertexDescriptor: Hashable {
        let listed = Array(graph.vertices())
        let distinct = Set(listed).count == listed.count
        let sameVertices = Set(listed) == Set(expected) && listed.count == expected.count
        let counted = graph.vertexCount == listed.count
        check(distinct, "\(name): vertices() repeats a vertex", sourceLocation)
        check(sameVertices, "\(name): vertices() \(listed) ≠ \(expected)", sourceLocation)
        check(counted, "\(name): vertexCount \(graph.vertexCount) ≠ \(listed.count)", sourceLocation)

        var outgoing: [Endpoints<G.VertexDescriptor>] = []
        for vertex in listed {
            let edges = Array(graph.outgoingEdges(of: vertex))
            let degree = graph.outDegree(of: vertex)
            check(degree == edges.count, "\(name): outDegree(\(vertex)) \(degree) ≠ \(edges.count)", sourceLocation)
            for edge in edges {
                let source = graph.source(of: edge)
                guard let destination = graph.destination(of: edge) else {
                    check(false, "\(name): outgoing edge of \(vertex) has no destination", sourceLocation)
                    continue
                }
                let starts = source == vertex
                check(starts, "\(name): outgoing edge of \(vertex) starts at \(String(describing: source))", sourceLocation)
                outgoing.append(Endpoints(vertex, destination))
            }
        }
        let matches = multiset(outgoing) == multiset(arcs)
        let shown = (outgoing.map(\.description).sorted(), arcs.map(\.description).sorted())
        check(matches, "\(name): outgoing edges \(shown.0) ≠ \(shown.1)", sourceLocation)
    }

    /// `EdgeListGraph`: `edges()` lists `arcs` once each and `edgeCount` counts them.
    static func edgeList<G: IncidenceGraph & EdgeListGraph>(
        _ graph: G,
        arcs: [Endpoints<G.VertexDescriptor>],
        _ name: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) where G.VertexDescriptor: Hashable {
        let edges = Array(graph.edges())
        let counted = graph.edgeCount == edges.count
        check(counted, "\(name): edgeCount \(graph.edgeCount) ≠ \(edges.count)", sourceLocation)
        let listed = edges.compactMap { edge in
            graph.source(of: edge).flatMap { source in graph.destination(of: edge).map { Endpoints(source, $0) } }
        }
        let resolved = listed.count == edges.count
        check(resolved, "\(name): an edge from edges() has no endpoints", sourceLocation)
        let matches = multiset(listed) == multiset(arcs)
        check(matches, "\(name): edges() \(listed) ≠ \(arcs)", sourceLocation)
    }

    /// `BidirectionalGraph`: incoming edges end at their vertex, cover `arcs`, and degree counts each incidence once.
    static func bidirectional<G: BidirectionalGraph & VertexListGraph>(
        _ graph: G,
        arcs: [Endpoints<G.VertexDescriptor>],
        _ name: String,
        undirected: Bool = false,
        sourceLocation: SourceLocation = #_sourceLocation
    ) where G.VertexDescriptor: Hashable {
        var incoming: [Endpoints<G.VertexDescriptor>] = []
        for vertex in graph.vertices() {
            let edges = Array(graph.incomingEdges(of: vertex))
            let inDegree = graph.inDegree(of: vertex)
            check(inDegree == edges.count, "\(name): inDegree(\(vertex)) \(inDegree) ≠ \(edges.count)", sourceLocation)
            // The input to this law already contains both orientations of each undirected edge.
            let expected =
                arcs.lazy.filter { $0.source == vertex }.count
                + (undirected ? 0 : arcs.lazy.filter { $0.destination == vertex }.count)
            check(graph.degree(of: vertex) == expected, "\(name): expected degree \(expected) at \(vertex)", sourceLocation)
            check(graph.isLeaf(vertex: vertex) == (expected == 1), "\(name): wrong leaf status at \(vertex)", sourceLocation)
            for edge in edges {
                let destination = graph.destination(of: edge)
                guard let source = graph.source(of: edge) else {
                    check(false, "\(name): incoming edge of \(vertex) has no source", sourceLocation)
                    continue
                }
                let ends = destination == vertex
                check(ends, "\(name): incoming edge of \(vertex) ends at \(String(describing: destination))", sourceLocation)
                incoming.append(Endpoints(source, vertex))
            }
        }
        let matches = multiset(incoming) == multiset(arcs)
        check(matches, "\(name): incoming edges \(incoming) ≠ \(arcs)", sourceLocation)
    }

    /// `EdgeLookupGraph`: a lookup finds an edge with the requested endpoints exactly when one exists.
    static func lookup<G: EdgeLookupGraph & IncidenceGraph & VertexListGraph>(
        _ graph: G,
        arcs: [Endpoints<G.VertexDescriptor>],
        _ name: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) where G.VertexDescriptor: Hashable {
        let present = Set(arcs)
        let vertices = Array(graph.vertices())
        for source in vertices {
            for destination in vertices {
                let found = graph.edge(from: source, to: destination)
                let exists = present.contains(Endpoints(source, destination))
                let agrees = (found != nil) == exists
                check(agrees, "\(name): edge(from: \(source), to: \(destination)) found \(found != nil), exists \(exists)", sourceLocation)
                if let found {
                    let correct = graph.source(of: found) == source && graph.destination(of: found) == destination
                    check(correct, "\(name): edge(from: \(source), to: \(destination)) has other endpoints", sourceLocation)
                }
            }
        }
    }

    /// Inline and family graphs return one adjacent vertex per outgoing edge.
    static func adjacency<G: AdjacencyGraph & IncidenceGraph & VertexListGraph>(
        _ graph: G,
        _ name: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) where G.VertexDescriptor: Hashable {
        for vertex in graph.vertices() {
            let adjacent = multiset(graph.adjacentVertices(of: vertex))
            let destinations = multiset(graph.outgoingEdges(of: vertex).compactMap { graph.destination(of: $0) })
            let matches = adjacent == destinations
            check(matches, "\(name): adjacentVertices(\(vertex)) \(adjacent) ≠ successors \(destinations)", sourceLocation)
        }
    }

    /// Adjacency lists and matrices include both successors and predecessors.
    ///
    /// This is the default for bidirectional graphs with hashable vertices.
    static func neighborhood<G: AdjacencyGraph & BidirectionalGraph & VertexListGraph>(
        _ graph: G,
        _ name: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) where G.VertexDescriptor: Hashable {
        for vertex in graph.vertices() {
            let adjacent = Set(graph.adjacentVertices(of: vertex))
            let successors = graph.outgoingEdges(of: vertex).compactMap { graph.destination(of: $0) }
            let predecessors = graph.incomingEdges(of: vertex).compactMap { graph.source(of: $0) }
            let neighbors = Set(successors + predecessors)
            let matches = adjacent == neighbors
            check(matches, "\(name): adjacentVertices(\(vertex)) \(adjacent) ≠ neighbors \(neighbors)", sourceLocation)
        }
    }

    /// Every law except the neighborhood, for a graph that conforms to every read protocol.
    static func all<G: BidirectionalGraph & VertexListGraph & EdgeListGraph & EdgeLookupGraph>(
        _ graph: G,
        vertices: [G.VertexDescriptor],
        arcs: [Endpoints<G.VertexDescriptor>],
        _ name: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) where G.VertexDescriptor: Hashable {
        incidence(graph, vertices: vertices, arcs: arcs, name, sourceLocation: sourceLocation)
        edgeList(graph, arcs: arcs, name, sourceLocation: sourceLocation)
        bidirectional(graph, arcs: arcs, name, sourceLocation: sourceLocation)
        lookup(graph, arcs: arcs, name, sourceLocation: sourceLocation)
    }
}
