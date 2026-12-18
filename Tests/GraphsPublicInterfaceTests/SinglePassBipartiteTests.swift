import Graphs
import Testing

struct SinglePassBipartiteTests {
    enum Read: CaseIterable, Sendable { case left, right, vertices, destination }

    /// Each operation gets a fresh graph. Reopening its vertex list yields no more vertices.
    private struct Jobs: BipartiteGraph, VertexListGraph, IncidenceGraph {
        let listing = AnyIterator([0, 2, 1, 3].makeIterator())
        let links = [SimpleEdge(source: 0, destination: 2), SimpleEdge(source: 3, destination: 1)]
        var read: (Read) -> Void = { _ in }
        var onRow: () -> Void = {}
        var vertexCount: Int { 4 }
        func vertices() -> AnyIterator<Int> {
            read(.vertices)
            return listing
        }
        func leftPartition() -> Range<Int> {
            read(.left)
            return 0 ..< 2
        }
        func rightPartition() -> Range<Int> {
            read(.right)
            return 2 ..< 4
        }
        func partition(of vertex: Int) -> BipartitePartition? {
            if leftPartition().contains(vertex) { return .left }
            return rightPartition().contains(vertex) ? .right : nil
        }

        func outgoingEdges(of vertex: Int) -> [SimpleEdge<Int>] {
            onRow()
            return links.filter { $0.source == vertex }
        }

        func source(of edge: SimpleEdge<Int>) -> Int? { edge.source }
        func destination(of edge: SimpleEdge<Int>) -> Int? {
            read(.destination)
            return Task.isCancelled ? nil : edge.destination
        }
    }

    @Test func assignedSidesCheckBothEdgeDirections() throws {
        // The edge from 3 to 1 lies entirely on the left, then entirely on the right.
        #expect(Jobs().bipartiteView { $0 == 2 ? .right : .left } == nil)
        #expect(Jobs().bipartiteView { $0 == 0 ? .left : .right } == nil)
        let view = try #require(Jobs().bipartiteView { $0 < 2 ? .left : .right })
        #expect(Array(view.leftPartition()) == [0, 1])
        #expect(Array(view.rightPartition()) == [2, 3])
    }

    @Test func cancelledAssignmentDoesNotReturnAPartialView() async {
        await Task {
            var assigned: [Int] = []
            let completed = try? Jobs().withTaskCancellation { graph in
                let view = graph.bipartiteView { vertex in
                    assigned.append(vertex)
                    withUnsafeCurrentTask { $0?.cancel() }
                    return .left
                }
                #expect(view == nil)
                return true
            }
            #expect(completed == nil)
            #expect(assigned == [0])
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test(arguments: Read.allCases)
        func interruptedInputsDoNotInvalidateACertificate(_ stop: Read) async {
            await Task {
                let result = Jobs().maximumMatching()
                var reads: [Read] = []
                let jobs = Jobs(read: { step in
                    reads.append(step)
                    if step == stop { withUnsafeCurrentTask { $0?.cancel() } }
                })
                let completed = try? jobs.withTaskCancellation { graph in
                    // Check the verifier itself before the outer scope can replace the error.
                    #expect(throws: CancellationError.self) { try result.verify(in: graph) }
                    return true
                }
                #expect(completed == nil)
                #expect(reads.last == stop)
            }.value
        }

        @Test func cancelledVerificationStopsOpeningRows() async {
            await Task {
                var rows = 0
                let jobs = Jobs(onRow: {
                    rows += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                })
                let result = Jobs().maximumMatching(using: .hungarian(minimizing: .edge { $0.source }))
                #expect(throws: CancellationError.self) {
                    try jobs.withTaskCancellation { graph in try result.verify(in: graph) }
                }
                #expect(rows == 1)
            }.value
        }

        @Test func emptyMatchingCannotHideAnAugmentingPath() throws {
            let empty = try #require(MatchingResult(matchingEdges: [], in: Jobs()))
            #expect(throws: VerificationError.augmentingPath) { _ = try empty.verify(in: Jobs()) }
        }

        @Test func bothStrategiesProveMaximumCardinality() throws {
            let input = InlineGraph(edges: [(0, 2), (3, 1)])
            let graph = try #require(input.bipartiteView { $0 < 2 ? .left : .right })
            let unweighted = graph.maximumMatching(using: .hopcroftKarp())
            let weighted = graph.maximumMatching(using: .hungarian(minimizing: .edge { $0.source }))
            for result in [unweighted, weighted] {
                #expect(result.matchingSize == 2)
                let cover = try result.verify(in: Jobs())
                #expect(cover == [0, 1])
            }
        }
    #endif
}
