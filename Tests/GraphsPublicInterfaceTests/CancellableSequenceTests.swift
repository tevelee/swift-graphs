import Graphs
import Testing

struct CancellableSequenceTests {
    private final class Input: BipartiteGraph, VertexListGraph, IncidenceGraph {
        let stop: Int?
        var trace: [String] = []
        var rightVertices = [2, 3]
        var allVertices = [0, 1, 2, 3]

        init(stop: Int? = nil) { self.stop = stop }

        func read(_ operation: String) {
            trace.append(operation)
            if trace.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
        }

        private func listing(_ name: String, _ values: [Int]) -> AnySequence<Int> {
            read(name)
            return AnySequence {
                self.read("\(name).makeIterator")
                var iterator = values.makeIterator()
                return AnyIterator {
                    self.read("\(name).next")
                    return iterator.next()
                }
            }
        }

        var vertexCount: Int { 4 }
        func vertices() -> AnySequence<Int> { listing("vertices", allVertices) }
        func leftPartition() -> AnySequence<Int> { listing("left", [0, 1]) }
        func rightPartition() -> AnySequence<Int> { listing("right", rightVertices) }
        func partition(of vertex: Int) -> BipartitePartition? {
            read("partition")
            return vertex < 2 ? .left : .right
        }

        // Two independent pairs with opposite edge orientations.
        func outgoingEdges(of vertex: Int) -> AnySequence<Int> { listing("row \(vertex)", outDegree(of: vertex) == 1 ? [vertex] : []) }
        func outDegree(of vertex: Int) -> Int { vertex == 0 || vertex == 3 ? 1 : 0 }
        func source(of edge: Int) -> Int? {
            read("source")
            return edge
        }
        func destination(of edge: Int) -> Int? {
            read("destination")
            return edge == 0 ? 2 : 1
        }
    }

    @Test(arguments: 1 ... 4)
    func interruptedListingYieldsNoElement(stop: Int) async {
        await Task {
            let input = Input(stop: stop)
            let result = try? input.withTaskCancellation { graph in
                input.read("before")
                let vertices = Array(graph.vertices())
                #expect(vertices.isEmpty)
                return vertices
            }
            #expect(result == nil)
            #expect(input.trace.count == stop)
        }.value
    }

    @Test(arguments: 0 ... 2)
    func restoringEdgesStopsAtTheFirstOverlap(index: Int) {
        let input = Input()
        input.rightVertices.insert(0, at: index)
        #expect(MatchingResult(matchingEdges: [0], in: input) == nil)
        #expect(input.trace.filter { $0 == "right.next" }.count == index + 1)
        #expect(!input.trace.contains("source"))
    }

    @Test(arguments: 0 ... 2)
    func verifyingStopsAtTheFirstOverlap(index: Int) throws {
        let saved = try #require(MatchingResult(matchingEdges: [0, 3], in: Input()))
        let input = Input()
        input.rightVertices.insert(0, at: index)
        #expect(throws: VerificationError.invalidPartition) { try saved.verify(in: input) }
        #expect(input.trace.filter { $0 == "right.next" }.count == index + 1)
        #expect(!input.trace.contains("vertices"))
    }

    @Test func aChangedPartitionCanStillBeDisjoint() throws {
        let saved = try #require(MatchingResult(matchingEdges: [0, 3], in: Input()))
        let edited = Input()
        edited.rightVertices = [2, 4]
        edited.allVertices = [0, 1, 2, 4]
        #expect(throws: VerificationError.invalidMatching) { try saved.verify(in: edited) }
    }

    @Test func aRepeatedPartitionMemberCannotBeRestored() {
        let input = Input()
        input.rightVertices.append(2)
        #expect(MatchingResult(matchingEdges: [0, 3], in: input) == nil)
    }

    @Test func restoringASinglePassSelection() throws {
        let input = Input()
        let edges = AnyIterator([3, 0].makeIterator())
        let restored = try #require(MatchingResult(matchingEdges: edges, in: input))
        #expect(restored.matchingEdges == [3, 0])
        #expect(restored.partner(of: 3) == 1 && restored.partner(of: 0) == 2)
        #expect(input.trace.filter { $0 == "source" || $0 == "destination" } == ["source", "destination", "source", "destination"])

        var visited: [Int] = []
        let overlapping = [0, 0, 3].lazy.map { edge in
            visited.append(edge)
            return edge
        }
        #expect(MatchingResult(matchingEdges: overlapping, in: input) == nil)
        #expect(visited == [0, 0])
    }

