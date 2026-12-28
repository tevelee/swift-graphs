#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct SpanningCancellationTests {
        private final class Input: VertexListGraph, EdgeListGraph, UndirectedIncidenceGraph {
            // Parallel edges, a loop, and two pairs that merge on the second Borůvka round.
            let links: [(Int, Int, Int)]

            init(parallelCount: Int = 2) {
                links = Array(repeating: (0, 1, 1), count: parallelCount) + [(2, 3, 1), (0, 2, 2), (1, 3, 2), (2, 2, 1)]
            }

            var vertexCount: Int { 4 }
            var edgeCount: Int { links.count }
            var listings = 0
            var opened: Set<Int> = []
            var workAfterStop = 0

            func check() {
                if Task.isCancelled { workAfterStop += 1 }
            }

            func vertices() -> Range<Int> {
                check()
                return 0 ..< vertexCount
            }

            func edges() -> [Int] {
                check()
                listings += 1
                return listings == 1 ? links.indices.map { $0 * 2 } : []
            }

            func outgoingEdges(of v: Int) -> [Int] {
                check()
                #expect(opened.insert(v).inserted)
                return (0 ..< 2 * links.count).filter { source(of: $0) == v }
            }

            func edgeIdentity(of edge: Int) -> Int {
                check()
                return edge / 2
            }

            func source(of edge: Int) -> Int? {
                check()
                return edge.isMultiple(of: 2) ? links[edge / 2].0 : links[edge / 2].1
            }

            func destination(of edge: Int) -> Int? { source(of: edge ^ 1) }
        }

        private typealias View = CancellableGraphView<Input>
        private typealias Event = MinimumSpanningTreeEvent<Int, Int, Int>
        private typealias Forest = MinimumSpanningForest<View, Int>
        enum Strategy: CaseIterable, Sendable {
            case kruskal, boruvka, prim
        }

        private func select(
            _ strategy: Strategy,
            in graph: View,
            uniform: Bool = false,
            breakingTies: @escaping (Int, Int) -> Bool = (<),
            observe: @escaping (Event) -> Void
        ) -> Forest {
            let weight = CostDefinition<View, Int> { edge, view in
                view.base.check()
                return uniform ? 1 : view.base.links[edge / 2].2
            }
            switch strategy {
                case .kruskal: return graph.minimumSpanningForest(using: .kruskal(weight: weight).breakingTies(by: breakingTies).observing(observe))
                case .boruvka: return graph.minimumSpanningForest(using: .boruvka(weight: weight).breakingTies(by: breakingTies).observing(observe))
                case .prim: return graph.minimumSpanningForest(using: .prim(weight: weight).breakingTies(by: breakingTies).observing(observe))
            }
        }

        enum Operation: CaseIterable, Sendable {
            case equality, less, addition
        }

        private final class Checks {
            var stop: Operation?
            var equalities = 0
            var lateCalls = 0

            func record(_ operation: Operation) {
                if Task.isCancelled { lateCalls += 1 }
                if operation == .equality { equalities += 1 }
                if stop == operation { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }

        private struct Weight: Comparable, AdditiveArithmetic {
            let value: Int
            let checks: Checks?
            static var zero: Self { Self(value: 0, checks: nil) }

            static func == (lhs: Self, rhs: Self) -> Bool {
                lhs.checks?.record(.equality)
                return lhs.value == rhs.value
            }

            static func < (lhs: Self, rhs: Self) -> Bool {
                lhs.checks?.record(.less)
                return lhs.value < rhs.value
            }

            static func + (lhs: Self, rhs: Self) -> Self {
                rhs.checks?.record(.addition)
                return Self(value: lhs.value + rhs.value, checks: rhs.checks)
            }

            static func - (lhs: Self, rhs: Self) -> Self {
                Self(value: lhs.value - rhs.value, checks: lhs.checks)
            }
        }

        private func select(_ strategy: Strategy, in graph: View, checks: Checks) -> Int? {
            let cost = CostDefinition<View, Weight> { edge, view in
                Weight(value: view.base.links[edge / 2].2, checks: checks)
            }
            func precedes(_ a: Int, _ b: Int) -> Bool {
                if Task.isCancelled { checks.lateCalls += 1 }
                return a < b
            }
            func observe(_ event: MinimumSpanningTreeEvent<Int, Int, Weight>) {
                if Task.isCancelled { checks.lateCalls += 1 }
            }
            switch strategy {
                case .kruskal:
                    var algorithm = Kruskal(weight: cost)
                    if checks.stop == .equality { algorithm = algorithm.breakingTies(by: precedes) }
                    return graph.minimumSpanningForest(using: algorithm.observing(observe)).totalWeight?.value
                case .boruvka:
                    var algorithm = Boruvka(weight: cost)
                    if checks.stop == .equality { algorithm = algorithm.breakingTies(by: precedes) }
                    return graph.minimumSpanningForest(using: algorithm.observing(observe)).totalWeight?.value
                case .prim:
                    var algorithm = Prim(weight: cost)
                    if checks.stop == .equality { algorithm = algorithm.breakingTies(by: precedes) }
                    return graph.minimumSpanningForest(using: algorithm.observing(observe)).totalWeight?.value
            }
        }

        @Test(arguments: Strategy.allCases)
        func defaultOrderSkipsWeightEquality(_ strategy: Strategy) throws {
            let checks = Checks()
            let total = try Input(parallelCount: 16).withTaskCancellation { graph in
                select(strategy, in: graph, checks: checks)
            }
            #expect(total == 4)
            #expect(checks.equalities == 0)
        }

        @Test(arguments: Strategy.allCases, Operation.allCases)
        func cancellingWeightStopsComparisonsAndEvents(_ strategy: Strategy, _ operation: Operation) async {
            await Task {
                let checks = Checks()
                checks.stop = operation
                #expect(throws: CancellationError.self) {
                    try Input(parallelCount: 16).withTaskCancellation { graph in
                        let total = select(strategy, in: graph, checks: checks)
                        #expect(total == 0)
                    }
                }
                #expect(checks.lateCalls == 0)
            }.value
        }

        enum PairQuery: CaseIterable, Sendable {
            case count, symmetry, listing
        }

        @Test(arguments: 1 ... 8, PairQuery.allCases)
        func pairFiltersStopAtTheInterruptedPredicate(stop: Int, query: PairQuery) async {
            await Task {
                let links = WeightedGraph<Int, Int>(edges: [(0, 1, 1), (1, 2, 1)]).undirected()
                var calls = 0
                func keep() -> Bool {
                    calls += 1
                    if calls == stop { withUnsafeCurrentTask { $0?.cancel() } }
                    return true
                }
                let result = try? links.withTaskCancellation { graph in
                    let forest = graph.minimumSpanningForest(using: .kruskal(weight: .uniform(1)))
                    let visible = forest.filtered(includeVertex: { _ in keep() }, includeEdge: { _ in keep() })
                    switch query {
                        case .count: #expect(visible.edgeCount == 0)
                        case .symmetry: #expect(!visible.exposesBothIncidences)
                        case .listing: #expect(Array(visible.edges()).isEmpty)
                    }
                    return calls
                }
                #expect(result == nil)
                #expect(Task.isCancelled)
                #expect(calls == stop)
            }.value
        }

        @Test func ordinaryGraphsKeepSelectingEdgesInACancelledTask() async {
            await Task {
                withUnsafeCurrentTask { $0?.cancel() }
                let graph = WeightedGraph<Int, Int> {
                    (0, 1, 1)
                    (1, 2, 1)
                    (0, 2, 1)
                }.undirected()
                for forest in [
                    graph.minimumSpanningForest(using: .kruskal(weight: .uniform(1))),
                    graph.minimumSpanningForest(using: .boruvka(weight: .uniform(1))),
                    graph.minimumSpanningForest(using: .prim(weight: .uniform(1))),
                ] {
                    #expect(forest.vertexCount == 3)
                    #expect(forest.edgeCount == 2)
                    #expect(forest.totalWeight == 2)
                    let visible = forest.filterEdges { _ in true }
                    #expect(visible.edgeCount == 2)
                    #expect(visible.exposesBothIncidences)
                }
            }.value
        }

        @Test(arguments: Strategy.allCases)
        func stopAtEveryEvent(_ strategy: Strategy) async throws {
            var events = 0
            let input = Input()
            let forest = try input.withTaskCancellation { graph in
                select(strategy, in: graph) { _ in events += 1 }
            }
            try #require(events > 0)
            #expect(forest.totalWeight == 4)
            #expect(input.listings == (strategy == .prim ? 0 : 1))
            #expect((0 ..< 12).filter(forest.contains(edge:)) == [0, 1, 4, 5, 6, 7])

            for stop in 1 ... events {
                await Task {
                    var calls = 0
                    let input = Input()
                    try? input.withTaskCancellation { graph in
                        let result = select(strategy, in: graph) { _ in
                            calls += 1
                            if calls == stop { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                        #expect(result.vertexCount == 0 && result.edgeCount == 0 && result.totalWeight == 0)
                    }
                    #expect(calls == stop)
                    #expect(input.workAfterStop == 0)
                }.value
            }
        }

        @Test(arguments: Strategy.allCases)
        func stopInsideEachTieBreak(_ strategy: Strategy) async throws {
            // One heap operation can compare multiple pairs of equally cheap links.
            var comparisons = 0
            let forest = try Input(parallelCount: 8).withTaskCancellation { graph in
                select(strategy, in: graph, uniform: true) { lhs, rhs in
                    comparisons += 1
                    return lhs > rhs
                } observe: { _ in
                }
            }
            #expect(forest.edgeCount == 3)
            try #require(comparisons > 0)

            for stop in 1 ... comparisons {
                await Task {
                    let input = Input(parallelCount: 8)
                    var calls = 0
                    var lateEvents = 0
                    try? input.withTaskCancellation { graph in
                        let result = select(strategy, in: graph, uniform: true) { lhs, rhs in
                            calls += 1
                            if calls == stop { withUnsafeCurrentTask { $0?.cancel() } }
                            return lhs > rhs
                        } observe: { _ in
                            if Task.isCancelled { lateEvents += 1 }
                        }
                        #expect(result.edgeCount == 0 && result.vertexCount == 0)
                    }
                    #expect(calls == stop)
                    #expect(lateEvents == 0)
                    #expect(input.workAfterStop == 0)
                }.value
            }
        }

        @Test func boruvkaPausesBetweenJoinsAndResumesAcrossRounds() {
            let input = Input()
            var reads: [Int] = []
            let cost = CostDefinition<Input, Int>.edge { edge in
                reads.append(edge)
                return input.links[edge / 2].2
            }
            var accepted: [Int] = []
            var skipped: [Int] = []
            var rounds: [Int] = []
            var joins = 0
            let strategy = Boruvka(weight: cost).breakingTies(by: >).observing { event in
                if case .edgeAdded(let edge, _) = event { accepted.append(edge) }
            }
            let stream = input.spanningTreeEdges(using: strategy).observing { event in
                switch event {
                    case .edgeSkipped(let edge, _): skipped.append(edge)
                    case .verticesJoined: joins += 1
                    case .componentMergeFinished(let iteration): rounds.append(iteration)
                    default: break
                }
            }
            let iterator = stream.makeIterator()
            #expect(input.listings == 0 && reads.isEmpty)
            #expect(iterator.next() == 2)
            #expect(reads == [0, 2, 4, 6, 8, 10])
            #expect(accepted == [2] && joins == 1 && rounds.isEmpty)
            #expect(skipped == [10])
            #expect(iterator.next() == 4)
            #expect(accepted == [2, 4] && joins == 2 && rounds.isEmpty)
            #expect(iterator.next() == 8)
            #expect(accepted == [2, 4, 8] && joins == 3 && rounds == [0])
            #expect(skipped == [10, 0])
            #expect(iterator.next() == nil)
            #expect(iterator.next() == nil)
            #expect(rounds == [0, 1] && skipped == [10, 0, 6])
            #expect(input.listings == 1 && reads.count == 6)
        }

        @Test(arguments: Strategy.allCases)
        func cancellationDuringAcceptanceDoesNotYieldAnotherEdge(_ strategy: Strategy) async {
            await Task {
                let input = Input()
                var accepted = 0
                var delivered: [Int] = []
                try? input.withTaskCancellation { graph in
                    let edges: AlgorithmResults<Int, Event>
                    switch strategy {
                        case .prim: edges = graph.spanningTreeEdges(using: .prim(weight: .uniform(1)))
                        case .kruskal: edges = graph.spanningTreeEdges(using: .kruskal(weight: .uniform(1)))
                        case .boruvka: edges = graph.spanningTreeEdges(using: .boruvka(weight: .uniform(1)))
                    }
                    for edge in edges.observing({ event in
                        if case .edgeAdded = event {
                            accepted += 1
                            if accepted == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    }) {
                        delivered.append(edge)
                    }
                }
                #expect(accepted == 2)
                #expect(delivered.count == 1)
                #expect(input.workAfterStop == 0)
            }.value
        }
    }
#endif
