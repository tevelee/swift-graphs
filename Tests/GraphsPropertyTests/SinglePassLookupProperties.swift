import GraphChecks
import Graphs
import PropertyBased
import Testing

@Suite(.replaySeed)
struct SinglePassLookupProperties {
    // Each direction of each vertex has exactly one iterator. Original
    // positions identify parallel edges independently of the view order.
    private final class Rows: BidirectionalGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let arcs: [Arc]
        let outgoing: [AnyIterator<Int>]
        let incoming: [AnyIterator<Int>]

        init(_ spec: GraphSpec, onPull: ((Int) -> Void)? = nil) {
            arcs = spec.arcs
            func rows(_ endpoint: KeyPath<Arc, Int>) -> [AnyIterator<Int>] {
                spec.vertices.map { vertex in
                    AnyIterator(spec.arcs.indices.filter { spec.arcs[$0][keyPath: endpoint] == vertex }.makeIterator())
                }
            }
            let sources = rows(\.source)
            if let onPull {
                outgoing = sources.map { row in
                    AnyIterator {
                        guard let edge = row.next() else { return nil }
                        onPull(edge)
                        return edge
                    }
                }
            } else {
                outgoing = sources
            }
            incoming = rows(\.target)
        }

        func source(of edge: Int) -> Int? { arcs[edge].source }
        func destination(of edge: Int) -> Int? { arcs[edge].target }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> { outgoing[vertex] }
        func incomingEdges(of vertex: Int) -> AnyIterator<Int> { incoming[vertex] }
        func outDegree(of vertex: Int) -> Int { arcs.count { $0.source == vertex } }
        func inDegree(of vertex: Int) -> Int { arcs.count { $0.target == vertex } }
    }

    private enum First: CaseIterable {
        case lookup, incoming, outgoing
    }

    @Test func filteringAndSortingPreserveLookupAndBothRows() async {
        await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
            _ = check(spec)
        }
    }

    @Test func replaySortedFilterLookup() throws {
        var rng = try Replay.generator(for: "7H8X/0z4xr8dbq5IDbPMAHq/DtX52fzf7le8HMdE2Qo=")
        _ = check(GraphGen.graph().run(using: &rng))
    }

    @Test func smallGraphsKeepLoopsAndParallelEdgesInOrder() {
        // Each pair is absent, visible, hidden, tied or ordered backwards.
        let choices = [[], [0], [3], [1, 4], [2, 0]]
        for spec in SmallGraphs.upTo(2, loops: true, choices: choices) {
            guard check(spec) else { return }
        }
    }

    @Test func partialListingStopsAtTheFirstInternalEdge() {
        everyGraph(SmallGraphs.multi, "memoized listing prefix") { spec in
            let order = Array(spec.vertices.reversed())
            let edges = order.flatMap { vertex in spec.arcs.indices.filter { spec.arcs[$0].source == vertex } }
            var visited: [Int] = []
            let input = Rows(spec) { visited.append($0) }
            let graph = input.induced(by: order).orderingOutgoingEdges(by: >).memoized()
            var iterator = graph.edges().makeIterator()
            if iterator.next() != edges.first { return "first incidence" }
            if !visited.elementsEqual(edges.prefix(1)) { return "read past first incidence" }
            for vertex in order {
                let row = edges.filter { spec.arcs[$0].source == vertex }
                if !graph.outgoingEdges(of: vertex).elementsEqual(row.reversed()) { return "sorted row" }
            }
            if !IteratorSequence(iterator).elementsEqual(edges.dropFirst()) { return "resumed listing" }
            if visited != edges { return "revisited source" }
            return nil
        }
    }

    @Test func inducedListingAndSortedTraversalShareOneRead() {
        everyGraph(SmallGraphs.multi, "memoized induced listing") { spec in
            let order = Array(spec.vertices.reversed())
            let listing = order.flatMap { vertex in spec.arcs.indices.filter { spec.arcs[$0].source == vertex } }
            for listFirst in [false, true] {
                let input = SinglePassGraph(spec)
                let graph = input.induced(by: order).orderingOutgoingEdges(by: >).memoized()
                if listFirst, Array(graph.edges()) != listing { return "initial listing" }
                for vertex in order {
                    let outgoing = listing.filter { spec.arcs[$0].source == vertex }.reversed()
                    let incoming = spec.arcs.indices.filter { spec.arcs[$0].target == vertex }
                    for other in order {
                        let first = outgoing.first { spec.arcs[$0].target == other }
                        if graph.edge(from: vertex, to: other) != first { return "lookup from \(vertex) to \(other)" }
                    }
                    if !graph.outgoingEdges(of: vertex).elementsEqual(outgoing) { return "outgoing row at \(vertex)" }
                    if graph.incomingEdges(of: vertex) != incoming { return "incoming row at \(vertex)" }
                }
                if Array(graph.edges()) != listing { return "listing after traversal" }
                if graph.edgeCount != listing.count { return "edge count after traversal" }
                if input.reopened { return "reopened an input" }
            }
            return nil
        }
    }

    private func check(_ spec: GraphSpec) -> Bool {
        func visible(_ edge: Int) -> Bool { spec.arcs[edge].weight % 4 != 3 }
        func precedes(_ left: Int, _ right: Int) -> Bool {
            spec.arcs[left].weight % 3 < spec.arcs[right].weight % 3
        }

        // Break ties explicitly by input position. Only outgoing rows are
        // sorted. Reversal swaps the queries, including the lookup endpoints.
        let edges = spec.arcs.indices.filter(visible)
        let incoming = spec.vertices.map { vertex in edges.filter { spec.arcs[$0].target == vertex } }
        let outgoing = spec.vertices.map { vertex in
            edges.filter { spec.arcs[$0].source == vertex }.sorted { a, b in
                (spec.arcs[a].weight % 3, a) < (spec.arcs[b].weight % 3, b)
            }
        }

        func agrees<G: BidirectionalGraph & EdgeLookupGraph>(_ view: G, first: First, reversed: Bool) -> Bool
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            let graph = view.memoized()
            let copy = graph
            let context = "\(spec.testDescription), \(G.self), first \(first)"
            for vertex in spec.vertices {
                if first == .outgoing { _ = graph.outDegree(of: vertex) }
                if first == .incoming { _ = graph.inDegree(of: vertex) }
                for target in spec.vertices {
                    let expected = outgoing[vertex].first { spec.arcs[$0].target == target }
                    let source = reversed ? target : vertex
                    let destination = reversed ? vertex : target
                    let actual = copy.edge(from: source, to: destination)
                    guard expected == actual else {
                        Issue.record(
                            "\(context), lookup \(source) to \(destination), expected \(String(describing: expected)), got \(String(describing: actual))"
                        )
                        return false
                    }
                }
                let out = graph.outgoingEdges(of: vertex)
                let into = graph.incomingEdges(of: vertex)
                let expectedOut = reversed ? incoming[vertex] : outgoing[vertex]
                let expectedIn = reversed ? outgoing[vertex] : incoming[vertex]
                guard out == expectedOut, into == expectedIn else {
                    Issue.record(
                        "\(context), vertex \(vertex), expected rows \(expectedOut) / \(expectedIn), got \(out) / \(into)"
                    )
                    return false
                }
            }
            return true
        }

        for first in First.allCases {
            for reversed in [false, true] {
                let a = Rows(spec).filterEdges(where: visible).orderingOutgoingEdges(by: precedes)
                let b = Rows(spec).orderingOutgoingEdges(by: precedes).filterEdges(where: visible)
                if reversed {
                    guard agrees(a.reversed(), first: first, reversed: true), agrees(b.reversed(), first: first, reversed: true) else { return false }
                } else {
                    guard agrees(a, first: first, reversed: false), agrees(b, first: first, reversed: false) else { return false }
                }
            }
        }
        return true
    }
}

