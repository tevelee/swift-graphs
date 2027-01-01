#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct SinglePassTopologicalTests {
        private final class Input: IncidenceGraph, VertexListGraph {
            let links: [(Int, Int)]
            let listing: [Int]
            var vertexCount: Int { listing.count }
            var listings = 0
            var opened: [Int] = []
            var destinations: [Int] = []
            var missingDestination: Int?

            init(_ links: [(Int, Int)] = [(0, 2), (0, 2), (0, 1), (2, 3), (1, 3)], listing: [Int] = [0, 1, 2, 3, 4]) {
                self.links = links
                self.listing = listing
            }
            func vertices() -> AnyIterator<Int> {
                listings += 1
                return AnyIterator((listings == 1 ? listing : []).makeIterator())
            }
            func outgoingEdges(of v: Int) -> AnyIterator<Int> {
                let repeated = opened.contains(v)
                opened.append(v)
                return AnyIterator(links.indices.filter { !repeated && links[$0].0 == v }.makeIterator())
            }
            func source(of edge: Int) -> Int? { links[edge].0 }
            func destination(of edge: Int) -> Int? {
                destinations.append(edge)
                return edge == missingDestination ? nil : links[edge].1
            }
            func outDegree(of v: Int) -> Int { links.filter { $0.0 == v }.count }
        }

        @Test(arguments: ["default", "priority", "dfs", "observedDFS", "observedKahn", "saved"])
        func reductionReplaysItsInputInOriginalOrder(method: String) throws {
            let graph = Input([(0, 3), (0, 2), (0, 1), (0, 1), (1, 2), (2, 3)], listing: [2, 0, 4, 3, 1])
            var examined: [Int] = []
            let result: FilteredGraphView<Input>?
            switch method {
                case "default": result = graph.transitiveReduction()
                case "priority": result = graph.transitiveReduction(using: .kahn().prioritizing(by: >))
                case "dfs": result = graph.transitiveReduction(using: .dfs())
                case "observedDFS":
                    result = graph.transitiveReduction(using: .dfs().observing(.edgeExamined) { examined.append($0) })
                    #expect(examined == [5, 0, 1, 2, 3, 4])
                case "observedKahn":
                    result = graph.transitiveReduction(using: .kahn().observing(.edgeExamined) { examined.append($0) })
                    #expect(examined == [5, 0, 1, 2, 3, 4, 0, 1, 2, 3, 4, 5])
                default: result = TopologicalSortResult(sortedVertices: [0, 1, 2, 3, 4]).transitiveReduction(in: graph)
            }
            let reduced = try #require(result)
            #expect(Array(reduced.vertices()) == graph.listing)
            #expect(Array(reduced.outgoingEdges(of: 0)) == [2])
            #expect(reduced.destination(of: 0) == nil)
            #expect(reduced.edge(from: 0, to: 1) == 2)
            #expect(reduced.reachableVertices(from: 0) == [0, 1, 2, 3])
            #expect(Array(reduced.filterEdges { $0 != 4 }.outgoingEdges(of: 0)) == [2])
            #expect(graph.listings == 1)
            #expect(graph.opened.sorted() == [0, 1, 2, 3, 4])
        }

        @Test(arguments: ["kahn", "dfs", "priority", "supplied"])
        func sortedReductionKeepsOriginalListing(method: String) throws {
            let input = Input([(0, 1), (0, 2), (0, 1), (1, 2), (2, 3), (0, 4)])
            var comparisons = 0
            let graph = input.induced(by: [2, 0, 4, 3, 1]).orderingOutgoingEdges {
                comparisons += 1
                return $0 > $1
            }
            var examined: [Int] = []
            let result: FilteredGraphView<OrderedIncidences<InducedSubgraph<Input>>>?
            switch method {
                case "dfs":
                    result = graph.transitiveReduction(using: .dfs().observing(.edgeExamined) { examined.append($0) })
                    #expect(examined == [4, 5, 2, 1, 0, 3])
                case "priority": result = graph.transitiveReduction(using: .kahn().prioritizing(by: >))
                case "supplied": result = TopologicalSortResult(sortedVertices: [0, 1, 2, 3, 4]).transitiveReduction(in: graph)
                default: result = graph.transitiveReduction()
            }
            let reduced = try #require(result)
            let work = comparisons
            #expect(Array(reduced.outgoingEdges(of: 0)) == [5, 2])
            #expect(Array(reduced.edges()) == [4, 2, 5, 3])
            #expect(reduced.edgeCount == 4)
            #expect(Array(reduced.filterVertices { $0 != 4 }.edges()) == [4, 2, 3])
            let again = try #require(reduced.transitiveReduction())
            #expect(Array(again.edges()) == [4, 2, 5, 3])
            #expect(Array(again.outgoingEdges(of: 0)) == [5, 2])
            #expect(again.edge(from: 0, to: 1) == 2)
            #expect(comparisons == work)
            #expect(input.listings == 1)
            #expect(input.opened.sorted() == [0, 1, 2, 3, 4])
        }

        private struct SuppliedOrder: TopologicalSortAlgorithm {
            func topologicalSort(in graph: Input, observation: AlgorithmObservation<Never>?) -> TopologicalSortResult<Int> {
                TopologicalSortResult(sortedVertices: [0, 1, 2, 3, 4])
            }
        }

        @Test func suppliedOrderCanLeaveTheOnlyReadToTheReduction() throws {
            let graph = Input([(0, 2), (0, 1), (1, 2)])
            let reduced = try #require(graph.transitiveReduction(using: SuppliedOrder()))
            #expect(Array(reduced.outgoingEdges(of: 0)) == [1])
            #expect(reduced.reachableVertices(from: 0) == [0, 1, 2])
            #expect(graph.listings == 1 && graph.opened == graph.listing)
        }

        @Test func aConsumedListingCannotProduceAnEmptyReduction() {
            let graph = Input([(0, 2), (0, 1), (1, 2)])
            let order = graph.topologicalSort(using: .kahn())
            #expect(order.transitiveReduction(in: graph) == nil)
        }

        @Test func reductionRejectsAnInvalidOrderBeforeReturningAView() {
            for order in [[0, 1], [0, 1, 1], [1, 0, 2], [0, 1, 3]] {
                let graph = Input([(0, 1), (1, 2)], listing: [0, 1, 2])
                #expect(TopologicalSortResult(sortedVertices: order).transitiveReduction(in: graph) == nil)
            }
        }

        @Test func cancellationCannotPublishAPartiallyReducedView() async {
            await Task {
                let graph = Input([(0, 2), (0, 1), (1, 2)])
                let result = try? graph.withTaskCancellation { view in
                    let reduced = view.transitiveReduction(
                        using: .dfs().observing(.edgeExamined) { _ in
                            withUnsafeCurrentTask { $0?.cancel() }
                        }
                    )
                    #expect(reduced == nil)
                    return true
                }
                #expect(result == nil)
                #expect(graph.opened == [0])
            }.value
        }

        @Test(arguments: [false, true])
        func scheduleKeepsParallelEdgesAndEventOrder(priority: Bool) {
            let graph = Input()
            var examined: [Int] = []
            let algorithm = priority ? Kahn<Input>().prioritizing(by: <) : Kahn<Input>()
            let result = graph.topologicalSort(using: algorithm.observing(.edgeExamined) { examined.append($0) })
            #expect(result.isValid)
            #expect(result.sortedVertices == (priority ? [0, 1, 2, 3, 4] : [0, 4, 2, 1, 3]))
            let scan = [0, 1, 2, 4, 3]
            #expect(examined == scan + (priority ? scan : [0, 1, 2, 3, 4]))
            #expect(graph.destinations == scan)
            #expect(graph.opened == [0, 1, 2, 3, 4])
            #expect(graph.listings == 1)
        }

        @Test func suppliedOrderChecksAndSchedulesInOnePass() {
            let graph = Input(listing: [2, 4, 0, 2, 3, 1])
            let order = TopologicalSortResult(sortedVertices: [0, 1, 2, 3, 4])
            #expect(order.generationsResult(in: graph) == .generations([[4, 0], [2, 1], [3]]))
            #expect(graph.listings == 1)
            #expect(graph.opened == order.sortedVertices)
            #expect(graph.destinations == [0, 1, 2, 4, 3])
        }

        @Test func suppliedOrderRequiresLiveEndpoints() {
            let graph = Input()
            graph.missingDestination = 0
            let order = TopologicalSortResult(sortedVertices: [0, 1, 2, 3, 4])
            #expect(order.generationsResult(in: graph) == .invalidOrder)
            #expect(graph.opened == [0])
            #expect(graph.destinations == [0])
        }

        @Test(arguments: [false, true])
        func savedGenerationsNeverReopenInputs(priority: Bool) {
            let graph = Input()
            let algorithm = priority ? Kahn<Input>().prioritizing(by: <) : Kahn<Input>()
            let result = graph.topologicalSort(using: algorithm)
            let expected = [[0, 4], [1, 2], [3]]
            #expect(result.generations(in: graph) == expected)
            #expect(result.generationsResult(in: graph) == .generations(expected))
            #expect(graph.listings == 1)
            #expect(graph.opened == [0, 1, 2, 3, 4])
            let plain = TopologicalSortResult(sortedVertices: result.sortedVertices)
            #expect(Set([plain, result]).count == 1)
        }

        @Test(arguments: [false, true])
        func missingDestinationsKeepTheirPlaceInTheScan(priority: Bool) {
            let links = [(0, 3), (0, 2), (2, 4)]
            let graph = Input(links)
            graph.missingDestination = 0
            let algorithm = priority ? Kahn<Input>().prioritizing(by: <) : Kahn<Input>()
            var examined: [Int] = []
            let result = graph.topologicalSort(using: algorithm.observing(.edgeExamined) { examined.append($0) })
            #expect(result.isValid)
            #expect(examined == [0, 1, 2, 0, 1, 2])

            let input = Input(links)
            input.missingDestination = 0
            var weighed: [Int] = []
            let path = input.longestPath(
                weight: .edge { edge in
                    weighed.append(edge)
                    return 1
                }
            )
            #expect(weighed == [1, 2])
            #expect(path?.edges == [1, 2])
        }

        @Test func suppliedOrderChecksAndWeighsEachRowOnce() {
            let graph = Input(listing: [2, 4, 0, 2, 3, 1])
            let order = TopologicalSortResult(sortedVertices: [0, 1, 2, 3, 4])
            let path = order.longestPath(in: graph, weight: .uniform(1))
            #expect(path?.edges.count == 2)
            #expect(graph.listings == 1)
            #expect(graph.opened == order.sortedVertices)
            #expect(graph.destinations == [0, 1, 2, 4, 3])
        }

        @Test func consumedRowsCannotProduceATrivialCriticalPath() {
            let graph = Input()
            let order = graph.topologicalSort()
            #expect(order.longestPath(in: graph, weight: .uniform(1)) == nil)
            #expect(graph.listings == 1)
        }

        @Test func criticalPathUsesTheOriginalEdgesInReadyOrder() {
            // Restart after a negative prefix. Two routes tie, and 2 becomes ready before 1.
            let graph = Input([(0, 2), (0, 2), (0, 1), (2, 3), (1, 3), (4, 0)])
            let weights = [2, 7, 7, 3, 3, -5]
            var reads: [Int] = []
            let path = graph.longestPath(
                weight: .edge { edge in
                    reads.append(edge)
                    return weights[edge]
                }
            )
            #expect(path?.vertices == [0, 2, 3])
            #expect(path?.edges == [1, 3])
            #expect(graph.listings == 1)
            #expect(graph.opened == [0, 1, 2, 3, 4])
            #expect(graph.destinations == [0, 1, 2, 4, 3, 5])
            #expect(reads == [5, 0, 1, 2, 3, 4])
        }

        @Test func aCycleOutsideTheCriticalPathStillPreventsWeighingEdges() {
            let input = Input([(0, 1), (1, 2), (4, 4)])
            var reads = 0
            let path = input.longestPath(
                weight: .edge { _ in
                    reads += 1
                    return 1
                }
            )
            #expect(path == nil)
            #expect(reads == 0)
            #expect(input.listings == 1 && input.opened.count == 5)
        }

        @Test func interruptedCriticalPathStopsReadingRetainedEdges() async {
            await Task {
                let input = Input()
                var reads: [Int] = []
                let completed = try? input.withTaskCancellation { graph in
                    let path = graph.longestPath(
                        weight: .edge { edge in
                            reads.append(edge)
                            withUnsafeCurrentTask { $0?.cancel() }
                            return 1
                        }
                    )
                    #expect(path == nil)
                    return true
                }
                #expect(completed == nil)
                #expect(reads == [0])
                #expect(input.opened == [0, 1, 2, 3, 4])
            }.value
        }

        @Test func depthFirstSortKeepsTheOriginalSchedule() {
            // A second DFS root reaches a completed subtree through a longer chain.
            let links = [(0, 3), (0, 3), (3, 4), (1, 2), (2, 3)]
            let expected = [[0, 1], [2], [3], [4]]
            let graph = Input(links)
            let result = graph.topologicalSort()
            #expect(result.sortedVertices == [1, 2, 0, 3, 4])
            #expect(result.generations(in: graph) == expected)
            #expect(result.generationsResult(in: graph) == .generations(expected))
            #expect(graph.listings == 1)
            #expect(graph.opened == [0, 3, 4, 1, 2])
            #expect(graph.destinations == [0, 2, 1, 3, 4])

            var examined: [Int] = []
            let observed = Input(links)
            let batches = observed.topologicalGenerations(using: .dfs().observing(.edgeExamined) { examined.append($0) })
            #expect(batches == expected)
            #expect(examined == [0, 1, 2, 3, 4])
            #expect(observed.listings == 1)
            #expect(observed.opened == graph.opened)
        }

        @Test func nestedCrossEdgesKeepTheirOwnSourceGeneration() {
            // Vertices 0, 1 and 2 finish first. Vertex 3 reaches 0 and 1
            // on either side of the subtree at 4. A later root delays both sources.
            let links = [(3, 0), (3, 4), (3, 1), (4, 2), (4, 5), (4, 2), (5, 6), (7, 3), (8, 7)]
            let graph = Input(links, listing: Array(0 ... 8))
            let result = graph.topologicalSort(using: .dfs())
            let expected = [[8], [7], [3], [0, 1, 4], [2, 5], [6]]
            #expect(result.generations(in: graph) == expected)
            #expect(result.generationsResult(in: graph) == .generations(expected))
            #expect(graph.listings == 1)
            #expect(graph.opened == graph.listing)
            #expect(graph.destinations.sorted() == Array(links.indices))
        }

        @Test func everyDirectedTripleSchedulesExactlyTheReadyLayers() {
            for mask in 0 ..< 512 {
                let links = (0 ..< 9).compactMap { mask & (1 << $0) == 0 ? nil : ($0 / 3, $0 % 3) }
                let listing = [4, 2, 0, 3, 1]
                var pending = listing
                var batches: [[Int]] = []
                while !pending.isEmpty {
                    let blocked = Set(links.filter { pending.contains($0.0) }.map(\.1))
                    let ready = pending.filter { !blocked.contains($0) }
                    if ready.isEmpty { break }
                    batches.append(ready)
                    pending.removeAll { !blocked.contains($0) }
                }

                let graph = Input(links, listing: listing)
                let result = graph.topologicalSort(using: .kahn().prioritizing(by: <))
                let expected = pending.isEmpty ? batches : nil
                guard result.generations(in: graph) == expected, graph.listings == 1, graph.opened.count == 5,
                    Input(links, listing: listing).topologicalGenerations(using: .dfs()) == expected,
                    Input(links, listing: listing).topologicalGenerations() == expected,
                    Array(Input(links, listing: listing).readyGenerations()) == batches
                else {
                    Issue.record("Wrong generation schedule for mask \(mask)")
                    return
                }
                if !pending.isEmpty {
                    let cycle = result.cycleVertices
                    guard !cycle.isEmpty, Set(cycle).isSubset(of: pending),
                        cycle.indices.allSatisfy({ index in
                            links.contains { $0 == (cycle[index], cycle[(index + 1) % cycle.count]) }
                        })
                    else {
                        Issue.record("Invalid witness \(cycle) for mask \(mask)")
                        return
                    }
                }
            }
        }

        @Test func cancellationAfterClosingACycleStopsDepthFirstEvents() async {
            let counts = await Task {
                let graph = Input([(0, 0), (1, 2)])
                var finished: [Int] = []
                var cycles = 0
                let result = try? graph.withTaskCancellation { view in
                    view.topologicalSort(
                        using: .dfs().observing { event in
                            switch event {
                                case .vertexFinished(let vertex):
                                    finished.append(vertex)
                                    withUnsafeCurrentTask { $0?.cancel() }
                                case .cycleDetected: cycles += 1
                                default: break
                            }
                        }
                    )
                }
                #expect(result == nil)
                return (finished, graph.opened, cycles)
            }.value
            #expect(counts.0 == [0])
            #expect(counts.1 == [0])
            #expect(counts.2 == 0)
        }

        @Test func cancelledComparisonEndsPriorityCallbacks() async {
            let counts = await Task {
                let graph = Input([])
                var comparisons = 0
                var events = 0
                let result = try? graph.withTaskCancellation { view in
                    view.topologicalSort(
                        using: .kahn().prioritizing { _, _ in
                            comparisons += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                            return false
                        }.observing { _ in events += 1 }
                    )
                }
                #expect(result == nil)
                return (comparisons, events)
            }.value
            #expect(counts.0 == 1)
            #expect(counts.1 == 0)
        }

        @Test func cancellationDuringScanSkipsPriorityQueue() async {
            let counts = await Task {
                let graph = Input()
                var comparisons = 0
                var events = 0
                _ = try? graph.withTaskCancellation { view in
                    view.topologicalSort(
                        using: .kahn().prioritizing { _, _ in
                            comparisons += 1
                            return false
                        }.observing { _ in
                            events += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                        }
                    )
                }
                return (comparisons, events, graph.opened, graph.destinations)
            }.value
            #expect(counts.0 == 0)
            #expect(counts.1 == 1)
            #expect(counts.2 == [0])
            #expect(counts.3.isEmpty)
        }

        @Test func onlyOptedInSortsStopBeforeListingVertices() async {
            let counts = await Task {
                let graph = Input()
                _ = try? graph.withTaskCancellation { view in
                    withUnsafeCurrentTask { $0?.cancel() }
                    return view.topologicalSort(using: .kahn())
                }
                let order = Input().topologicalSort(using: .kahn().prioritizing(by: <))
                return (graph.listings, order.sortedVertices)
            }.value
            #expect(counts.0 == 0)
            #expect(counts.1 == [0, 1, 2, 3, 4])
        }

        @Test func lazyBatchesSortTiesInVertexOrder() {
            let graph = Input()
            let batches = graph.readyGenerations()
            #expect(graph.listings == 0)
            #expect(Array(batches) == [[0, 4], [1, 2], [3]])
            #expect(graph.opened == [0, 1, 2, 3, 4])
            #expect(graph.listings == 1)
        }

        @Test(arguments: [false, true])
        func witnessExcludesBlockedDescendants(priority: Bool) {
            let graph = Input([(0, 1), (1, 2), (2, 1), (1, 3)])
            var cycles: [[Int]] = []
            let algorithm = priority ? Kahn<Input>().prioritizing(by: <) : Kahn<Input>()
            let result = graph.topologicalSort(using: algorithm.observing(Kahn<Input>.EventCases.cycleDetected) { cycles.append($0) })
            #expect(result.sortedVertices == [0, 4])
            #expect(result.hasCycle)
            #expect(result.cycleVertices.count == 2 && Set(result.cycleVertices) == [1, 2])
            #expect(cycles == [result.cycleVertices])
            #expect(graph.opened == [0, 1, 2, 3, 4])
            #expect(graph.destinations.sorted() == Array(graph.links.indices))
        }
    }
#endif
