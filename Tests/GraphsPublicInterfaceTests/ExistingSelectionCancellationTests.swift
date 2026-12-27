import Graphs
import Testing

struct ExistingSelectionCancellationTests {
    private final class Input: BidirectionalGraph, VertexListGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        var pulled: [Int] = []
        var opened: [Int] = []
        var interrupt = true
        func vertices() -> [Int] { [0, 1, 2] }
        var edgeCount: Int { 8 }
        func edges() -> AnySequence<Int> {
            AnySequence(
                (0 ..< edgeCount).lazy.map { edge in
                    self.pulled.append(edge)
                    if self.interrupt, edge == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                    return edge
                }
            )
        }
        func outgoingEdges(of vertex: Int) -> AnySequence<Int> {
            opened.append(vertex)
            return vertex == 0 ? edges() : AnySequence([])
        }
        func incomingEdges(of vertex: Int) -> AnySequence<Int> {
            opened.append(vertex)
            return vertex == 1 ? edges() : AnySequence([])
        }
        func outDegree(of vertex: Int) -> Int { vertex == 0 ? edgeCount : 0 }
        func inDegree(of vertex: Int) -> Int { vertex == 1 ? edgeCount : 0 }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { 1 }
    }

    enum Read: CaseIterable {
        case outgoing, incoming, neighbors, outDegree, inDegree, edges, edgeCount
    }

    @Test(arguments: Read.allCases, [false, true])
    func cancellingAnExistingSelectionStopsAtTheHiddenEdge(read: Read, byEdge: Bool) async {
        await Task {
            let input = Input()
            func check<G: BidirectionalGraph<Int, Int> & EdgeListGraph & AdjacencyGraph>(_ selection: G) {
                let finished: Void? = try? selection.withTaskCancellation { graph in
                    switch read {
                        case .outgoing: #expect(Array(graph.outgoingEdges(of: 0)).isEmpty)
                        case .incoming: #expect(Array(graph.incomingEdges(of: 1)).isEmpty)
                        case .neighbors: #expect(Array(graph.adjacentVertices(of: 0)).isEmpty)
                        case .outDegree: #expect(graph.outDegree(of: 0) == 0)
                        case .inDegree: #expect(graph.inDegree(of: 1) == 0)
                        case .edges: #expect(Array(graph.edges()).isEmpty)
                        case .edgeCount: #expect(graph.edgeCount == 0)
                    }
                }
                #expect(finished == nil)
                #expect(input.pulled == [0, 1, 2])
                #expect(!input.opened.contains(2))

                input.pulled.removeAll()
                #expect(Array(selection.outgoingEdges(of: 0)) == (byEdge ? [6] : []))
            }

            if byEdge {
                check(input.retainingEdges([6]))
            } else {
                let incoming = read == .incoming || read == .inDegree
                check(input.induced(by: [incoming ? 1 : 0, 2]))
            }
        }.value
    }

    @MainActor
    @Test func aReversedEdgeInducedSubgraphCanBeReadAgain() async throws {
        let input = Input()
        let selection = input.induced(byEdges: [6, 4]).reversed()
        let graph = try selection.withTaskCancellation { $0 }
        #expect(input.pulled.isEmpty)
        await Task { @MainActor in
            #expect(Array(graph.outgoingEdges(of: 1)).isEmpty)
            #expect(Task.isCancelled)
            #expect(input.pulled == [0, 1, 2])
        }.value
        input.interrupt = false
        #expect(Array(graph.outgoingEdges(of: 1)) == [4, 6])
    }

    @MainActor
    @Test(arguments: [false, true])
    func interruptedListingsKeepTheSinglePassRowForRetry(count: Bool) async throws {
        let input = Input()
        let cached = input.induced(by: [0, 1, 2]).filterEdges { $0 == 6 }.memoized()
        let checked = try cached.withTaskCancellation { $0 }
        await Task { @MainActor in
            if count {
                #expect(checked.edgeCount == 0)
            } else {
                #expect(Array(checked.edges()).isEmpty)
            }
            #expect(Task.isCancelled)
            #expect(input.pulled == [0, 1, 2])
            #expect(input.opened == [0])
        }.value
        input.interrupt = false
        #expect(Array(checked.edges()) == [6])
        #expect(cached.outgoingEdges(of: 0) == [6])
        #expect(input.pulled == Array(0 ..< 8))
        #expect(input.opened == [0, 1, 2])
    }
}
