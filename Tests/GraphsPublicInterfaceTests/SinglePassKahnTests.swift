#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct SinglePassKahnTests {
        private final class Input: IncidenceGraph, VertexListGraph {
            let links: [(Int, Int)]
            let vertexCount = 5
            var listings = 0
            var opened: [Int] = []
            var destinations: [Int] = []

            init(_ links: [(Int, Int)] = [(0, 2), (0, 2), (0, 1), (2, 3), (1, 3)]) {
                self.links = links
            }
            func vertices() -> AnyIterator<Int> {
                listings += 1
                return AnyIterator((0 ..< (listings == 1 ? vertexCount : 0)).makeIterator())
            }
            func outgoingEdges(of v: Int) -> AnyIterator<Int> {
                let repeated = opened.contains(v)
                opened.append(v)
                return AnyIterator(links.indices.filter { !repeated && links[$0].0 == v }.makeIterator())
            }
            func source(of edge: Int) -> Int? { links[edge].0 }
            func destination(of edge: Int) -> Int? {
                destinations.append(edge)
                return links[edge].1
            }
            func outDegree(of v: Int) -> Int { links.filter { $0.0 == v }.count }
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

        @Test func everyDirectedTripleSchedulesExactlyTheReadyLayers() {
            for mask in 0 ..< 512 {
                let links = (0 ..< 9).compactMap { mask & (1 << $0) == 0 ? nil : ($0 / 3, $0 % 3) }
                var pending = Array(0 ..< 5)
                var batches: [[Int]] = []
                while !pending.isEmpty {
                    let blocked = Set(links.filter { pending.contains($0.0) }.map(\.1))
                    let ready = pending.filter { !blocked.contains($0) }
                    if ready.isEmpty { break }
                    batches.append(ready)
                    pending.removeAll { !blocked.contains($0) }
                }

                let graph = Input(links)
                let result = graph.topologicalSort(using: .kahn().prioritizing(by: <))
                let expected = pending.isEmpty ? batches : nil
                guard result.generations(in: graph) == expected, graph.listings == 1, graph.opened.count == 5,
                    Input(links).topologicalGenerations() == expected, Array(Input(links).readyGenerations()) == batches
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
