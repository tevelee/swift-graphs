import Graphs
import Testing

struct RouteCountCancellationTests {
    final class Vertex: Hashable {
        var onHash: () -> Void = {}

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

        func hash(into hasher: inout Hasher) {
            hasher.combine(ObjectIdentifier(self))
            onHash()
        }
    }

    enum Query: CaseIterable, Sendable {
        case shortest
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            case all
        #endif

        func count<G: IncidenceGraph, Count: Numeric>(in graph: G, from source: Vertex, to goal: Vertex, as type: Count.Type) -> Count?
        where G.VertexDescriptor == Vertex {
            switch self {
                case .shortest: return graph.shortestPathCount(from: source, to: goal, as: type)
                #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
                    case .all: return graph.pathCount(from: source, to: goal, as: type)
                #endif
            }
        }
    }

    @Test(arguments: Query.allCases)
    func interruptedLookupIsNotAnUnreachableDestination(_ query: Query) async throws {
        try await checkLookups(query, as: Int.self)
        try await checkLookups(query, as: Double.self)
    }

    // Only the query names the isolated goal. Interrupt each lookup in turn,
    // including the last read after all edges have been processed.
    private func checkLookups<Count: Numeric & Sendable>(_ query: Query, as type: Count.Type) async throws {
        var stop = 1
        while true {
            let interrupted = try await Task { [stop] in
                let source = Vertex()
                let goal = Vertex()
                let graph = LazyIncidenceGraph { (_: Vertex) -> [Vertex] in [] }
                let view = try graph.withTaskCancellation { $0 }
                var reads = 0
                var lateReads = 0
                source.onHash = { if Task.isCancelled { lateReads += 1 } }
                goal.onHash = {
                    reads += 1
                    if reads == stop { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let count = query.count(in: view, from: source, to: goal, as: type)
                #expect(lateReads == 0)
                if !Task.isCancelled {
                    #expect(count == 0)
                    return false
                }
                #expect(count == nil)
                #expect(reads == stop)
                #expect(query.count(in: graph, from: source, to: goal, as: type) == 0)
                return true
            }.value
            if !interrupted { break }
            stop += 1
        }
        #expect(stop > 1)
    }

    @Test(arguments: Query.allCases)
    func alreadyCancelledQueryDoesNotReadTheSource(_ query: Query) async throws {
        try await Task {
            let source = Vertex()
            let graph = LazyIncidenceGraph { (_: Vertex) -> [Vertex] in [] }
            let view = try graph.withTaskCancellation { $0 }
            var reads = 0
            source.onHash = { reads += 1 }
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(query.count(in: view, from: source, to: source, as: Int.self) == nil)
            #expect(reads == 0)
            #expect(query.count(in: graph, from: source, to: source, as: Int.self) == 1)
        }.value
    }
}
