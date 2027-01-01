import Graphs
import Testing

struct EuclideanDistanceTests {
    @Test func planarDistancesPreserveLargeAndSmallLengths() {
        let distance = DistanceAlgorithm<SIMD2<Double>, Double>.euclidean { $0 }
        for scale: Double in [0x1p600, 0x1p-538, 0x1p-600, .leastNonzeroMagnitude] {
            #expect(distance.calculateDistance([3 * scale, 0], [0, 4 * scale]) == 5 * scale)
        }
    }

    @Test func genericDistancesPreserveLargeAndSmallLengths() {
        let distance = DistanceAlgorithm<SIMD4<Float>, Float>.euclidean { $0 }
        for scale: Float in [0x1p70, 0x1p-80, .leastNonzeroMagnitude] {
            #expect(distance.calculateDistance([0, 0, 0, -4 * scale], [0, 3 * scale, 0, 0]) == 5 * scale)
        }
    }

    @Test func unrepresentableLengthsAndUndefinedDifferences() {
        let distance = DistanceAlgorithm<SIMD2<Double>, Double>.euclidean { $0 }
        let limit = Double.greatestFiniteMagnitude
        #expect(distance.calculateDistance([limit, 0], .zero) == limit)
        #expect(distance.calculateDistance([limit, limit], .zero) == .infinity)
        #expect(distance.calculateDistance([limit, 0], [-limit, 0]) == .infinity)
        #expect(distance.calculateDistance([.infinity, 0], [.infinity, 0]).isNaN)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        private enum Position: VertexProperty { static let defaultValue = SIMD2<Double>.zero }
        private enum Length: EdgeProperty { static let defaultValue = 0.0 }

        @Test func aStarTakesTheShorterRouteWhenSquaringOneStepWouldOverflow() {
            let step: Double = 0x1p600
            var graph = AdjacencyList()
            let start = graph.addVertex { $0[Position.self] = [0, 0] }
            let middle = graph.addVertex { $0[Position.self] = [step, 0] }
            let goal = graph.addVertex { $0[Position.self] = [2 * step, 0] }
            graph.addEdge(from: start, to: goal) { $0[Length.self] = 3 * step }
            graph.addEdge(from: start, to: middle) { $0[Length.self] = step }
            graph.addEdge(from: middle, to: goal) { $0[Length.self] = step }

            let path = graph.shortestPath(
                from: start,
                to: goal,
                using: .aStar(
                    weight: .nonnegative(.property { $0[Length.self] }),
                    heuristic: .euclideanDistance(to: goal, of: { $0[Position.self] })
                )
            )
            #expect(path?.vertices == [start, middle, goal])
        }
    #endif
}
