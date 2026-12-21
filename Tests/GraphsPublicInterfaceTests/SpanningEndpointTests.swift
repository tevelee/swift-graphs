import Graphs
import Testing

struct SpanningEndpointTests {
    enum Stop: CaseIterable, Sendable {
        case source, destination, match
    }

    private final class Vertex: Hashable {
        var lateHashes = 0

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            if Task.isCancelled { lateHashes += 1 }
            hasher.combine(ObjectIdentifier(self))
        }
    }

    private final class Link: Equatable {
        var stop: Stop?
        var remaining = 1
        var lateReads = 0

        func read(_ point: Stop) {
            if Task.isCancelled { lateReads += 1 }
            guard point == stop else { return }
            remaining -= 1
            if remaining == 0 { withUnsafeCurrentTask { $0?.cancel() } }
        }

        static func == (lhs: Link, rhs: Link) -> Bool {
            lhs.read(.match)
            return lhs === rhs
        }
    }

    private struct Input: IncidenceGraph, VertexListGraph, EdgeListGraph {
        let start = Vertex()
        let end = Vertex()
        let link = Link()
        var lateWork: Int { start.lateHashes + end.lateHashes + link.lateReads }

        func vertices() -> [Vertex] { [start, end] }
        func edges() -> [Link] { [link] }
        func outgoingEdges(of vertex: Vertex) -> [Link] { vertex === start ? [link] : [] }
        func source(of edge: Link) -> Vertex? {
            edge.read(.source)
            return start
        }
        func destination(of edge: Link) -> Vertex? {
            edge.read(.destination)
            return end
        }
    }

    @Test(arguments: Stop.allCases)
    func lookupDiscardsInterruptedEndpoints(_ stop: Stop) async throws {
        try await Task {
            let input = Input()
            let forest = try input.withTaskCancellation { graph in
                try #require(MinimumSpanningForest(in: graph, vertices: input.vertices(), edges: input.edges(), totalWeight: 1))
            }
            input.link.stop = stop
            #expect(forest.source(of: input.link) == nil)
            #expect(forest.destination(of: input.link) == nil)
            #expect(!forest.contains(edge: input.link))
            #expect(input.lateWork == 0)
            #expect(Task.isCancelled)

            let ordinary = MinimumSpanningForest(in: input, vertices: input.vertices(), edges: input.edges(), totalWeight: 1)
            #expect(ordinary?.destination(of: input.link) === input.end)
        }.value
    }

    // A non-Equatable descriptor requires two identity reads to compare incidences.
    private struct Pair: UndirectedIncidenceGraph {
        struct Arc { let start: Int }
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Arc
        let link = Link()
        func outgoingEdges(of vertex: Int) -> [Arc] { [Arc(start: vertex)] }
        func source(of edge: Arc) -> Int? { edge.start }
        func destination(of edge: Arc) -> Int? { 1 - edge.start }
        func edgeIdentity(of edge: Arc) -> Int {
            link.read(.match)
            return 0
        }
    }

    @Test(arguments: [1, 2])
    func interruptedIdentityStopsTheComparison(_ read: Int) async throws {
        try await Task {
            let input = Pair()
            let edge = Pair.Arc(start: 0)
            let forest = try input.withTaskCancellation { graph in
                try #require(MinimumSpanningForest(in: graph, vertices: [0, 1], edges: [edge], totalWeight: 1))
            }
            #expect(forest.source(of: edge) == 0)
            input.link.stop = .match
            input.link.remaining = read
            #expect(forest.source(of: edge) == nil)
            #expect(Task.isCancelled)
            #expect(input.link.lateReads == 0)
        }.value
    }

    enum Construction: CaseIterable, Sendable {
        case supplied
        #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
            case kruskal, boruvka
        #endif
    }

    @Test(arguments: Construction.allCases, [Stop.source, .destination])
    func interruptedEndpointsAreNotIndexed(_ construction: Construction, _ stop: Stop) async {
        // The first read validates or selects the link. The second builds the incidence rows.
        for read in 1 ... 2 {
            await Task {
                let input = Input()
                input.link.stop = stop
                input.link.remaining = read
                #expect(throws: CancellationError.self) {
                    try input.withTaskCancellation { graph in
                        switch construction {
                            case .supplied:
                                let forest = MinimumSpanningForest(in: graph, vertices: input.vertices(), edges: input.edges(), totalWeight: 1)
                                #expect(forest == nil)
                            #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
                                case .kruskal:
                                    let forest = graph.minimumSpanningForest(using: .kruskal(weight: .uniform(1)))
                                    #expect(forest.totalWeight == 0)
                                case .boruvka:
                                    let forest = graph.minimumSpanningForest(using: .boruvka(weight: .uniform(1)))
                                    #expect(forest.totalWeight == 0)
                            #endif
                        }
                    }
                }
                #expect(input.lateWork == 0)
            }.value
        }
    }
}
