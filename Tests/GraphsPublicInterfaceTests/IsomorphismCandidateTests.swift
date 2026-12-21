#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Graphs
    import Testing

    struct IsomorphismCandidateTests {
        @Test func everyThreeVertexCompatibilityRelationFindsTheFirstAllowedPermutation() {
            var graph = AdjacencyList()
            let vertices = (0 ..< 3).map { _ in graph.addVertex() }
            let permutations = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
            for mask in 0 ..< 512 {
                func allowed(_ source: Int, _ target: Int) -> Bool {
                    mask & (1 << (3 * source + target)) != 0
                }
                let expected = permutations.first { image in
                    vertices.indices.allSatisfy { allowed($0, image[$0]) }
                }
                let mapping = graph.findIsomorphism(
                    to: graph,
                    using: .vf2().matchingVertices { left, right in
                        allowed(vertices.firstIndex(of: left)!, vertices.firstIndex(of: right)!)
                    }
                )
                let actual = mapping.map { result in vertices.compactMap { result[$0] } }
                #expect(actual == expected?.map { vertices[$0] }, "compatibility mask \(mask)")
            }
        }

        @Test func backtrackingReopensCandidatesAcrossInterleavedDegreeClasses() {
            var graph = AdjacencyList()
            let vertices = (0 ..< 4).map { _ in graph.addVertex() }
            for index in [0, 2] {
                graph.addEdge(from: vertices[index], to: vertices[index])
            }
            var backtracked: [Int] = []
            let mapping = graph.findIsomorphism(
                to: graph,
                using: .vf2()
                    .matchingVertices { source, target in
                        source != vertices[2] || target == vertices[0]
                    }
                    .observing { event in
                        if case .mappingBacktracked(let pair) = event {
                            backtracked.append(vertices.firstIndex(of: pair.second)!)
                        }
                    }
            )
            #expect(backtracked == [1, 3, 0])
            #expect(vertices.compactMap { mapping?[$0] } == [vertices[2], vertices[1], vertices[0], vertices[3]])
        }
    }
#endif