    // The first edge uses 0 and 2. Either endpoint is unavailable as a later
    // source, and 4 is outside both partitions.
    @Test(arguments: [0, 2, 4])
    func invalidSourceSkipsItsDestination(_ source: Int) {
        let input = Input()
        let edges = AnyIterator([0, source, 3].makeIterator())
        #expect(MatchingResult(matchingEdges: edges, in: input) == nil)
        #expect(input.trace.filter { $0 == "source" || $0 == "destination" } == ["source", "destination", "source"])
        #expect(edges.next() == 3)
    }

    @Test func cancellationWhileReadingSelectedEdges() async {
        for stop in 1 ... 3 {
            await Task {
                let input = Input()
                var reads = 0
                var iterator = [0, 3].makeIterator()
                let edges = AnyIterator<Int> {
                    reads += 1
                    if reads == stop { withUnsafeCurrentTask { $0?.cancel() } }
                    return iterator.next()
                }
                _ = try? input.withTaskCancellation { graph in
                    #expect(MatchingResult(matchingEdges: edges, in: graph) == nil)
                }
                #expect(Task.isCancelled && reads == stop)
                #expect(input.trace.filter { $0 == "source" }.count == stop - 1)
            }.value
        }
    }

    @Test func restoringEdgesStopsAtEachRead() async throws {
        let input = Input()
        let edges = [0, 3]
        let result = try #require(MatchingResult(matchingEdges: edges, in: input))
        #expect(result.matchingEdges == edges)
        #expect(result.partner(of: 1) == 3)
        #expect(result.matchedLeftVertices == [0, 1])
        #expect(result.matchedRightVertices == [2, 3])
        #expect(input.trace.filter { $0 == "left" || $0 == "right" }.sorted() == ["left", "right"])
        #expect(!input.trace.contains("partition"))

        let expected = ["before"] + input.trace
        for stop in 1 ... expected.count {
            await Task {
                let interrupted = Input(stop: stop)
                let completed = try? interrupted.withTaskCancellation { graph in
                    interrupted.read("before")
                    #expect(MatchingResult(matchingEdges: edges, in: graph) == nil)
                    return true
                }
                #expect(completed == nil)
                #expect(interrupted.trace == Array(expected.prefix(stop)))
            }.value
        }
    }

    @Test func repeatedVerticesCannotCertifyAMatching() throws {
        let input = Input()
        let result = try #require(MatchingResult(matchingEdges: [0, 3], in: input))
        input.rightVertices.append(2)
        #expect(throws: VerificationError.invalidPartition) { try result.verify(in: input) }
        input.rightVertices.removeLast()
        input.allVertices.append(1)
        #expect(throws: VerificationError.invalidPartition) { try result.verify(in: input) }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        enum Method: CaseIterable, Sendable {
            case hopcroftKarp, hungarian, blossom
        }

        private static func match(_ method: Method, in graph: CancellableGraphView<Input>) -> Int {
            graph.base.read("before")
            switch method {
                case .hopcroftKarp:
                    return graph.maximumMatching(using: .hopcroftKarp().observing { _ in graph.base.read("event") }).matchingSize
                case .hungarian:
                    let cost = CostDefinition<CancellableGraphView<Input>, Int>.edge { _ in
                        graph.base.read("cost")
                        return 1
                    }
                    return graph.maximumMatching(using: .hungarian(minimizing: cost).observing { _ in graph.base.read("event") }).matchingSize
                case .blossom:
                    return graph.maximumMatching(using: .blossom().observing { _ in graph.base.read("event") }).matchingSize
            }
        }

        @Test(arguments: Method.allCases)
        func matchingStopsAtEachInputRead(_ method: Method) async throws {
            let input = Input()
            let size = try input.withTaskCancellation { Self.match(method, in: $0) }
            #expect(size == 2)
            let expected = input.trace
            for stop in 1 ... expected.count {
                await Task {
                    let interrupted = Input(stop: stop)
                    let result = try? interrupted.withTaskCancellation { graph in
                        let count = Self.match(method, in: graph)
                        #expect(count == 0)
                        return count
                    }
                    #expect(result == nil)
                    #expect(interrupted.trace == Array(expected.prefix(stop)))
                }.value
            }
        }
    #endif
}
