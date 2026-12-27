import Graphs
import Testing

struct WeakIncidenceCancellationTests {
    private final class Vertex: Hashable {
        var onHash: (() -> Void)?

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            onHash?()
            hasher.combine(ObjectIdentifier(self))
        }
    }

    // Only the last row contains an edge. A cancellation there must also
    // prevent BFS from asking about symmetry after reading the forward rows.
    private final class Input: UndirectedIncidenceGraph, VertexListGraph {
        let first = Vertex()
        let last = Vertex()
        var onDestination: (() -> Void)?
        var lateSymmetryReads = 0

        func vertices() -> [Vertex] { [first, last] }
        func outgoingEdges(of vertex: Vertex) -> [Int] { vertex === last ? [0] : [] }
        func source(of edge: Int) -> Vertex? { last }
        func destination(of edge: Int) -> Vertex? {
            onDestination?()
            return first
        }
        func edgeIdentity(of edge: Int) -> Int { edge }
        var exposesBothIncidences: Bool {
            if Task.isCancelled { lateSymmetryReads += 1 }
            return false
        }
    }

    enum Stop: CaseIterable, Sendable {
        case registration, destination, lookup
    }

    enum Strategy: CaseIterable, Sendable {
        case breadthFirst, depthFirst
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            case components, articulation
        #endif
        #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
            case prim
        #endif
    }

    @Test(arguments: Strategy.allCases, Stop.allCases)
    func interruptedIndexSkipsLaterReads(_ strategy: Strategy, stop: Stop) async {
        await Task {
            let input = Input()
            var resolving = false
            var lateHashes = 0
            input.first.onHash = {
                if Task.isCancelled { lateHashes += 1 }
                if resolving && stop == .lookup { withUnsafeCurrentTask { $0?.cancel() } }
            }
            input.last.onHash = {
                if Task.isCancelled { lateHashes += 1 }
                if stop == .registration { withUnsafeCurrentTask { $0?.cancel() } }
            }
            input.onDestination = {
                resolving = true
                if stop == .destination { withUnsafeCurrentTask { $0?.cancel() } }
            }
            try? input.withTaskCancellation { graph in
                switch strategy {
                    case .breadthFirst: #expect(graph.bipartition(using: .bfs()) == nil)
                    case .depthFirst: #expect(graph.bipartition(using: .dfs()) == nil)
                    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
                        case .components: #expect(graph.connectedComponents().components.isEmpty)
                        case .articulation: #expect(graph.articulationPoints().bridges.isEmpty)
                    #endif
                    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
                        case .prim: #expect(graph.minimumSpanningForest(using: .prim(weight: .uniform(1))).vertices().isEmpty)
                    #endif
                }
            }
            #expect(Task.isCancelled)
            #expect(lateHashes == 0)
            #expect(input.lateSymmetryReads == 0)
        }.value
    }
}
