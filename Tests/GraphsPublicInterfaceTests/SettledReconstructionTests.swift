import Graphs
import Testing

@MainActor
struct SettledReconstructionTests {
    private final class Chain: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var rows: [Int] = []
        var reads: [Int] = []
        var interrupt = false

        func outgoingEdges(of vertex: Int) -> [Int] {
            rows.append(vertex)
            return vertex < 3 ? [vertex] : []
        }

        func source(of edge: Int) -> Int? {
            reads.append(edge)
            if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
            return edge
        }

        func destination(of edge: Int) -> Int? { edge + 1 }
    }

    enum Stop: CaseIterable {
        case beforeQuery, duringSearch, duringReconstruction
    }

    enum OptIn: CaseIterable {
        case neither, search, reconstruction, both
    }

    @Test(arguments: Stop.allCases, OptIn.allCases)
    func explicitGraphRespectsBothViews(_ stop: Stop, optIn: OptIn) async throws {
        let input = Chain()
        let view = try input.withTaskCancellation { $0 }

        func check<G: IncidenceGraph, H: IncidenceGraph>(_ graph: G, in original: H) async
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int, H.VertexDescriptor == Int, H.EdgeDescriptor == Int {
            let paths = graph.search(
                from: 0,
                using: .bfs().observing(.vertexExamined) { vertex in
                    if stop == .duringSearch && vertex == 1 && input.interrupt { withUnsafeCurrentTask { $0?.cancel() } }
                }
            ).settledPaths()
            if stop == .duringReconstruction { #expect(paths.distance(to: 2) == 2) }
            let prefix = input.rows
            let cancellable = optIn != .neither
            await Task { @MainActor in
                input.interrupt = stop != .beforeQuery
                if stop == .beforeQuery { withUnsafeCurrentTask { $0?.cancel() } }
                let path = paths.path(to: 2, in: original)
                input.interrupt = false
                #expect(Task.isCancelled)
                #expect(path?.vertices == (cancellable ? nil : [0, 1, 2]))
            }.value

            if cancellable {
                if stop != .duringSearch { #expect(input.rows == prefix) }
                #expect(input.reads == (stop == .duringReconstruction ? [1] : []))
                #expect(paths.hasReached(2) == (stop == .duringReconstruction))
            }
            let beforeRetry = input.rows
            #expect(paths.path(to: 2, in: original)?.vertices == [0, 1, 2])
            if stop == .duringReconstruction { #expect(input.rows == beforeRetry) }
            #expect(paths.path(to: 3, in: original)?.vertices == [0, 1, 2, 3])
        }

        switch optIn {
            case .neither: await check(input, in: input)
            case .search: await check(view, in: input)
            case .reconstruction: await check(input, in: view)
            case .both: await check(view, in: view)
        }
    }
}
