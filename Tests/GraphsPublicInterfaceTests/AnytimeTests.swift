#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    @Test func anytimeResumesAndCertifies() throws {
        let graph = WeightedGraph<Int, UInt> {
            (0, 3, 12)
            (0, 1, 1)
            (1, 3, 4)
            (1, 2, 0)
            (2, 1, 0)
        }
        let h = Heuristic<WeightedGraph<Int, UInt>, UInt> { vertex, _ in vertex == 3 ? 0 : 4 }
        var expanded = [Int]()
        let results = graph.pathSolutions(from: 0, to: 3, using: .anytimeAStar(weight: .value, heuristic: h, initialInflation: 4)).observing(.vertexExamined) {
            expanded.append($0)
        }
        let iterator = results.makeIterator()
        #expect(expanded.isEmpty)
        let first = try #require(iterator.next())
        #expect(!first.isOptimal && first.cost == 12 && first.bound == 4)
        #expect(first.path.vertices == [0, 3])
        #expect(!expanded.contains(1))
        let final = try #require(iterator.next())
        #expect(final.cost == 5 && final.isOptimal && final.bound == 1)
        #expect(final.path.vertices == [0, 1, 3])
        #expect(expanded.filter { $0 == 0 }.count == 1)
        #expect(iterator.next() == nil)
        #expect(results.map(\.cost) == [12, 5])
        #expect(Array(graph.pathSolutions(from: 3, to: 0, using: .anytimeAStar(weight: .value, heuristic: .uniform(0)))).isEmpty)
        #expect(graph.pathSolutions(from: 0, to: 0, using: .anytimeAStar(weight: .value, heuristic: .uniform(0))).map(\.cost) == [UInt(0)])
    }

    @Test func anytimeCertifiesUnchangedIncumbentAndAvoidsOverflow() {
        let graph = WeightedGraph<Int, UInt8> {
            (0, 1, 1)
            (1, 2, 254)
            (0, 2, 250)
            (2, 3, 8)
        }
        let h = Heuristic<WeightedGraph<Int, UInt8>, UInt8> { v, _ in v == 1 ? 180 : 0 }
        let results = Array(graph.pathSolutions(from: 0, to: 2, using: .anytimeAStar(weight: .value, heuristic: h, initialInflation: 3)))
        #expect(results.map(\.isOptimal) == [false, true])
        #expect(results.allSatisfy { $0.cost == 250 })
        #expect(Array(graph.pathSolutions(from: 0, to: 3, using: .anytimeAStar(weight: .value, heuristic: .uniform(0)))).isEmpty)
    }
    @Test func routeObserversComposeOnDemand() {
        let graph = WeightedGraph<Int, UInt> { (0, 1, 1) }
        let anytime: AnytimeAStar<WeightedGraph<Int, UInt>, UInt> = .anytimeAStar(weight: .value, heuristic: .uniform(0))
        let pareto: MultiObjectiveDijkstra<WeightedGraph<Int, UInt>, UInt> = .multiObjectiveDijkstra(minimizing: .value, .value)
        var calls = [String]()
        let solutions = graph.pathSolutions(from: 0, to: 1, using: anytime.observing(.vertexExamined) { calls.append("inner \($0)") })
            .observing(.vertexExamined) { calls.append("outer \($0)") }
        let paths = graph.paretoPaths(from: 0, to: 1, using: pareto.observing(.vertexExamined) { calls.append("inner \($0)") })
            .observing(.vertexExamined) { calls.append("outer \($0)") }
        #expect(calls.isEmpty)
        _ = solutions.makeIterator().next()
        #expect(Array(calls.prefix(2)) == ["inner 0", "outer 0"])
        calls.removeAll()
        _ = paths.makeIterator().next()
        #expect(Array(calls.prefix(2)) == ["inner 0", "outer 0"])
    }
#endif
