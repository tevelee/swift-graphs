#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct DistanceExtremaCancellationTests {
        enum Query: CaseIterable, Sendable {
            case single, all, radius, diameter
        }

        private typealias Line = InlineGraph<Int, SimpleEdge<Int>>

        private struct Label: Comparable {
            let source: Int
            let cost: Int
            let compare: (Bool) -> Void

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.cost == rhs.cost }
            static func < (lhs: Self, rhs: Self) -> Bool {
                lhs.compare(lhs.source == rhs.source)
                return lhs.cost < rhs.cost
            }
        }

        private struct Rows<G: IncidenceGraph>: ShortestDistancesAlgorithm where G.VertexDescriptor == Int {
            typealias Graph = G
            typealias Distance = Label
            typealias Event = Never
            let compare: (Bool) -> Void

            func shortestDistances<Map: MutablePropertyMap<Int, Label?>>(
                from source: Int,
                in graph: G,
                storingIn row: inout Map,
                observation: AlgorithmObservation<Never>?
            ) -> Bool {
                for vertex in 0 ... 3 {
                    row[vertex] = Label(source: source, cost: abs(vertex - source), compare: compare)
                }
                return true
            }
        }

        // Four costs per row and four rows. Interrupt the first or the final comparison.
        @Test(arguments: Query.allCases, [1, 3])
        func interruptedComparisonsDiscardTheResult(_ query: Query, after limit: Int) async {
            await Task {
                let graph = Line(edges: [(0, 1), (1, 0), (1, 2), (2, 1), (2, 3), (3, 2)])
                let result: Void? = try? graph.withTaskCancellation { view in
                    var comparisons = 0
                    let strategy = Rows<CancellableGraphView<Line>> { withinRow in
                        #expect(!Task.isCancelled)
                        if withinRow == (query == .single || query == .all) {
                            comparisons += 1
                            if comparisons == limit { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    }
                    switch query {
                        case .single: #expect(view.distanceMetrics.eccentricity(of: 0, using: strategy) == nil)
                        case .all:
                            let metrics = view.distanceMetrics.eccentricities(using: strategy)
                            #expect(!metrics.isComplete && metrics.values.isEmpty)
                        case .radius: #expect(view.distanceMetrics.radius(using: strategy) == nil)
                        case .diameter: #expect(view.distanceMetrics.diameter(using: strategy) == nil)
                    }
                }
                #expect(result == nil)
                #expect(Task.isCancelled)
                let ordinary = graph.distanceMetrics.eccentricities(using: Rows { _ in })
                #expect(ordinary.radius?.finiteValue?.cost == 2)
                #expect(ordinary.diameter?.finiteValue?.cost == 3)
            }.value
        }
    }
#endif
