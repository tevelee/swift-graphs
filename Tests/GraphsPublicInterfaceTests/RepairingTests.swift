#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing
    @Test func repairingSearchDefersClosedVerticesAndResumes() throws {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 5)
            (0, 2, 1)
            (2, 1, 1)
            (1, 3, 9)
        }
        let h = Heuristic<WeightedGraph<Int, UInt>, UInt> { v, _ in v == 2 ? 1 : 0 }
        var visits = [Int]()
        let iterator = graph.pathSolutions(from: 0, to: 3, using: .araStar(weight: .value, heuristic: h, initialInflation: 5)).observing(.vertexExamined) {
            visits.append($0)
        }
        .makeIterator()
        #expect(visits.isEmpty)
        let first = try #require(iterator.next())
        #expect(first.cost == 14 && !first.isOptimal)
        #expect(visits == [0, 1, 2])
        let last = try #require(iterator.next())
        #expect(last.cost == 11 && last.isOptimal)
        #expect(last.path.vertices == [0, 2, 1, 3])
        #expect(visits == [0, 1, 2, 1])
        #expect(iterator.next() == nil)
        #expect(graph.pathSolutions(from: 0, to: 3, using: .anytimeAStar(weight: .value, heuristic: h, initialInflation: 5)).map(\.cost) == [UInt(11)])
    }
#endif
