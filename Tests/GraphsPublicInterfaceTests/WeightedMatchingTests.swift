#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    private enum PairCost: EdgeProperty { static let defaultValue = 0 }

    extension EdgePropertyValues {
        fileprivate var pairCost: Int {
            get { self[PairCost.self] }
            set { self[PairCost.self] = newValue }
        }
    }

    struct WeightedMatchingTests {
        private func shifts() throws -> BipartiteGraphView<KeyedGraph<String, NoValue, Int>> {
            var graph = KeyedGraph<String, NoValue, Int>()
            for person in ["Ada", "Ben", "Cleo"] { graph.addVertex(person) }
            for shift in ["early", "late", "night"] { graph.addVertex(shift) }
            for (person, shift, cost) in [
                ("Ada", "early", 1), ("Ada", "late", 2), ("Ada", "night", 9),
                ("Ben", "early", 1), ("Ben", "late", 8), ("Ben", "night", 9),
                ("Cleo", "early", 4), ("Cleo", "night", 3),
            ] {
                graph.addEdge(from: person, to: shift, value: cost)
            }
            return try #require(BipartiteGraphView(graph))
        }

        @Test func everyoneGetsAShiftAtTheLowestTotalCost() throws {
            let shifts = try shifts()
            let assignment = shifts.maximumMatching(using: .hungarian(minimizing: shifts.costFromBase(.value { $0 })))
            #expect(assignment.matchingSize == 3)
            #expect(assignment.treeCount == 3 && assignment.edges().map(\.base) == assignment.matchingEdges)
            #expect(["Ada", "Ben", "Cleo"].map { assignment.partner(of: $0) } == ["late", "early", "night"])
            #expect(assignment.matchingEdges.reduce(0) { $0 + shifts.base[$1] } == 6)
            #expect(assignment.unmatchedVertices.isEmpty)
        }

        @Test func everyoneGetsAShiftAtTheHighestTotalValue() throws {
            let shifts = try shifts()
            let assignment = shifts.maximumMatching(using: .hungarian(maximizing: shifts.costFromBase(.value { $0 })))
            #expect(["Ada", "Ben", "Cleo"].map { assignment.partner(of: $0) } == ["night", "late", "early"])
            #expect(assignment.matchingEdges.reduce(0) { $0 + shifts.base[$1] } == 21)
        }

        @Test func alternatingPathCanRecoverFromAnOversizedDifference() throws {
            // Giving up the first match costs another m. The alternating path then
            // has a temporary cost of 1.5m, but ends up cheaper by half of m.
            let m = Double.greatestFiniteMagnitude
            let graph = WeightedGraph<Int, Double> {
                (0, 2, -m)
                (0, 3, -m)
                (1, 2, m / 2)
                (1, 3, m)
            }
            let view = try #require(graph.bipartiteView(partition: { $0 < 2 ? .left : .right }))
            let cheapest = view.maximumMatching(using: .hungarian(minimizing: view.costFromBase(.value { $0 })))
            let highest = view.maximumMatching(using: .hungarian(maximizing: view.costFromBase(.value { -$0 })))
            for result in [cheapest, highest] {
                #expect(result.partner(of: 0) == 3)
                #expect(result.partner(of: 1) == 2)
            }
        }

        @Test(arguments: [24, 58, 59, 63, 64, 65, 127])
        func aUnitStillBreaksATieBetweenLargeCosts(exponent: Int) throws {
            let large = Float(sign: .plus, exponent: exponent, significand: 1)
            let graph = WeightedGraph<Int, Float> {
                (0, 2, large)
                (0, 3, large)
                (1, 2, -1)
                (1, 3, 0)
            }
            let view = try #require(graph.bipartiteView(partition: { $0 < 2 ? .left : .right }))
            let cheapest = view.maximumMatching(using: .hungarian(minimizing: view.costFromBase(.value { $0 })))
            #expect(cheapest.partner(of: 1) == 2)
        }

        @Test func maximumCardinalityCanRuleOutTheLargestEdge() throws {
            // The edge 0–5 blocks the only partner for 2. Among two-pair matchings,
            // prefer the smaller loss at 0, even when the total would round or overflow.
            let m = Double.greatestFiniteMagnitude
            let graph = WeightedGraph<Int, Double> {
                (1, 0, -1)
                (0, 3, -m)
                (5, 2, -m)
                (0, 5, m)
            }
            let view = try #require(graph.bipartiteView(partition: { $0.isMultiple(of: 2) ? .left : .right }))
            let highest = view.maximumMatching(using: .hungarian(maximizing: view.costFromBase(.value { $0 })))
            #expect(highest.partner(of: 0) == 1)
            #expect(highest.partner(of: 2) == 5)
        }

        @Test func theCheaperPersonCanReplaceTheFirstMatch() throws {
            var graph = KeyedGraph<String, NoValue, Int>()
            for vertex in ["Ada", "Ben", "night"] { graph.addVertex(vertex) }
            graph.addEdge(from: "Ada", to: "night", value: 5)
            graph.addEdge(from: "Ben", to: "night", value: 3)
            let shifts = try #require(BipartiteGraphView(graph))
            let assignment = shifts.maximumMatching(using: .hungarian(minimizing: shifts.costFromBase(.value { $0 })))
            #expect(assignment.partner(of: "night") == "Ben")
            let unsigned = shifts.costFromBase(.value { UInt($0) })
            #expect(shifts.maximumMatching(using: Hungarian(cost: unsigned)).partner(of: "night") == "Ben")
            #expect(shifts.maximumMatching(using: .hungarian(minimizing: unsigned)).partner(of: "night") == "Ben")
            #expect(shifts.maximumMatching(using: .hungarian(maximizing: unsigned)).partner(of: "night") == "Ada")
        }

        @Test func scoresAreComparedWithoutNegatingTheSmallestInteger() throws {
            var graph = KeyedGraph<Int, NoValue, Int>()
            graph.addVertex(0)
            graph.addVertex(1)
            graph.addEdge(from: 0, to: 1, value: Int.min)
            graph.addEdge(from: 0, to: 1, value: Int.max)
            let view = try #require(BipartiteGraphView(graph))
            let scores = view.costFromBase(.value { $0 })
            #expect(view.maximumMatching(using: .hungarian(maximizing: scores)).matchingEdges.map { graph[$0] } == [Int.max])
            #expect(view.maximumMatching(using: .hungarian(minimizing: scores)).matchingEdges.map { graph[$0] } == [Int.min])
        }

        @Test func theCheapestParallelEdgeIsUsed() throws {
            var graph = KeyedGraph<String, NoValue, Int>()
            graph.addVertex("a")
            graph.addVertex("b")
            for cost in [5, 2, 7] { graph.addEdge(from: "a", to: "b", value: cost) }
            let view = try #require(BipartiteGraphView(graph))
            let cheapest = view.maximumMatching(using: .hungarian(minimizing: view.costFromBase(.value { $0 })))
            #expect(cheapest.matchingEdges.map { graph[$0] } == [2])
            let dearest = view.maximumMatching(using: .hungarian(maximizing: view.costFromBase(.value { $0 })))
            #expect(dearest.matchingEdges.map { graph[$0] } == [7])
            let selected = try #require(cheapest.edge(from: "b", to: "a"))
            #expect(cheapest.destination(of: selected) == "a")
            #expect(dearest.source(of: selected) == nil)
            #expect(dearest.destination(of: selected) == nil)
        }

        @Test func partnersCanBeStoredInAMap() throws {
            let shifts = try shifts()
            var partners = DictionaryPropertyMap<String, String?>(defaultValue: nil)
            let size = shifts.maximumMatching(storingPartnersIn: &partners, using: .hungarian(minimizing: shifts.costFromBase(.value { $0 })))
            #expect(size == 3)
            #expect(partners["late"] == "Ada")
            #expect(partners["Cleo"] == "night")
        }

        @Test func exchangesPreservePathOrderAndLeaveTheNextSearchIndependent() throws {
            var graph = KeyedGraph<String, NoValue, Int>()
            for vertex in ["A", "B", "C", "D", "X", "Y", "Z"] { graph.addVertex(vertex) }
            for (person, job, cost) in [
                ("A", "X", 5), ("A", "Y", 8), ("B", "X", 6),
                ("C", "X", 1), ("D", "Y", 2), ("D", "Z", 9),
            ] {
                graph.addEdge(from: person, to: job, value: cost)
            }
            let view = try #require(BipartiteGraphView(graph))
            let cost = view.costFromBase(.value { $0 })
            var paths: [[Int]] = []
            let observed = view.maximumMatching(
                using: .hungarian(minimizing: cost).observing { event in
                    if case .alternatingPathFound(let edges) = event { paths.append(edges.map { graph[$0] }) }
                }
            )
            let plain = view.maximumMatching(using: .hungarian(minimizing: cost))
            #expect(paths == [[5], [6, 5, 8], [1, 6], [9]])
            #expect(observed.matchingEdges.map { graph[$0] } == [8, 1, 9])
            #expect(plain.matchingEdges == observed.matchingEdges)
        }

        @Test func observersSeeEveryAugmentation() throws {
            let shifts = try shifts()
            var lengths: [Int] = []
            _ = shifts.maximumMatching(
                using: .hungarian(minimizing: shifts.costFromBase(.value { $0 })).observing { event in
                    if case .alternatingPathFound(let edges) = event { lengths.append(edges.count) }
                }
            )
            #expect(lengths.count == 3)
            #expect(lengths.allSatisfy { !$0.isMultiple(of: 2) }, "a path exchanges n pairs for n + 1")
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
            /// Covers every set of edges between three and three vertices, with negative costs, ties and edges in both directions.
            @Test func matchesBruteForceOnEverySmallGraph() throws {
                let costs = [4, -2, 7, 1, 0, -5, 3, 3, 6]
                for mask in 0 ..< (1 << 9) {
                    var graph = BipartiteAdjacencyList()
                    let left = (0 ..< 3).map { _ in graph.addVertex(to: .left) }
                    let right = (0 ..< 3).map { _ in graph.addVertex(to: .right) }
                    for cell in 0 ..< 9 where mask & (1 << cell) != 0 {
                        let (person, job) = (left[cell / 3], right[cell % 3])
                        let edge = cell.isMultiple(of: 2) ? graph.addEdge(from: person, to: job) : graph.addEdge(from: job, to: person)
                        if let edge { graph[edge].pairCost = costs[cell] }
                    }

                    // The largest number of pairs, and the least total of `sign × cost` among matchings of that size.
                    func best(from person: Int, taken: Set<Int>, sign: Int) -> (size: Int, total: Int) {
                        guard person < 3 else { return (0, 0) }
                        var options = [best(from: person + 1, taken: taken, sign: sign)]
                        for job in 0 ..< 3 where !taken.contains(job) && mask & (1 << (person * 3 + job)) != 0 {
                            let rest = best(from: person + 1, taken: taken.union([job]), sign: sign)
                            options.append((rest.size + 1, rest.total + sign * costs[person * 3 + job]))
                        }
                        return options.min { ($1.size, $0.total) < ($0.size, $1.total) } ?? (0, 0)
                    }

                    let cost = CostDefinition<BipartiteAdjacencyList, Int>.property(\.pairCost)
                    let cheapest = graph.maximumMatching(using: .hungarian(minimizing: cost))
                    let expectedCheapest = best(from: 0, taken: [], sign: 1)
                    #expect(cheapest.matchingSize == expectedCheapest.size, "\(mask)")
                    #expect(cheapest.matchingEdges.reduce(0) { $0 + graph[$1].pairCost } == expectedCheapest.total, "\(mask)")
                    #expect(Set(cheapest.matchingEdges.flatMap { [graph.source(of: $0), graph.destination(of: $0)] }).count == 2 * cheapest.matchingSize)

                    let dearest = graph.maximumMatching(using: .hungarian(maximizing: cost))
                    let expectedDearest = best(from: 0, taken: [], sign: -1)
                    #expect(dearest.matchingSize == expectedDearest.size, "\(mask)")
                    #expect(dearest.matchingEdges.reduce(0) { $0 + graph[$1].pairCost } == -expectedDearest.total, "\(mask)")
                }
            }
        #endif

        /// Rounding can leave a reduced cost slightly below zero. A chain of near ties would expose a search that loops.
        @Test func floatingPointCostsFinishWithTheBestTotal() throws {
            var graph = KeyedGraph<Int, NoValue, Double>()
            let count = 40
            for vertex in 0 ..< 2 * count { graph.addVertex(vertex) }
            for person in 0 ..< count {
                for job in 0 ..< count {
                    let tenths = (person * 7 + job * 13) % 10
                    graph.addEdge(from: person, to: count + job, value: Double(tenths) / 10 + 0.1)
                }
            }
            let view = try #require(BipartiteGraphView(graph))
            let cost = view.costFromBase(.value { $0 })
            let cheapest = view.maximumMatching(using: .hungarian(minimizing: cost))
            #expect(cheapest.matchingSize == count)
            let flowCost = cheapest.matchingEdges.reduce(0) { $0 + graph[$1] }
            #expect(abs(flowCost - 4) < 1e-9, "every pair can have the lowest cost of 0.1")
        }
    }
#endif
