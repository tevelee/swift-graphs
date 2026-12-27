#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct DistanceScoreCancellationTests {
        private final class Vertex: Hashable {
            var onHash: (() -> Void)?

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                hasher.combine(ObjectIdentifier(self))
                onHash?()
            }
        }

        private typealias Network = WeightedGraph<Vertex, Double>

        // Arm the descriptors only after the strategy has written a complete row.
        private struct Rows: ShortestDistancesAlgorithm {
            typealias Graph = CancellableGraphView<Network>
            typealias Distance = Double
            typealias Event = Never
            let vertices: [Vertex]
            let distance: Double
            let ready: () -> Void

            func shortestDistances<Map: MutablePropertyMap<Vertex, Double?>>(
                from source: Vertex,
                in graph: Graph,
                storingIn row: inout Map,
                observation: AlgorithmObservation<Never>?
            ) -> Bool {
                for vertex in vertices { row[vertex] = vertex === source ? 0 : distance }
                ready()
                return true
            }
        }

        enum Measure: CaseIterable, Sendable {
            case closeness, harmonic, overflowingSum
        }

        @Test(arguments: Measure.allCases, [0, 1, 3])
        func cancellationDuringASavedLookupStopsScoring(_ measure: Measure, at index: Int) async {
            await Task {
                let vertices = (0 ... 3).map { _ in Vertex() }
                let graph = Network(vertices: vertices, edges: [])
                let distance = measure == .overflowingSum ? Double.greatestFiniteMagnitude : 1
                let result = try? graph.withTaskCancellation { view in
                    let strategy = Rows(vertices: vertices, distance: distance) {
                        for (position, vertex) in vertices.enumerated() {
                            vertex.onHash = {
                                #expect(!Task.isCancelled)
                                if position == index { withUnsafeCurrentTask { $0?.cancel() } }
                            }
                        }
                    }
                    let scores =
                        measure == .harmonic
                        ? view.centrality(using: .harmonic(using: strategy))
                        : view.centrality(using: .closeness(using: strategy))
                    #expect(!scores.isComplete && scores.values.isEmpty)
                    return scores
                }
                #expect(result == nil)
                #expect(Task.isCancelled)
            }.value
        }
    }
#endif
