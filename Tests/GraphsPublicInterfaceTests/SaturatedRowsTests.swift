import Graphs
import Testing

struct SaturatedRowsTests {
    private final class Pipes: UndirectedIncidenceGraph, VertexListGraph {
        let exposesBothIncidences: Bool
        var listings = 0
        var rows: [Int] = []
        var endpoints: [Int] = []
        var identities: [Int] = []
        var stopAt: Int?

        init(symmetric: Bool = false) { exposesBothIncidences = symmetric }

        func vertices() -> [Int] {
            listings += 1
            return listings == 1 ? [1, 0, 1, 2] : []
        }

        func outgoingEdges(of vertex: Int) -> [Int] {
            defer { rows.append(vertex) }
            guard !rows.contains(vertex) else { return [] }
            // Two equal pipes 0 → 1, their reverse descriptors, a loop and an isolated pump.
            return [[0, 0], [1, 1, 2, 2], []][vertex]
        }

        func source(of edge: Int) -> Int? { edge == 0 ? 0 : 1 }
        func destination(of edge: Int) -> Int? {
            endpoints.append(edge)
            if endpoints.count == stopAt { withUnsafeCurrentTask { $0?.cancel() } }
            return edge == 1 ? 0 : 1
        }
        func edgeIdentity(of edge: Int) -> Int {
            identities.append(edge)
            return edge == 2 ? 1 : 0
        }
    }

    private let saved = MaximumFlowResult(
        flowValue: 2,
        edgeFlows: [0: 2, 1: 0, 2: 0],
        residualCapacities: [0: 0, 1: 2, 2: 0],
        cutEdges: [0, 0],
        sourceSideVertices: [0],
        sinkSideVertices: [1, 2]
    )

    @Test(arguments: [false, true])
    func repeatedPipesAndLoopIncidences(symmetric: Bool) {
        let pipes = Pipes(symmetric: symmetric)
        func inspect<G: Graph<Int, Int>>(_ graph: G) -> [Int] {
            let full: (G) -> [Int] = saved.saturatedEdges(in:)
            return full(graph)
        }
        #expect(inspect(pipes) == (symmetric ? [2, 0, 0] : [2, 2, 0, 0]))
        #expect(pipes.listings == 1 && pipes.rows == [1, 0, 2])
        #expect(pipes.identities == (symmetric ? [2, 2] : []))
        #expect(pipes.endpoints == (symmetric ? [1, 1, 2, 2, 0, 0] : []))
    }

    @Test func noListingUsesDistinctSavedDescriptors() {
        struct Unlisted: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int

            func outgoingEdges(of vertex: Int) -> [Int] {
                Issue.record("An unlisted graph has no row order")
                return []
            }
            func source(of edge: Int) -> Int? { nil }
            func destination(of edge: Int) -> Int? { nil }
        }
        let unlisted = Unlisted()
        #expect(saved.saturatedEdges(in: unlisted).sorted() == [0, 2])
    }

    @Test func cancelledLoopLookupStopsBeforePairingOrReadingAnotherRow() async {
        let saved = saved
        await Task {
            let pipes = Pipes(symmetric: true)
            pipes.stopAt = 4
            let full = try? pipes.withTaskCancellation { graph in
                let result = saved.saturatedEdges(in: graph)
                #expect(result.isEmpty)
                return result
            }
            #expect(full == nil)
            #expect(pipes.rows == [1])
            #expect(pipes.endpoints == [1, 1, 2, 2])
            #expect(pipes.identities == [2])
        }.value
    }
}
