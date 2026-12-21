#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct SmallestLastRowTests {
        typealias Input = SinglePassColoringTests.Input

        @Test func removingAnEndpointMakesItsPartnerTheNextMinimum() {
            let graph = Input([(2, 1), (0, 3)])
            var vertices: [Int] = []
            var degrees: [Int] = []
            var updated: [Int] = []
            let result = graph.orderVertices(
                using: .smallestLastVertex().observing { event in
                    switch event {
                        case .vertexRemoved(let vertex, let degree):
                            vertices.append(vertex)
                            degrees.append(degree)
                        case .degreeUpdated(let vertex, _, _):
                            updated.append(vertex)
                        default: break
                    }
                }
            )
            #expect(vertices == [2, 1, 0, 3])
            #expect(degrees == [1, 0, 1, 0])
            #expect(updated == [1, 3])
            #expect(result.orderedVertices == [3, 0, 1, 2])
            #expect(graph.listings == 1)
            #expect(graph.incomingRows.sorted() == [0, 1, 2, 3])
            #expect(graph.rows.sorted() == [0, 1, 2, 3])
        }

        @Test func pathStopsAfterTheLastLiveIncidence() {
            // The input lists vertices in path order. Each removal leaves
            // only the next vertex to update, even with parallel edges.
            let graph = Input([(2, 0), (2, 0), (0, 3), (0, 3), (3, 1), (3, 1)])
            let order = graph.orderVertices(using: .smallestLastVertex())
            #expect(order.orderedVertices == [1, 3, 0, 2])
            #expect(graph.endpointReads.sorted() == Array(graph.arcs.indices))
        }

        @Test func degreesMatchTheRemainingDirectedMultigraph() {
            for mask in 0 ..< 512 {
                var edges: [(Int, Int)] = []
                for bit in 0 ..< 9 where mask & (1 << bit) != 0 {
                    edges.append((bit / 3, bit % 3))
                    if bit % 3 == 1 { edges.append((bit / 3, bit % 3)) }
                }
                let graph = Input(edges)
                let labels = [2, 0, 3, 1]
                var remaining = labels
                var removed: [Int] = []
                let result = graph.orderVertices(
                    using: .smallestLastVertex().observing { event in
                        guard case .vertexRemoved(let vertex, let degree) = event else { return }
                        // Recount the two endpoints independently. A loop contributes twice.
                        var counts: [Int: Int] = [:]
                        for (a, b) in edges where remaining.contains(a) && remaining.contains(b) {
                            counts[a, default: 0] += 1
                            counts[b, default: 0] += 1
                        }
                        let minimum = remaining.min { counts[$0, default: 0] < counts[$1, default: 0] }
                        #expect(vertex == minimum && degree == counts[vertex, default: 0], "mask \(mask)")
                        remaining.removeAll { $0 == vertex }
                        removed.append(vertex)
                    }
                )
                #expect(remaining.isEmpty && result.orderedVertices == removed.reversed())

                // Stored rows can go straight to the removal loop. They must
                // break degree ties in the same order as the single-pass input.
                var stored = WeightedGraph<Int, Int>()
                for vertex in labels { stored[vertex] = () }
                for (u, v) in edges { stored.addEdge(from: u, to: v, value: 1) }
                let direct = stored.orderVertices(using: .smallestLastVertex())
                #expect(direct.orderedVertices == result.orderedVertices, "mask \(mask)")
            }
        }
    }
#endif
