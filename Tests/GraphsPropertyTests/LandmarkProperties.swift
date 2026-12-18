#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    struct LandmarkProperties {
        @Test func selectionAndBoundsMatchBoundedWalks() {
            everyGraph(SmallGraphs.simple + SmallGraphs.weighted + SmallGraphs.multi, "landmark selection") { spec in
                let order = Array(spec.vertices.reversed())
                let built = Built(spec, insertion: order)
                let distances = spec.vertices.map { spec.distances(from: $0) }
                var expected: [Int] = []

                // Recompute every score from all prior landmarks. The first maximum wins.
                func score(_ vertex: Int) -> Int {
                    expected.map { min(distances[vertex][$0] ?? .max, distances[$0][vertex] ?? .max) }.min() ?? .max
                }
                while let next = order.filter({ !expected.contains($0) }).max(by: { score($0) < score($1) }) {
                    expected.append(next)
                }

                for count in [2, spec.vertexCount + 1] {
                    let index = built.graph.landmarks(count: count, weight: .nonnegative(built.weight))
                    let actual = index.landmarks.map { built.vertexIDs[$0]! }
                    if !actual.elementsEqual(expected.prefix(count)) { return "selected \(actual), expected \(expected.prefix(count))" }
                    for goal in spec.vertices {
                        let heuristic = index.heuristic(to: built.vertices[goal])
                        let bounds = built.vertices.map { heuristic.estimatedCost($0, built.graph) }
                        for source in spec.vertices {
                            if let exact = distances[source][goal], bounds[source] > Double(exact) {
                                return "overestimate from \(source) to \(goal) with \(actual)"
                            }
                        }
                        for edge in spec.arcs where bounds[edge.source] > Double(edge.weight) + bounds[edge.target] {
                            return "inconsistent estimate on \(edge) toward \(goal) with \(actual)"
                        }
                    }
                }
                return nil
            }
        }
    }
#endif
