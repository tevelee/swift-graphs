import Graphs
import Testing

struct SearchRowReplayTests {
    private final class Input: IncidenceGraph, VertexListGraph {
        let edges: [(Int, Int)]

        init(_ edges: [(Int, Int)] = [(0, 1), (1, 2), (1, 2), (1, 3), (2, 0)]) {
            self.edges = edges
        }

        var opened: [Int] = []
        var pulled: [Int] = []
        var listings = 0
        var sources: [Int] = []
        var destinations = 0
        let vertexCount = 5

        func vertices() -> AnyIterator<Int> {
            listings += 1
            var iterator = (listings == 1 ? [0, 1, 2, 3, 4] : []).makeIterator()
            return AnyIterator {
                guard let vertex = iterator.next() else { return nil }
                self.sources.append(vertex)
                return vertex
            }
        }

        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            let repeated = opened.contains(vertex)
            opened.append(vertex)
            var iterator = edges.indices.filter { !repeated && edges[$0].0 == vertex }.makeIterator()
            return AnyIterator {
                guard let edge = iterator.next() else { return nil }
                self.pulled.append(edge)
                return edge
            }
        }

        func source(of edge: Int) -> Int? { edges[edge].0 }
        func destination(of edge: Int) -> Int? {
            destinations += 1
            return edges[edge].1
        }
        func outDegree(of vertex: Int) -> Int { edges.filter { $0.0 == vertex }.count }
    }

    private func checkSparseRows(_ strategy: some ShortestDistancesAlgorithm<Input, Int>) {
        let sparse = Input()
        var iterator = sparse.lazy.shortestDistancesForAllPairs(repeating: strategy).makeIterator()
        #expect(sparse.listings == 0)
        #expect(iterator.next()?.distances == [0: 0, 1: 1, 2: 2, 3: 2])
        #expect(sparse.sources == [0])
        #expect(iterator.next()?.distances == [1: 0, 2: 1, 3: 1, 0: 2])
        #expect(sparse.sources == [0, 1])
        #expect(sparse.opened.sorted() == [0, 1, 2, 3])
        #expect(sparse.listings == 1)
        #expect(sparse.pulled.sorted() == Array(sparse.edges.indices))
    }

    private func check<A>(_ strategy: A)
    where A: SingleSourceShortestPathAlgorithm & ShortestDistancesAlgorithm, A.Graph == Input, A.Distance == Int, A.Weight == Int {
        checkSparseRows(strategy)
        checkSparseRows(strategy.distancesOnly())
        checkSparseRows(strategy.observing { _ in }.distancesOnly().observing { _ in })

        let saved = Input()
        let paths = Array(saved.lazy.shortestPathsForAllPairs(repeating: strategy))
        #expect(paths.compactMap(\.source) == [0, 1, 2, 3, 4])
        // Every row keeps the full listing, even when only the source is reachable.
        #expect(paths.first?.distances == [0: .finite(0), 1: .finite(1), 2: .finite(2), 3: .finite(2), 4: .infinite])
        #expect(paths.last?.distances == [0: .infinite, 1: .infinite, 2: .infinite, 3: .infinite, 4: .finite(0)])
        #expect(paths.first?.distance(to: 4) == .infinite)
        #expect(paths.last?.distance(to: 1) == .infinite)
        #expect(paths.dropFirst().first?.path(to: 0, in: saved)?.edges == [1, 4])

        let all = Input()
        let table = all.shortestPathsForAllPairs(using: strategy.allPairs())
        #expect(table.distance(from: 1, to: 0) == .finite(2))
        #expect(table.distance(from: 4, to: 1) == .infinite)
        for graph in [saved, all] {
            #expect(graph.listings == 1)
            #expect(graph.opened.sorted() == [0, 1, 2, 3, 4])
            #expect(graph.pulled.sorted() == Array(graph.edges.indices))
        }
    }

    @Test func breadthFirstRows() {
        check(BreadthFirstSearch<Input>())
        check(BreadthFirstSearch<Input>().allowingTraversal { $0.to != 4 })
    }

    @Test func allPairsStopsPullingSourcesAfterAnIncompleteRow() {
        let graph = Input()
        let strategy = BreadthFirstSearch<Input>().stoppingAfterExpanding(1)
        let table = graph.shortestPathsForAllPairs(using: strategy.allPairs())
        #expect(table.distances.isEmpty && table.predecessors.isEmpty)
        #expect(graph.sources == [0])
        #expect(graph.opened == [0])
    }

    @Test func aLaterOriginCanTakeAnEdgeRejectedByTheFirstOrigin() {
        let graph = Input([(0, 2), (1, 2), (2, 3), (2, 3), (3, 4)])
        let strategy = BreadthFirstSearch<Input>().allowingTraversal { step in
            step.to != 3 || (step.context.origin == 1 && step.via == 3)
        }
        let path = graph.shortestPath(fromAnyOf: [0, 1, 0], to: 3, using: strategy)
        #expect(path?.vertices == [1, 2, 3])
        #expect(path?.edges == [1, 3])
        #expect(graph.opened == [0, 1, 2])
        #expect(graph.pulled == [0, 1, 2, 3])
    }

    @Test(arguments: [5, 6])
    func aDiscoveryLimitStopsReadingButStillReportsReplayedEdges(limit: Int) {
        let graph = Input([(0, 2), (1, 2), (2, 3), (2, 4), (2, 0)])
        var examined: [Int] = []
        let strategy = BreadthFirstSearch<Input>()
            .allowingTraversal { $0.to != 3 || $0.context.origin == 1 }
            .stoppingAfterDiscovering(limit)
            .observing { event in
                if case .edgeExamined(let edge) = event { examined.append(edge) }
            }
        let visits = graph.search(fromAnyOf: [0, 1], using: strategy)
        #expect(graph.opened.isEmpty)
        let paths = visits.settledPaths()
        #expect(paths.path(to: 4)?.vertices == [0, 2, 4])
        #expect(paths.path(to: 3)?.vertices == (limit == 5 ? nil : [1, 2, 3]))
        #expect(graph.opened == [0, 1, 2])
        #expect(examined == (limit == 5 ? [0, 1, 2, 3] : [0, 1, 2, 3, 4, 2]))
        #expect(graph.pulled == (limit == 5 ? [0, 1, 2, 3] : [0, 1, 2, 3, 4]))
    }

    @Test func filtersKeepTheReplayRequirementsOfTheirBase() {
        let input = Input()
        let filtered = input.filterEdges { $0 != 1 }
        let paths = Array(filtered.lazy.shortestPathsForAllPairs(repeating: .bfs()))
        #expect(paths.first?.path(to: 2, in: filtered)?.edges == [0, 2])
        #expect(paths.dropFirst().first?.path(to: 2, in: filtered)?.edges == [2])
        #expect(input.opened.sorted() == [0, 1, 2, 3, 4])
        #expect(input.pulled.sorted() == Array(input.edges.indices))
    }

    // The first traversal examines the row at 1 but cannot reach 2.
    // From 1 the very same edges are within budget.
    private func checkReachability(_ strategy: some TraversalAlgorithm<Input>) {
        let input = Input([(0, 1), (1, 2), (1, 2), (2, 3)])
        let reached = input.reachableVertices(fromAnyOf: [0, 1, 0], using: strategy)
        #expect(reached == [0, 1, 2])
        #expect(input.opened.sorted() == [0, 1, 2])
        #expect(input.pulled.sorted() == [0, 1, 2, 3])
        #expect(input.listings == 0)
    }

    @Test func eachRootGetsItsOwnTraversalLimit() {
        checkReachability(.bfs().withinHops(1))
        checkReachability(.dfs().withinDepth(1))
        checkReachability(.dfs(order: .postorder).withinDepth(1, revisiting: .whenShallower))
        checkReachability(.iterativelyDeepeningDFS(maxDepth: 1))
    }

    @Test func eachRootAppliesItsOwnRulesToAnUnfinishedRow() {
        let input = Input([(0, 1), (1, 2), (1, 3), (1, 4)])
        var examined: [Int] = []
        let strategy = input.searchStrategy(
            .bfs().allowingTraversal { step in step.context.source == 0 || step.to != 2 }
                .stoppingAfterDiscovering(3)
                .observing(.edgeExamined) { examined.append($0) }
        )
        let reached = input.reachableVertices(fromAnyOf: [0, 0, 1], using: strategy.traversal())
        #expect(reached == [0, 1, 2, 3, 4])
        #expect(examined == [0, 1, 1, 2, 3])
        #expect(input.opened == [0, 1])
        #expect(input.pulled == [0, 1, 2, 3])
    }

    @Test func cancellationOnTheSecondRootDiscardsTheUnion() async {
        await Task {
            let input = Input([(0, 1), (1, 2)])
            var examined: [Int] = []
            let completed: Void? = try? input.withTaskCancellation { graph in
                let reached = graph.reachableVertices(
                    fromAnyOf: [0, 1, 3],
                    using: .dfs().withinDepth(1).observing(.edgeExamined) { edge in
                        examined.append(edge)
                        if examined.count == 3 { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                )
                #expect(reached.isEmpty)
            }
            #expect(completed == nil)
            #expect(examined == [0, 1, 1])
            #expect(input.opened == [0, 1])
            #expect(input.destinations == 2)
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func bestFirstExaminesSharedEdgesForEachRoot() {
            let input = Input([(0, 1), (1, 2)])
            var examined: [Int] = []
            let reached = input.reachableVertices(
                fromAnyOf: [0, 1],
                using: .bestFirst(heuristic: .uniform(0)).observing(.edgeExamined) { examined.append($0) }
            )
            #expect(reached == [0, 1, 2])
            #expect(examined == [0, 1, 1])
            #expect(input.opened == [0, 1, 2])
        }

        @Test func weightedTraversalsRepriceSharedRows() {
            var reads: [Int] = []
            let cost = CostDefinition<Input, UInt>.edge { edge in
                reads.append(edge)
                return 1
            }
            checkReachability(Dijkstra(weight: cost).withinCost(1).traversal())
            #expect(reads == [0, 1, 2, 1, 2, 3])
            checkReachability(UniformCostSearch(weight: cost).withinCost(1).traversal(edges: .relaxed))
            checkReachability(AStar(weight: cost, heuristic: .uniform(UInt(0)), calculateTotalCost: +).withinCost(1).traversal())
        }
    #endif

    @Test func limitedSearchResumesAnUnfinishedRowFromTheStart() {
        let graph = Input()
        let strategy = BreadthFirstSearch<Input>().stoppingAfterDiscovering(3)
        var rows = graph.lazy.shortestPathsForAllPairs(repeating: strategy).makeIterator()
        #expect(rows.next()?.isComplete == false)
        #expect(graph.pulled == [0, 1])
        #expect(rows.next()?.distance(to: 3) == .finite(1))
        #expect(graph.pulled == [0, 1, 2, 3])
        #expect(graph.opened == [0, 1])
    }

    @Test(arguments: [false, true])
    func cancellingAReplayedEdgeSkipsTheDestination(saved: Bool) async {
        await Task {
            let graph = Input()
            var examined: [Int] = []
            var lateEvents = 0
            let completed: Void? = try? graph.withTaskCancellation { view in
                let strategy = BreadthFirstSearch<CancellableGraphView<Input>>().observing { event in
                    if Task.isCancelled { lateEvents += 1 }
                    if case .edgeExamined(let edge) = event {
                        examined.append(edge)
                        if examined.count == 6 { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                }
                if saved {
                    #expect(view.lazy.shortestPathsForAllPairs(repeating: strategy).compactMap(\.source) == [0])
                } else {
                    #expect(view.lazy.shortestDistancesForAllPairs(repeating: strategy).map(\.source) == [0])
                }
            }
            #expect(completed == nil)
            #expect(examined == [0, 1, 2, 3, 4, 1])
            #expect(lateEvents == 0)
            #expect(graph.destinations == 5)
            #expect(graph.pulled == [0, 1, 2, 3, 4])
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func uniformCostRows() {
            check(UniformCostSearch<Input, Nonnegative<Int>>(weight: .uniform(Nonnegative(1))))
        }

        @Test func boundedRows() {
            check(Dial<Input>.dial(maximumEdgeWeight: 3, weight: .uniform(1)))
            check(Dial<Input>.zeroOneBFS(weight: .uniform(1)))
        }

        @Test func uniformCostReplaySkipsOnlyCostsIntoSettledVertices() {
            let graph = Input()
            var examined: [Int] = []
            var priced: [Int] = []
            let strategy = UniformCostSearch<Input, Nonnegative<Int>>(
                weight: .edge {
                    priced.append($0)
                    return Nonnegative(1)
                }
            ).observing(.edgeExamined) { examined.append($0) }
            var rows = graph.lazy.shortestDistancesForAllPairs(repeating: strategy).makeIterator()
            #expect(rows.next()?.distances[2] == 2)
            #expect(rows.next()?.distances[0] == 2)
            #expect(examined == [0, 1, 2, 3, 4, 1, 2, 3, 4, 0])
            #expect(priced == [0, 1, 2, 3, 1, 2, 3, 4])
            #expect(graph.pulled == [0, 1, 2, 3, 4])
        }

        @Test(arguments: [false, true])
        func boundedReplayUsesCurrentBinaryCosts(deque: Bool) {
            let graph = Input()
            var free = 2
            let costs = CostDefinition<Input, Int>.edge { $0 == free ? 0 : 1 }
            let strategy: Dial<Input> = deque ? .zeroOneBFS(weight: costs) : .dial(maximumEdgeWeight: 1, weight: costs)
            var rows = graph.lazy.shortestPathsForAllPairs(repeating: strategy).makeIterator()
            #expect(rows.next()?.path(to: 2, in: graph)?.edges == [0, 2])
            free = 1
            #expect(rows.next()?.path(to: 2, in: graph)?.edges == [1])
            #expect(graph.pulled == [0, 1, 2, 3, 4])
        }

        @Test(arguments: [false, true])
        func cancellationDuringReplayDiscardsOnlyTheCurrentRow(saved: Bool) async {
            await Task {
                let graph = Input()
                var priced: [Int] = []
                var lateEvents = 0
                let completed: Void? = try? graph.withTaskCancellation { view in
                    let cost: (Int) -> Int = { edge in
                        if edge == 1 && priced.contains(edge) { withUnsafeCurrentTask { $0?.cancel() } }
                        priced.append(edge)
                        return 1
                    }
                    if saved {
                        let strategy = UniformCostSearch<CancellableGraphView<Input>, Nonnegative<Int>>(
                            weight: .edge { Nonnegative(cost($0)) }
                        ).observing { _ in if Task.isCancelled { lateEvents += 1 } }
                        #expect(view.lazy.shortestPathsForAllPairs(repeating: strategy).compactMap(\.source) == [0])
                    } else {
                        let strategy = Dial<CancellableGraphView<Input>>.zeroOneBFS(weight: .edge(cost))
                            .observing { _ in if Task.isCancelled { lateEvents += 1 } }
                        #expect(view.lazy.shortestDistancesForAllPairs(repeating: strategy).map(\.source) == [0])
                    }
                }
                #expect(completed == nil)
                #expect(priced == (saved ? [0, 1, 2, 3, 1] : [0, 1, 2, 3, 4, 1]))
                #expect(graph.pulled == [0, 1, 2, 3, 4])
                #expect(lateEvents == 0)
            }.value
        }

        @Test func dijkstraRows() {
            check(Dijkstra<Input, Nonnegative<Int>>(weight: .uniform(Nonnegative(1))))
        }

        @Test func replayUsesTheCurrentCostAndSendsEveryEvent() {
            let graph = Input()
            var weights = [1, 9, 3, 2, 1]
            var events: [Int] = []
            let strategy = Dijkstra<Input, Nonnegative<Int>>(weight: .edge { Nonnegative(weights[$0]) })
                .observing(.edgeExamined) { events.append($0) }
            var rows = graph.lazy.shortestPathsForAllPairs(repeating: strategy).makeIterator()
            #expect(rows.next()?.path(to: 2, in: graph)?.edges == [0, 2])
            weights[1] = 1
            #expect(rows.next()?.path(to: 2, in: graph)?.edges == [1])
            #expect(events == [0, 1, 2, 3, 4, 1, 2, 3, 4, 0])
            #expect(graph.pulled == [0, 1, 2, 3, 4])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        private func checkBetweenness<A: SingleSourceAllShortestPathsAlgorithm>(_ strategy: A) where A.Graph == Input {
            let graph = Input()
            let scores = graph.centrality(using: .betweenness(using: strategy).unnormalized())
            // 0 lies between 2 and both 1 and 3. Vertex 1 also connects 0 to 2 and 3.
            #expect(scores.values == [0: 2, 1: 3, 2: 1, 3: 0, 4: 0])
            #expect(graph.listings == 1)
            #expect(graph.opened.sorted() == [0, 1, 2, 3, 4])
            #expect(graph.pulled.sorted() == Array(graph.edges.indices))
        }

        @Test func betweennessReplaysPredecessorEdgesForEachSource() {
            var examined: [Int] = []
            let search = BreadthFirstSearch<Input>().recordingAllPredecessors().observing(.edgeExamined) { examined.append($0) }
            checkBetweenness(search)
            #expect(examined == [0, 1, 2, 3, 4, 1, 2, 3, 4, 0, 4, 0, 1, 2, 3])
        }

        @Test func interruptedPredecessorReplayDiscardsEarlierScores() async {
            await Task {
                let input = Input()
                var examined: [Int] = []
                let completed: Void? = try? input.withTaskCancellation { graph in
                    let search = BreadthFirstSearch<CancellableGraphView<Input>>().recordingAllPredecessors().observing(.edgeExamined) { edge in
                        examined.append(edge)
                        if examined.count == 6 { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    #expect(graph.centrality(using: .betweenness(using: search)).values.isEmpty)
                }
                #expect(completed == nil)
                #expect(examined == [0, 1, 2, 3, 4, 1])
                #expect(input.opened == [0, 1, 2, 3])
            }.value
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            @Test func filteredTiesKeepTheirMultiplicityAndRecomputeCosts() {
                let input = Input([(0, 1), (1, 2), (1, 2), (1, 3), (2, 4), (3, 4), (1, 4)])
                let graph = input.filterEdges { $0 != 6 }
                var priced: [Int] = []
                let weight = CostDefinition<FilteredGraphView<Input>, Nonnegative<Int>>.edge { edge in
                    priced.append(edge)
                    return Nonnegative(1)
                }
                let search = Dijkstra(weight: weight).recordingAllPredecessors()
                let result = graph.centrality(using: .betweenness(using: search).unnormalized())
                // From either 0 or 1 to 4, two of three tied paths go through 2.
                #expect(result.values == [0: 0, 1: 3, 2: 4.0 / 3.0, 3: 2.0 / 3.0, 4: 0])
                #expect(input.opened.sorted() == [0, 1, 2, 3, 4])
                #expect(input.pulled.sorted() == Array(input.edges.indices))
                #expect(priced.sorted() == [0, 1, 1, 2, 2, 3, 3, 4, 4, 4, 5, 5, 5])
            }

            @Test func weightedBetweennessReplaysPredecessorEdges() {
                let weight = CostDefinition<Input, Nonnegative<Int>>.uniform(Nonnegative(1))
                checkBetweenness(Dijkstra(weight: weight).recordingAllPredecessors())
                checkBetweenness(UniformCostSearch(weight: weight).recordingAllPredecessors())
                checkBetweenness(Dial<Input>.dial(maximumEdgeWeight: 3, weight: .uniform(1)).recordingAllPredecessors())
                checkBetweenness(Dial<Input>.zeroOneBFS(weight: .uniform(1)).recordingAllPredecessors())
            }
        #endif
    #endif
}
