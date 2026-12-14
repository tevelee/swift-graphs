#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    @Test func paretoRetainsDistinctLabelsThroughMerges() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (0, 1, 2)
            (0, 1, 2)
            (0, 1, 3)
            (1, 1, 0)
            (1, 2, 4)
            (0, 2, 9)
        }
        let fare = CostDefinition<WeightedGraph<Int, UInt>, UInt>.edge { edge in
            let rates: [UInt: UInt] = [1: 5, 2: 2, 3: 3, 4: 1, 9: 1]
            return rates[graph[edge]] ?? 0
        }
        let paths = graph.paretoPaths(from: 0, to: 2, using: .multiObjectiveDijkstra(minimizing: .value, fare))
        var events = [Int]()
        let iterator = paths.observing(.vertexExamined) { events.append($0) }.makeIterator()
        #expect(events.isEmpty)
        #expect(iterator.next()?.costs == [5, 6])
        #expect(events.filter { $0 == 2 }.count == 1)
        #expect(iterator.next()?.costs == [6, 3])
        #expect(iterator.next()?.path.vertices == [0, 2])
        #expect(iterator.next() == nil)
        #expect(paths.map(\.costs) == [[5, 6], [6, 3], [9, 1]])
        #expect(
            graph.paretoPaths(from: 0, to: 0, using: .multiObjectiveDijkstra(minimizing: .value, fare, .value)).map(\.costs) == [
                Array(repeating: UInt.zero, count: 3)
            ]
        )
        #expect(Array(graph.paretoPaths(from: 2, to: 0, using: .multiObjectiveDijkstra(minimizing: .value, fare))).isEmpty)
    }

    @Test func paretoSkipsUnrepresentableCosts() {
        let graph = WeightedGraph<Int, UInt8> {
            (0, 1, 255)
            (1, 2, 1)
        }
        let paths = graph.paretoPaths(from: 0, to: 2, using: .multiObjectiveDijkstra(minimizing: .value, .value))
        #expect(Array(paths).isEmpty)
    }
#endif
