import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @Test func finishedSiblingStillConnectsTheStrongComponent() {
        // DFS finishes 1 before exploring 2. The edge 2 → 1 still closes
        // a cycle through 0 because 1 has not been assigned a component.
        let rows = [[1, 2], [0], [1, 3], []]
        let graph = InlineGraph(vertices: rows.indices) { rows[$0] }
        let groups = graph.lazy.stronglyConnectedComponents().map { $0.sorted() }
        #expect(Array(groups) == [[3], [0, 1, 2]])
    }

    @Test func tarjanResumesAfterPoppingTwoSiblingComponents() {
        // The root stays on the stack while first 1 and then the cycle 2–3
        // leave it. The next sibling closes a cycle with the original root.
        let rows = [[1, 2, 4], [], [3], [2], [0, 1]]
        let graph = InlineGraph(vertices: rows.indices) { rows[$0] }
        let iterator = graph.lazy.stronglyConnectedComponents().makeIterator()
        #expect(iterator.next() == [1])
        #expect(iterator.next() == [3, 2])
        #expect(iterator.next() == [4, 0])
        #expect(iterator.next() == nil)
    }

    @Test func separateComponentsAndReadyWork() {
        let g = InlineGraph(edges: [(0, 1), (1, 0), (1, 2), (3, 4)])
        #expect(Array(g.lazy.connectedComponents()) == g.connectedComponents(using: .dfs()).components)
        #expect(Array(g.lazy.stronglyConnectedComponents()) == g.stronglyConnectedComponents(using: .tarjan()).components)
        #expect(Set(g.lazy.stronglyConnectedComponents().map { Set($0) }) == [Set([0, 1]), Set([2]), Set([3]), Set([4])])
        #expect(Array(g.lazy.topologicalGenerations()) == [[3], [4]])
        #expect(g.topologicalGenerations() == nil)
        let dag = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3)])
        #expect(Array(dag.lazy.topologicalGenerations()) == dag.topologicalGenerations())
    }

    @Test func lazyBatchesDeferMappingAndReportOnlyEncounteredCycles() {
        let jobs = InlineGraph(edges: [(0, 1), (1, 0), (2, 3)])
        var cycles = 0
        var processed: [[Int]] = []
        let batches = jobs.lazy.topologicalGenerations()
            .observing { if case .cycleDetected = $0 { cycles += 1 } }
            .map { batch in
                processed.append(batch)
                return batch
            }
        #expect(processed.isEmpty)
        #expect(Array(batches.prefix(1)) == [[2]])
        #expect(processed == [[2]])
        #expect(cycles == 0)
        #expect(Array(batches) == [[2], [3]])
        #expect(processed == [[2], [2], [3]])
        #expect(cycles == 1)
        #expect(jobs.topologicalGenerations() == nil)
    }

    @Test func unfinishedGroupsDoNotPublishEvents() {
        let graph = InlineGraph(vertices: [0, 1, 2, 3]) { v in v == 0 ? [1] : [] }
        var finished = 0
        let strong = graph.lazy.stronglyConnectedComponents().observing(.componentFinished) { _ in finished += 1 }
        let first = strong.makeIterator()
        let second = strong.makeIterator()
        #expect(finished == 0)
        #expect(first.next() == [1])
        #expect(finished == 1)
        #expect(second.next() == [1])
        #expect(first.next() == [0])
        #expect(finished == 3)
        let weak = graph.lazy.connectedComponents().observing(.componentFinished) { _ in finished += 1 }
        #expect(Array(weak.prefix(1)) == [[0, 1]])
        #expect(finished == 4)
        #expect(Array(weak) == [[0, 1], [2], [3]])
    }

    @Test func emptyAndSingletonGroups() {
        for vertices in [[Int](), [0]] {
            let graph = InlineGraph(vertices: vertices) { _ in [Int]() }
            let expected = vertices.map { [$0] }
            #expect(Array(graph.lazy.connectedComponents()) == expected)
            #expect(Array(graph.lazy.stronglyConnectedComponents()) == expected)
            #expect(Array(graph.lazy.topologicalGenerations()) == expected)
        }
    }

    @Test func readyBatchesRespectVertexOrder() {
        let graph = InlineGraph(vertices: [0, 1, 2, 3]) { v -> [Int] in
            if v == 0 { return [3] }
            if v == 1 { return [2] }
            return []
        }
        #expect(Array(graph.lazy.topologicalGenerations()) == graph.topologicalGenerations())
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CLIQUES
    @Test func maximalCliqueSequence() {
        let g = InlineGraph(edges: [(0, 1), (1, 2), (2, 0), (2, 3)])
        let cliques = g.lazy.cliques()
        #expect(Set(cliques.map { Set($0) }) == [Set([0, 1, 2]), Set([2, 3])])
        #expect(Array(cliques) == g.cliques().cliques)
    }

    @Test func cliqueBacktrackingResumesOnlyWhenAsked() {
        let graph = InlineGraph(vertices: Array(0 ..< 5)) { _ in [Int]() }
        var count = 0
        let iterator = graph.lazy.cliques().observing { if case .cliqueFound = $0 { count += 1 } }.makeIterator()
        #expect(count == 0)
        #expect(iterator.next() == [0])
        #expect(count == 1)
        #expect(iterator.next() == [1])
        #expect(count == 2)
        let empty = InlineGraph(vertices: [Int]()) { _ in [Int]() }
        #expect(Array(empty.lazy.cliques()).isEmpty)
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @Test func tarjanResumesWithinAnUnfinishedComponent() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 1), (1, 3), (3, 4), (4, 3), (1, 0), (0, 5)])
        let components = graph.lazy.stronglyConnectedComponents()
        let iterator = components.makeIterator()
        #expect(iterator.next() == [4, 3])
        let eager = graph.stronglyConnectedComponents(using: .tarjan()).components
        #expect(eager == [[4, 3], [5], [2, 1, 0]])
        #expect(Array(iterator) == Array(eager.dropFirst()))
        #expect(Array(components) == eager)
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @Test func cancelledDiscoveryCannotFinishAPartialComponent() async {
        await Task {
            let graph = InlineGraph(edges: [(0, 1), (1, 0)])
            var completed: [[Int]] = []
            #expect(throws: CancellationError.self) {
                try graph.withTaskCancellation { view in
                    let components = view.lazy.stronglyConnectedComponents().observing { event in
                        switch event {
                            case .vertexDiscovered: withUnsafeCurrentTask { $0?.cancel() }
                            case .componentFinished(let vertices): completed.append(vertices)
                            default: break
                        }
                    }
                    #expect(Array(components).isEmpty)
                }
            }
            #expect(completed.isEmpty)
        }.value
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @Test func cancelledScheduleDoesNotAnnounceACycle() async {
        await Task {
            let graph = InlineGraph(edges: [(0, 1)])
            var cycles = 0
            #expect(throws: CancellationError.self) {
                try graph.withTaskCancellation { view in
                    let strategy = Kahn<CancellableGraphView<InlineGraph<Int, SimpleEdge<Int>>>>().observing { event in
                        switch event {
                            case .vertexDiscovered: withUnsafeCurrentTask { $0?.cancel() }
                            case .cycleDetected: cycles += 1
                            default: break
                        }
                    }
                    _ = view.topologicalSort(using: strategy)
                }
            }
            #expect(cycles == 0)
        }.value
    }
#endif
