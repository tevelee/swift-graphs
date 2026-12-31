#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct SPFARowTests {
        private final class Line: IncidenceGraph, VertexListGraph {
            let listing = AnyIterator([0, 1].makeIterator())
            let vertexCount = 2
            func vertices() -> AnyIterator<Int> { listing }
            func outgoingEdges(of vertex: Int) -> [Int] { vertex == 1 ? [0] : [] }
            func source(of edge: Int) -> Int? { 1 }
            func destination(of edge: Int) -> Int? { 0 }
        }

        @Test func spfaRetainsTheRemainingSources() {
            let rows = Array(Line().lazy.shortestPathsForAllPairs(repeating: .spfa(weight: .uniform(1))))
            #expect(rows.map(\.source) == [0, 1])
            #expect(rows.first?.distance(to: 1) == .infinite)
            #expect(rows.last?.distance(to: 0) == .finite(1))
        }

        private final class Input: IncidenceGraph, VertexListGraph {
            let links: [(Int, Int)]
            var opened: [Int] = []
            var destinations: [Int] = []
            var listings = 0

            init(_ links: [(Int, Int)] = [(0, 1), (0, 2), (1, 3), (2, 1), (1, 3)]) {
                self.links = links
            }
            func vertices() -> AnyIterator<Int> {
                listings += 1
                return AnyIterator((listings == 1 ? [0, 1, 2, 3, 4] : []).makeIterator())
            }
            var vertexCount: Int { Array(vertices()).count }
            func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
                let repeated = opened.contains(vertex)
                opened.append(vertex)
                return AnyIterator(links.indices.filter { !repeated && links[$0].0 == vertex }.makeIterator())
            }
            func source(of edge: Int) -> Int? { links[edge].0 }
            func destination(of edge: Int) -> Int? {
                destinations.append(edge)
                return links[edge].1
            }
            func outDegree(of vertex: Int) -> Int { links.filter { $0.0 == vertex }.count }
        }

        @Test func cheaperDetourPropagatesThroughAnAlreadyExaminedVertex() {
            let graph = Input()
            let weights = [6, 2, 5, -3, 4]
            let result = graph.shortestPaths(from: 0, using: .spfa(weight: .edge { weights[$0] }))
            #expect(!result.hasNegativeCycle)
            #expect(result.distance(to: 3) == .finite(3))
            #expect(result.path(to: 3, in: graph)?.edges == [1, 3, 4])
            #expect(graph.listings == 1)
            #expect(graph.opened == [0, 1, 2, 3])
        }

        @Test func laterSourcesReplayEdgesButReadCostsAgain() {
            let graph = Input()
            var costs: [Int] = []
            var events: [Int] = []
            let strategy = SPFA<Input, Int>(
                weight: .edge { edge in
                    costs.append(edge)
                    return [6, 2, 5, -3, 4][edge]
                }
            ).observing(.edgeExamined) { events.append($0) }
            var rows = graph.lazy.shortestPathsForAllPairs(repeating: strategy).makeIterator()
            #expect(graph.listings == 0 && graph.opened.isEmpty)
            #expect(rows.next()?.distance(to: 3) == .finite(3))
            #expect(graph.opened == [0, 1, 2, 3])
            #expect(rows.next()?.distance(to: 3) == .finite(4))
            #expect(rows.next()?.distance(to: 3) == .finite(1))
            #expect(graph.destinations == [0, 1, 2, 4, 3])
            #expect(events == [0, 1, 2, 4, 3, 2, 4, 2, 4, 3, 2, 4])
            #expect(costs == events)
            #expect(rows.next()?.source == 3)
            #expect(rows.next()?.source == 4)
            #expect(rows.next() == nil)
            #expect(graph.opened == [0, 1, 2, 3, 4])
            #expect(graph.listings == 1)
        }

        @Test func aNegativeLoopImprovesTheNextEdgeInTheSameRow() {
            let graph = Input([(0, 0), (0, 1)])
            var costs: [Int] = []
            let strategy = SPFA<Input, Int>(weight: .uniform(-1))
                .observing(.edgeRelaxed) { costs.append($0.newCost) }
            let row = graph.shortestPaths(from: 0, using: strategy)
            #expect(row.hasNegativeCycle)
            #expect(costs.prefix(4) == [-1, -2, -2, -3])
            #expect(graph.opened == [0, 1])
        }

        @Test func onlySourcesThatReachTheNegativeCycleReportIt() {
            let graph = Input([(0, 1), (1, 1), (2, 3)])
            let rows = Array(graph.lazy.shortestPathsForAllPairs(repeating: .spfa(weight: .uniform(-1))))
            #expect(rows.map(\.hasNegativeCycle) == [true, true, false, false, false])
            #expect(rows[2].distance(to: 3) == .finite(-1))
            #expect(graph.opened == [0, 1, 2, 3, 4])
        }

        @Test func allPairsAndDistanceRowsShareOnlyTheirOwnInput() {
            let strategy = SPFA<Input, Int>(weight: .uniform(1))
            let first = Input([(0, 1), (1, 2)])
            let table = first.shortestPathsForAllPairs(using: strategy.allPairs())
            #expect(table.distance(from: 1, to: 2) == .finite(1))
            let second = Input([(0, 1), (1, 3)])
            let rows = Array(second.lazy.shortestDistancesForAllPairs(repeating: strategy.distancesOnly()))
            #expect(rows[1].distances == [1: 0, 3: 1])
            #expect(second.opened == [0, 1, 3, 2, 4])
            #expect(first.opened == [0, 1, 2, 3, 4])
        }

        private final class Probe {
            var cancelOnRead = false
            var extraReads = 0
        }

        private struct Vertex: Hashable {
            let id: Int
            let probe: Probe

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

            func hash(into hasher: inout Hasher) {
                hasher.combine(id)
                if Task.isCancelled { probe.extraReads += 1 }
                if probe.cancelOnRead { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }

        @Test(arguments: [false, true])
        func interruptedDistanceReadStopsBeforeTheReplayLookup(shared: Bool) async {
            await Task {
                let probe = Probe()
                let source = Vertex(id: 0, probe: probe)
                let target = Vertex(id: 1, probe: probe)
                let graph = InlineGraph(edges: [(source, target)])
                let completed: Void? = try? graph.withTaskCancellation { view in
                    typealias View = CancellableGraphView<InlineGraph<Vertex, SimpleEdge<Vertex>>>
                    let strategy = SPFA<View, Int>(weight: .uniform(1))
                        .observing(.vertexExamined) { vertex in probe.cancelOnRead = vertex == target }
                    if shared {
                        let rows = Array(view.lazy.shortestPathsForAllPairs(repeating: strategy))
                        #expect(rows.isEmpty)
                    } else {
                        let row = view.shortestPaths(from: source, using: strategy)
                        #expect(!row.isComplete)
                    }
                }
                #expect(completed == nil)
                #expect(probe.extraReads == 0)
            }.value
        }

        @Test(arguments: [1, 6, 8])
        func cancellationStopsBeforeTheCostOfAFreshOrReplayedEdge(at limit: Int) async {
            await Task {
                let graph = Input()
                var examined = 0
                var observed = 0
                var costs = 0
                let completed: Void? = try? graph.withTaskCancellation { view in
                    let strategy = SPFA<CancellableGraphView<Input>, Int>(
                        weight: .edge { edge in
                            costs += 1
                            return [6, 2, 5, -3, 4][edge]
                        }
                    ).observing { event in
                        if Task.isCancelled { observed += 1 }
                        if case .edgeExamined = event {
                            examined += 1
                            if examined == limit { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    }
                    let rows = Array(view.lazy.shortestPathsForAllPairs(repeating: strategy))
                    #expect(rows.count == (limit == 8 ? 1 : 0))
                }
                #expect(completed == nil)
                #expect(observed == 0)
                #expect(costs == limit - 1)
                #expect(examined == limit)
                #expect(graph.destinations.count == (limit == 1 ? 1 : 5))
            }.value
        }
    }
#endif
