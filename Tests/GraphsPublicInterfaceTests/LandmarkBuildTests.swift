#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    struct LandmarkBuildTests {
        private final class Isolates: BidirectionalGraph, VertexListGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            let vertexCount = 32
            var lists = 0
            var listed: [Int] = []
            var forward: [Int] = []
            var backward: [Int] = []
            var cancelOn: Int?

            func vertices() -> AnySequence<Int> {
                lists += 1
                return AnySequence(
                    (0 ..< vertexCount).lazy.map { vertex in
                        self.listed.append(vertex)
                        return vertex
                    }
                )
            }

            func outgoingEdges(of vertex: Int) -> [Int] {
                forward.append(vertex)
                if vertex == cancelOn { withUnsafeCurrentTask { $0?.cancel() } }
                return []
            }

            func incomingEdges(of vertex: Int) -> [Int] {
                backward.append(vertex)
                return []
            }

            func source(of edge: Int) -> Int? { nil }
            func destination(of edge: Int) -> Int? { nil }
        }

        @Test(arguments: [0, 1, 3, 40])
        func selectionReadsOnlyTheRequiredVertices(count: Int) {
            let graph = Isolates()
            let chosen = Array(0 ..< min(count, graph.vertexCount))
            let index = graph.landmarks(count: count, weight: .unit)
            #expect(index.landmarks == chosen)
            #expect(graph.lists == min(1, count))
            #expect(graph.listed == chosen)
            #expect(graph.forward == chosen)
            #expect(graph.backward == chosen)
        }

        private struct Length: NonnegativeWeight, AdditiveArithmetic, Comparable {
            let value: UInt
            let compare: ((UInt, UInt) -> Void)?

            static var zero: Self { .init(value: 0, compare: nil) }
            static func == (lhs: Self, rhs: Self) -> Bool { lhs.value == rhs.value }
            static func < (lhs: Self, rhs: Self) -> Bool {
                (lhs.compare ?? rhs.compare)?(lhs.value, rhs.value)
                return lhs.value < rhs.value
            }
            static func + (lhs: Self, rhs: Self) -> Self {
                .init(value: lhs.value + rhs.value, compare: lhs.compare ?? rhs.compare)
            }
            static func - (lhs: Self, rhs: Self) -> Self {
                .init(value: lhs.value - rhs.value, compare: lhs.compare ?? rhs.compare)
            }
        }

        // A chain keeps just one entry in the frontier. Only the reverse
        // distance maximum needs to compare labels.
        @Test(arguments: [false, true], [1, 3])
        func cancellationDuringTheReverseDistanceMaximum(automatic: Bool, limit: Int) async {
            await Task {
                let graph = WeightedGraph<Int, UInt>(vertices: [0], edges: [(1, 0, 1), (2, 1, 1), (3, 2, 1)])
                var comparisons = 0
                let length = Length(value: 1) { _, _ in
                    comparisons += 1
                    if comparisons == limit { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let result = try? graph.withTaskCancellation { view in
                    let index = automatic ? view.landmarks(count: 1, weight: .uniform(length)) : view.landmarks([0], weight: .uniform(length))
                    #expect(index.landmarks.isEmpty)
                    return index.landmarks
                }
                #expect(result == nil)
                #expect(comparisons == limit)
            }.value
        }

        @Test func cancellationWhileChoosingTheNextLandmark() async {
            await Task {
                // Both directions have distance two to vertex 2. Comparing them
                // cancels before the candidate can be ranked against vertex 1.
                let graph = WeightedGraph<Int, UInt>(vertices: [0, 1, 2], edges: [(0, 1, 1), (1, 0, 1), (1, 2, 1), (2, 1, 1)])
                var extra = 0
                let length = Length(value: 1) { lhs, rhs in
                    if Task.isCancelled { extra += 1 }
                    if lhs == 2 && rhs == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let result = try? graph.withTaskCancellation { view in
                    let index = view.landmarks(count: 2, weight: .uniform(length))
                    #expect(index.landmarks.isEmpty)
                    return index.landmarks
                }
                #expect(result == nil)
                #expect(extra == 0)
            }.value
        }

        @Test func ordinaryGraphsStillFinishBothBuildsInACancelledTask() async {
            await Task {
                let graph = Isolates()
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(graph.landmarks(count: 3, weight: .unit).landmarks == [0, 1, 2])
                #expect(graph.landmarks([2, 2, 0], weight: .unit).landmarks == [2, 0])
                #expect(graph.forward == [0, 1, 2, 2, 0])
                #expect(graph.backward == graph.forward)
            }.value
        }

        @Test(arguments: [false, true], [0, 1, 3])
        func cancellationStopsBeforeTheNextInput(automatic: Bool, limit: Int) async {
            await Task {
                let graph = Isolates()
                graph.cancelOn = limit - 1
                var supplied: [Int] = []
                let inputs = (0 ..< graph.vertexCount).lazy.map { vertex in
                    supplied.append(vertex)
                    return vertex
                }
                let result = try? graph.withTaskCancellation { view in
                    if limit == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                    let network = view.reversed().memoized().reversed()
                    let index = automatic ? network.landmarks(count: 5, weight: .unit) : network.landmarks(inputs, weight: .unit)
                    #expect(index.landmarks.isEmpty)
                    return index.landmarks
                }
                #expect(result == nil)
                #expect(graph.forward == Array(0 ..< limit))
                #expect(graph.backward == Array(0 ..< max(0, limit - 1)))
                #expect(supplied == (automatic ? [] : Array(0 ..< limit)))
                #expect(graph.lists == (automatic && limit > 0 ? 1 : 0))
                #expect(graph.listed == (automatic ? Array(0 ..< limit) : []))
            }.value
        }
    }
#endif
