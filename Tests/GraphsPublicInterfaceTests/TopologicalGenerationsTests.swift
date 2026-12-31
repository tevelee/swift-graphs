#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct TopologicalGenerationsTests {
        @Test func repeatedListingsScheduleEachJobOnce() throws {
            var expanded: [Int] = []
            let graph = LazyIncidenceGraph { (source: Int) -> [Int] in
                expanded.append(source)
                return [[1, 1], [2], [], []][source]
            }.withVertices([2, 0, 1, 1, 3, 2, 3])
            let expected = [[0, 3], [1], [2]]
            let fifo = graph.topologicalSort(using: .kahn())
            #expect(fifo.sortedVertices == [0, 3, 1, 2])
            #expect(fifo.generations(in: graph) == expected)
            #expect(expanded == [2, 0, 1, 3])
            #expect(Array(graph.lazy.topologicalGenerations()) == expected)
            #expect(graph.topologicalGenerations(using: .kahn().prioritizing(by: >)) == expected)
            #expect(graph.topologicalGenerations(using: .dfs()) == expected)
            let order = TopologicalSortResult(sortedVertices: [0, 1, 2, 3])
            #expect(order.generations(in: graph) == expected)
            #expect(graph.acyclicView()?.topologicalOrder == fifo.sortedVertices)
            #expect(throws: VerificationError.invalidOrder) {
                try TopologicalSortResult(sortedVertices: [0, 1, 1, 2, 3]).verify(in: graph)
            }
            try order.verify(in: graph)
        }

        @Test func independentWorkSharesAGeneration() {
            var builds = KeyedGraph<String, Int, Int>(vertices: 0 ..< 5) { ["Log", "Core", "Net", "UI", "App"][$0] }
            for (first, then) in [("Log", "Core"), ("Log", "Net"), ("Core", "Net"), ("Core", "UI"), ("Net", "App"), ("UI", "App")] {
                builds.addEdge(from: first, to: then, value: 0)
            }
            #expect(builds.topologicalGenerations() == [["Log"], ["Core"], ["Net", "UI"], ["App"]])
            #expect(builds.topologicalSort(using: .kahn()).generationsResult(in: builds) == .generations([["Log"], ["Core"], ["Net", "UI"], ["App"]]))
            #expect(builds.reversed().topologicalGenerations() == [["App"], ["Net", "UI"], ["Core"], ["Log"]])
        }

        @Test func aLaterPredecessorCannotShortenTheChainIntoAJoin() {
            // The order 0, 1, 2, 3 visits the short branch 2 → 3 after 0 → 1 → 3.
            // Listing the join first makes both incoming edges cross edges in DFS.
            let rows = [[1], [3], [3], []]
            let graph = InlineGraph(vertices: [3, 2, 0, 1]) { rows[$0] }
            let expected = [[2, 0], [1], [3]]
            let supplied = TopologicalSortResult(sortedVertices: [0, 1, 2, 3])
            #expect(supplied.generations(in: graph) == expected)
            #expect(graph.topologicalGenerations(using: .dfs()) == expected)
            #expect(graph.topologicalGenerations(using: .kahn().prioritizing(by: <)) == expected)
        }

        @Test(arguments: [[64], [64, 1], [1, 64], [1, 64, 1]], [false, true])
        func savedFIFOOrderOnlyIndexesJobsOutsideTheWidestBatch(widths: [Int], inOrder: Bool) {
            final class Job: Hashable {
                var hashes = 0

                static func == (lhs: Job, rhs: Job) -> Bool { lhs === rhs }

                func hash(into hasher: inout Hasher) {
                    hashes += 1
                    hasher.combine(ObjectIdentifier(self))
                }
            }

            let batches = widths.map { width in (0 ..< width).map { _ in Job() } }
            let jobs = (inOrder ? batches : Array(batches.reversed())).flatMap { $0 }
            var rows: [Job: [Job]] = [:]
            for (current, next) in zip(batches, batches.dropFirst()) {
                for job in current { rows[job] = inOrder ? next : Array(next.reversed()) }
            }
            let graph = LazyIncidenceGraph { (job: Job) in rows[job] ?? [] }.withVertices(jobs)
            let order = graph.topologicalSort(using: .kahn())
            for job in jobs { job.hashes = 0 }

            let result = order.generations(in: graph)
            // One lookup per listed vertex and one insertion outside the wide batch.
            let hashes = jobs.reduce(0) { $0 + $1.hashes }
            let limit = inOrder || widths.count == 1 ? 0 : jobs.count + (jobs.count - 64)
            #expect(hashes <= limit)
            #expect(result == batches)
        }

        @Test func aCancelledGenerationQuerySkipsTheStrategyAndSavedLevels() async {
            await Task {
                let graph = InlineGraph(edges: [(0, 1), (1, 2)])
                let saved = graph.topologicalSort(using: .dfs())
                var calls = 0
                let result: Void? = try? graph.withTaskCancellation { view in
                    withUnsafeCurrentTask { $0?.cancel() }
                    let groups = view.topologicalGenerations(using: Order { calls += 1 })
                    #expect(groups == nil)
                    #expect(saved.generationsResult(in: view) == .generations([]))
                }
                #expect(result == nil)
                #expect(calls == 0)
                let ordinary = graph.topologicalGenerations(using: Order { calls += 1 })
                #expect(ordinary == [[0], [1], [2]])
                #expect(calls == 1)
            }.value
        }

        private struct Order<G: IncidenceGraph>: TopologicalSortAlgorithm where G.VertexDescriptor == Int {
            let onSort: () -> Void

            func topologicalSort(in graph: G, observation: AlgorithmObservation<Never>?) -> TopologicalSortResult<Int> {
                onSort()
                return TopologicalSortResult(sortedVertices: [0, 1, 2])
            }
        }

        private final class Probe {
            var cancelOnComparison = false
            var cancelOnHash = false
            var comparisons = 0
            var hashes = 0
        }

        private struct Job: Hashable {
            let id: Int
            let probe: Probe

            static func == (lhs: Self, rhs: Self) -> Bool {
                if lhs.probe.cancelOnComparison {
                    lhs.probe.comparisons += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                return lhs.id == rhs.id
            }

            func hash(into hasher: inout Hasher) {
                if probe.cancelOnHash {
                    probe.hashes += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                hasher.combine(id)
            }
        }

        @Test(arguments: [false, true])
        func savedQueueStopsDuringRanking(compare: Bool) async {
            await Task {
                let probe = Probe()
                let jobs = (0 ..< 6).map { Job(id: $0, probe: probe) }
                let graph = InlineGraph(vertices: jobs) { job in
                    job.id == 0 ? [jobs[2], jobs[1]] : []
                }
                let order = graph.topologicalSort(using: .kahn())
                let expected = [[jobs[0], jobs[3], jobs[4], jobs[5]], [jobs[1], jobs[2]]]
                let result: Void? = try? graph.withTaskCancellation { view in
                    #expect(order.generations(in: view) == expected)
                    probe.cancelOnComparison = compare
                    probe.cancelOnHash = !compare
                    let batches = order.generations(in: view)
                    #expect(batches == nil)
                }
                #expect(result == nil)
                #expect(probe.comparisons + probe.hashes == 1)
                probe.cancelOnComparison = false
                probe.cancelOnHash = false
                #expect(order.generations(in: graph) == expected)
            }.value
        }

        @Test func aSuppliedOrderStopsAfterAnInterruptedRow() async {
            await Task {
                let probe = Probe()
                let jobs = (0 ..< 6).map { Job(id: $0, probe: probe) }
                let graph = LazyIncidenceGraph { (job: Job) -> [Job] in
                    if job.id == 1 {
                        probe.cancelOnHash = true
                        withUnsafeCurrentTask { $0?.cancel() }
                    }
                    return job.id < 5 ? [jobs[job.id + 1]] : []
                }.withVertices(jobs)
                let order = TopologicalSortResult(sortedVertices: jobs)
                let result: Void? = try? graph.withTaskCancellation { view in
                    #expect(order.generations(in: view) == nil)
                }
                #expect(result == nil)
                #expect(probe.hashes == 0)
            }.value
        }

        @Test func isolatedVerticesStartImmediately() {
            let graph = InlineGraph(vertices: ["a", "b", "c"]) { $0 == "c" ? ["b"] : [] }
            #expect(graph.topologicalGenerations() == [["a", "c"], ["b"]])
        }

        @Test func cyclicGraphsHaveNoGenerations() {
            #expect(InlineGraph(edges: [("a", "b"), ("b", "c"), ("c", "b")]).topologicalGenerations() == nil)
        }

        @Test func anEmptyGraphHasNoWork() {
            #expect(InlineGraph<String, SimpleEdge<String>>().topologicalGenerations()?.isEmpty == true)
        }

        /// Each vertex comes directly after the last generation that holds one of its predecessors.
        @Test func everyVertexStartsAsEarlyAsItsPredecessorsAllow() throws {
            for graph in smallAcyclicGraphs(vertexCount: 4) {
                let generations = try #require(graph.topologicalGenerations())
                let order = graph.topologicalSort(using: .dfs())
                #expect(order.generations(in: graph) == generations)
                #expect(graph.topologicalGenerations(using: .dfs()) == generations)
                #expect(graph.topologicalGenerations(using: .kahn()) == generations)
                #expect(generations.flatMap { $0 }.sorted() == [0, 1, 2, 3])
                for (index, generation) in generations.enumerated() {
                    for vertex in generation {
                        let predecessors = graph.edges().filter { $0.destination == vertex }.map(\.source)
                        let latest = predecessors.compactMap { predecessor in generations.firstIndex { $0.contains(predecessor) } }.max()
                        #expect(index == latest.map { $0 + 1 } ?? 0, "\(vertex) in \(graph.edges())")
                    }
                }
            }
        }

        @Test func generationsDistinguishEmptyWorkFromABlockingCycle() {
            let empty = InlineGraph<String, SimpleEdge<String>>()
            #expect(empty.topologicalSort(using: .kahn()).generationsResult(in: empty) == .generations([]))

            let graph = InlineGraph(edges: [("Core", "UI"), ("UI", "Core"), ("UI", "App")])
            let cycle = graph.topologicalSort(using: .kahn()).cycleVertices
            #expect(Set(cycle) == ["Core", "UI"])
            #expect(graph.topologicalSort(using: .kahn()).generationsResult(in: graph) == .cycle(cycle))
            #expect(graph.topologicalGenerations() == nil)
            let order = graph.topologicalSort(using: .dfs())
            #expect(order.generationsResult(in: graph) == .cycle(order.cycleVertices))
            #expect(order.transitiveReduction(in: graph) == nil)
            let loop = InlineGraph(edges: [(1, 1)])
            #expect(loop.topologicalSort(using: .kahn()).generationsResult(in: loop) == .cycle([1]))
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @Test func savedReadyLayersDoNotExpandVerticesAgain() {
        var reads = 0
        let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
            reads += 1
            return v == 0 ? [2, 1] : []
        }.withVertices([0, 1, 2])
        let order = graph.topologicalSort(using: .kahn())
        let initialReads = reads
        #expect(order.generations(in: graph) == [[0], [1, 2]])
        #expect(reads == initialReads)
    }
#endif