extension SinglePassLookupProperties {
    @Test func reversedSelectionsListOriginalRowsOnce() {
        everyGraph(SmallGraphs.multi, "reversed selection") { spec in
            let order = Array(spec.vertices.reversed())
            let edges = order.flatMap { vertex in spec.arcs.indices.filter { spec.arcs[$0].source == vertex } }
            for listFirst in [false, true] {
                let input = SinglePassGraph(spec)
                let graph = input.induced(by: order).orderingOutgoingEdges(by: >).reversed().memoized()
                if listFirst && Array(graph.edges()) != edges { return "initial listing" }
                for vertex in order {
                    let incoming = spec.arcs.indices.filter { spec.arcs[$0].source == vertex }.reversed()
                    let outgoing = spec.arcs.indices.filter { spec.arcs[$0].target == vertex }
                    for source in order {
                        let first = incoming.first { spec.arcs[$0].target == source }
                        if graph.edge(from: source, to: vertex) != first { return "lookup from \(source) to \(vertex)" }
                    }
                    if graph.outgoingEdges(of: vertex) != outgoing { return "outgoing row at \(vertex)" }
                    if !graph.incomingEdges(of: vertex).elementsEqual(incoming) { return "incoming row at \(vertex)" }
                }
                if graph.edgeCount != edges.count || Array(graph.edges()) != edges { return "listing after traversal" }
                if input.reopened { return "reopened an input" }
            }
            return nil
        }
    }

    @Test func nestedListingsReadOnlyTheirVisiblePrefix() {
        everyGraph(SmallGraphs.multi, "nested listing prefix") { spec in
            let order = Array(spec.vertices.reversed())
            let edges = order.flatMap { vertex in spec.arcs.indices.filter { spec.arcs[$0].source == vertex } }
            var pulls: [Int] = []
            let input = Rows(spec) { pulls.append($0) }
            let inner = input.induced(by: order).memoized(capacity: 1)
            let graph = inner.memoized().memoized()
            var listing = graph.edges().makeIterator()
            for (offset, edge) in edges.enumerated() {
                if listing.next() != edge { return "missing edge at \(offset)" }
                if !pulls.elementsEqual(edges.prefix(offset + 1)) { return "read past edge \(offset)" }
            }
            if listing.next() != nil { return "extra edge" }
            for vertex in order {
                let row = edges.filter { spec.arcs[$0].source == vertex }
                if graph.outgoingEdges(of: vertex) != row { return "lost row at \(vertex)" }
            }
            if pulls != edges { return "opened a source twice" }
            return nil
        }
    }
}
