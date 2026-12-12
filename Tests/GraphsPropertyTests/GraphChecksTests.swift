import GraphChecks
import Testing

@Suite struct GraphChecksTests {
    @Test func validatesOriginalEdgesAndAcceptsTiedRoutes() throws {
        let graph = GraphSpec(
            vertexCount: 4,
            arcs: [
                Arc(source: 0, target: 1, weight: 9),
                Arc(source: 0, target: 1, weight: 1),
                Arc(source: 1, target: 2, weight: 1),
                Arc(source: 0, target: 2, weight: 2),
            ]
        )
        func route(_ edges: [Int]) -> Route {
            Route(source: 0, destination: 2, vertices: edges.count == 1 ? [0, 2] : [0, 1, 2], edges: edges)
        }
        let costs = graph.distances(from: 0)
        #expect(costs == [0, 1, 2, nil])
        for edges in [[3], [1, 2]] {
            try graph.validateShortestPath(route(edges), from: 0, to: 2, optimum: 2)
        }
        try graph.validateShortestPath(nil, from: 0, to: 3, optimum: nil)
        for edges in [[0, 2], [2, 1], [1, -1], [1, 4], []] {
            #expect(throws: PathIssue.self) {
                try graph.validateShortestPath(route(edges), from: 0, to: 2, optimum: 2)
            }
        }
        #expect(throws: PathIssue.self) { try graph.validateShortestPath(nil, from: 0, to: 2, optimum: 2) }
        #expect(throws: PathIssue.self) { try graph.validateShortestPath(route([3]), from: 0, to: 2, optimum: nil) }
    }

    @Test func detectsOnlyReachableNegativeCycles() {
        let graph = GraphSpec(
            vertexCount: 3,
            arcs: [
                Arc(source: 0, target: 1, weight: -1),
                Arc(source: 2, target: 2, weight: -1),
            ]
        )
        let result = graph.boundedWalks(from: 0) { Double($0.weight) }
        #expect(result.cost == [0, -1, nil])
        #expect(!result.negativeCycle)
        #expect(graph.boundedWalks(from: 2) { $0.weight }.negativeCycle)
    }

    @Test func distinguishesWeightsFromCapacities() {
        let graph = GraphSpec(
            vertexCount: 2,
            arcs: [
                Arc(source: 1, target: 0, weight: 5, capacity: 100),
                Arc(source: 0, target: 1, weight: 6, capacity: 2),
            ]
        )
        #expect(graph.minimumCutWeight { Double($0.weight) } == 11)
        #expect(graph.minimumCutCapacity(from: 0, to: 1) { $0.capacity } == 2)
    }

    @Test func referencesPreserveMultiplicityAndDirection() {
        let graph = GraphSpec(
            vertexCount: 4,
            arcs: [
                Arc(source: 0, target: 1, weight: 1),
                Arc(source: 1, target: 0, weight: 1),
                Arc(source: 1, target: 2, weight: 2),
                Arc(source: 2, target: 2, weight: 0),
            ]
        )
        #expect(graph.bridges == [2])
        #expect(graph.weakComponents == [[0, 1, 2], [3]])
        #expect(graph.strongComponents == [[0, 1], [2], [3]])
        #expect(graph.maximalCliques == [[0, 1], [1, 2], [3]])
        #expect(graph.looplessRoutes(from: 0, to: 0) == [[0, 1]])
        #expect(graph.minimumForestWeight == 3)
        #expect(graph.globalMinimumCut == 0)
    }
}
