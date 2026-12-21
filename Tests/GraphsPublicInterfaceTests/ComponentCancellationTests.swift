#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct ComponentCancellationTests {
        private struct Pair: UndirectedIncidenceGraph, VertexListGraph {
            var vertexCount: Int { 2 }
            func vertices() -> Range<Int> { 0 ..< 2 }
            func outgoingEdges(of vertex: Int) -> [Int] { [vertex] }
            func outDegree(of vertex: Int) -> Int { 1 }
            func edgeIdentity(of edge: Int) -> Int { 0 }
            func source(of edge: Int) -> Int? { edge }
            func destination(of edge: Int) -> Int? {
                withUnsafeCurrentTask { $0?.cancel() }
                return 1 - edge
            }
        }

        private final class Vertex: Hashable {
            var onHash: (() -> Void)?

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                hasher.combine(ObjectIdentifier(self))
                onHash?()
            }
        }

        private struct Isolates: BidirectionalGraph, VertexListGraph {
            let listed = (0 ..< 32).map { _ in Vertex() }
            var vertexCount: Int { listed.count }
            func vertices() -> [Vertex] { listed }
            func outgoingEdges(of vertex: Vertex) -> [Int] { [] }
            func incomingEdges(of vertex: Vertex) -> [Int] { [] }
            func source(of edge: Int) -> Vertex? { nil }
            func destination(of edge: Int) -> Vertex? { nil }
        }

        enum Indexing: CaseIterable, Sendable {
            case depthFirst, unionFind, tarjan, kosaraju, tarjanCondensation, kosarajuCondensation
        }

        @Test(arguments: Indexing.allCases, [false, true])
        func cancellationDuringComponentIndexing(_ method: Indexing, last: Bool) async throws {
            try await Task {
                let input = Isolates()
                let graph = try input.withTaskCancellation { $0 }
                var finished: [Vertex] = []
                var lateHashes = 0
                func finish(_ group: [Vertex]) {
                    finished.append(contentsOf: group)
                    guard finished.count == input.vertexCount else { return }
                    // Strong components can finish in reverse vertex order.
                    let stop = last ? finished.count - 1 : 0
                    for (i, vertex) in finished.enumerated() {
                        vertex.onHash = {
                            if i == stop {
                                withUnsafeCurrentTask { $0?.cancel() }
                            } else if Task.isCancelled {
                                lateHashes += 1
                            }
                        }
                    }
                }

                func check(_ partition: VertexPartition<Vertex>) {
                    #expect(partition.groups.isEmpty && partition.vertexToGroup.isEmpty)
                }
                typealias View = CancellableGraphView<Isolates>
                let tarjan = TarjanStronglyConnectedComponentsAlgorithm<View>().observing(
                    TarjanStronglyConnectedComponentsAlgorithm<View>.EventCases.componentFinished,
                    finish
                )
                let kosaraju = KosarajuStronglyConnectedComponentsAlgorithm<View>().observing(
                    KosarajuStronglyConnectedComponentsAlgorithm<View>.EventCases.componentFinished,
                    finish
                )
                switch method {
                    case .depthFirst:
                        let strategy = DFSConnectedComponentsAlgorithm<View>().observing(
                            DFSConnectedComponentsAlgorithm<View>.EventCases.componentFinished,
                            finish
                        )
                        check(graph.connectedComponents(using: strategy).partition)
                    case .unionFind:
                        let strategy = UnionFindConnectedComponentsAlgorithm<View>().observing(
                            UnionFindConnectedComponentsAlgorithm<View>.EventCases.componentFinished,
                            finish
                        )
                        check(graph.connectedComponents(using: strategy).partition)
                    case .tarjan: check(graph.stronglyConnectedComponents(using: tarjan).partition)
                    case .kosaraju: check(graph.stronglyConnectedComponents(using: kosaraju).partition)
                    case .tarjanCondensation: #expect(graph.condensation(using: tarjan).vertexCount == 0)
                    case .kosarajuCondensation: #expect(graph.condensation(using: kosaraju).vertexCount == 0)
                }
                #expect(finished.count == input.vertexCount)
                #expect(Task.isCancelled)
                #expect(lateHashes == 0)
                for vertex in finished { vertex.onHash = nil }
                // A plain partition does not opt into task cancellation.
                #expect(VertexPartition(groups: [finished]).vertexToGroup.count == input.vertexCount)
            }.value
        }

        @Test func interruptedUndirectedEndpointDoesNotReportAnEdge() async {
            await Task {
                var examined = 0
                #expect(throws: CancellationError.self) {
                    try Pair().withTaskCancellation { view in
                        let iterator = view.weakComponentSequence().observing { event in
                            if case .edgeExamined = event { examined += 1 }
                        }.makeIterator()
                        #expect(iterator.next() == nil)
                    }
                }
                #expect(examined == 0)
                #expect(Pair().connectedComponents().componentCount == 1)
            }.value
        }

        @Test(arguments: 1 ... 3)
        func weakSequenceKeepsOnlyPreviouslyDeliveredComponents(interrupted: Int) async {
            await Task {
                let graph = InlineGraph(vertices: 0 ..< 3) { _ -> [Int] in [] }
                var finished = 0
                #expect(throws: CancellationError.self) {
                    try graph.withTaskCancellation { view in
                        let iterator = view.weakComponentSequence().observing { event in
                            guard case .componentFinished = event else { return }
                            finished += 1
                            if finished == interrupted { withUnsafeCurrentTask { $0?.cancel() } }
                        }.makeIterator()
                        for vertex in 0 ..< (interrupted - 1) {
                            #expect(iterator.next() == [vertex])
                        }
                        #expect(iterator.next() == nil)
                        #expect(iterator.next() == nil)
                    }
                }
                #expect(finished == interrupted)
            }.value
        }

        @Test(arguments: [false, true], 1 ... 3)
        func interruptedWeakPartitionIsEmpty(unionFind: Bool, interrupted: Int) async {
            await Task {
                let graph = InlineGraph(vertices: 0 ..< 3) { _ -> [Int] in [] }
                var finished = 0
                func finish() {
                    finished += 1
                    if finished == interrupted { withUnsafeCurrentTask { $0?.cancel() } }
                }
                #expect(throws: CancellationError.self) {
                    try graph.withTaskCancellation { view in
                        let result: ConnectedComponentsResult<Int>
                        if unionFind {
                            result = view.connectedComponents(
                                using: .unionFind().observing { if case .componentFinished = $0 { finish() } }
                            )
                        } else {
                            result = view.connectedComponents(
                                using: .dfs().observing { if case .componentFinished = $0 { finish() } }
                            )
                        }
                        #expect(result.components.isEmpty)
                    }
                }
                #expect(finished == interrupted)
            }.value
        }

        @Test(arguments: [false, true])
        func unionFindStopsBeforePublishingIncompleteGroups(cancelAfterFirstGroup: Bool) async {
            await Task {
                let graph = InlineGraph(vertices: 0 ..< 4) { $0 == 0 ? [1] : [] }
                var groups: [[Int]] = []
                let result = try? graph.withTaskCancellation { view in
                    view.connectedComponents(
                        using: .unionFind().observing { event in
                            switch event {
                                case .vertexDiscovered where !cancelAfterFirstGroup:
                                    withUnsafeCurrentTask { $0?.cancel() }
                                case .componentFinished(let vertices):
                                    groups.append(vertices)
                                    if cancelAfterFirstGroup { withUnsafeCurrentTask { $0?.cancel() } }
                                default: break
                            }
                        }
                    )
                }
                #expect(result == nil)
                #expect(groups == (cancelAfterFirstGroup ? [[0, 1]] : []))
            }.value
        }

        @Test(arguments: [false, true])
        func kosarajuStopsInEitherPass(secondPass: Bool) async {
            await Task {
                var graph = AdjacencyList()
                let a = graph.addVertex()
                let b = graph.addVertex()
                graph.addVertex()
                graph.addEdge(from: a, to: b)
                graph.addEdge(from: b, to: a)
                var starts = 0
                var finishes = 0
                var finishedVertices = 0
                let result = try? graph.withTaskCancellation { view in
                    view.stronglyConnectedComponents(
                        using: .kosaraju().observing { event in
                            switch event {
                                case .vertexFinished:
                                    finishedVertices += 1
                                    if !secondPass { withUnsafeCurrentTask { $0?.cancel() } }
                                case .componentStarted:
                                    starts += 1
                                    if secondPass { withUnsafeCurrentTask { $0?.cancel() } }
                                case .componentFinished: finishes += 1
                                default: break
                            }
                        }
                    )
                }
                #expect(result == nil)
                #expect(starts == (secondPass ? 1 : 0))
                #expect(finishes == 0)
                #expect(finishedVertices == (secondPass ? 3 : 1))
            }.value
        }

        @Test func kosarajuDoesNotDescendThroughAnInterruptedEdgeBatch() async {
            await Task {
                var graph = AdjacencyList()
                let source = graph.addVertex()
                let target = graph.addVertex()
                graph.addEdge(from: source, to: target)
                var discoveries = 0
                let result = try? graph.withTaskCancellation { view in
                    view.stronglyConnectedComponents(
                        using: .kosaraju().observing { event in
                            switch event {
                                case .vertexDiscovered: discoveries += 1
                                case .edgeExamined: withUnsafeCurrentTask { $0?.cancel() }
                                default: break
                            }
                        }
                    )
                }
                #expect(result == nil)
                #expect(discoveries == 1)
            }.value
        }

        @Test func weakDFSStopsReadingIndexedIncomingEdges() async {
            await Task {
                // DFS saves the reverse incidences before visiting the first root.
                let graph = InlineGraph(vertices: 0 ..< 8) { $0 == 0 ? [] : [0] }
                var examined = 0
                var discovered = 0
                let result = try? graph.withTaskCancellation { view in
                    Array(
                        view.weakComponentSequence().observing { event in
                            switch event {
                                case .vertexDiscovered: discovered += 1
                                case .edgeExamined:
                                    examined += 1
                                    withUnsafeCurrentTask { $0?.cancel() }
                                default: break
                            }
                        }
                    )
                }
                #expect(result == nil)
                #expect(examined == 1)
                #expect(discovered == 1)
            }.value
        }

        @Test func cancelledTaskStillFinishesComponentsWithoutOptingIn() async {
            await Task {
                var graph = AdjacencyList()
                let a = graph.addVertex()
                let b = graph.addVertex()
                graph.addEdge(from: a, to: b)
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(graph.connectedComponents(using: .unionFind()).componentCount == 1)
                #expect(graph.connectedComponents(using: .dfs()).componentCount == 1)
                #expect(graph.stronglyConnectedComponents(using: .kosaraju()).componentCount == 2)
            }.value
        }
    }
#endif
