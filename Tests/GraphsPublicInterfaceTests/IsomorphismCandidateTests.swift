#if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
    import Graphs
    import Testing

    struct IsomorphismCandidateTests {
        @Test func aLargeClassCanExhaustItsCandidates() {
            let count = 24_000
            let edges: [(Int, Int)] = []
            let graph = InlineGraph(vertices: 0 ..< count, edges: edges)
            // Reverse matches force the search into refinement with nearly 48,000 vertices in one class.
            // Vertex 17 has no compatible target.
            let found = graph.isIsomorphic(
                to: graph,
                using: .vf2().matchingVertices { left, right in
                    left < 17 && right == count - left - 1
                }
            )
            #expect(!found)
        }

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

        /// Undirected cycles of the given sizes. `stride` decides where each cycle's vertices appear in the vertex list.
        private func cycles(_ sizes: [Int], stride: Int) -> InlineGraph<Int, SimpleEdge<Int>> {
            let count = sizes.reduce(0, +)
            var edges: [SimpleEdge<Int>] = []
            var start = 0
            for size in sizes {
                for offset in 0 ..< size {
                    let source = (start + offset) * stride % count
                    let target = (start + (offset + 1) % size) * stride % count
                    edges.append(SimpleEdge(source: source, destination: target))
                    edges.append(SimpleEdge(source: target, destination: source))
                }
                start += size
            }
            var graph = InlineGraph<Int, SimpleEdge<Int>>()
            for vertex in 0 ..< count { graph.addVertex(vertex) }
            for edge in edges { graph.addEdge(edge) }
            return graph
        }

        @Test func aShuffledCycleNeedsFewAttempts() {
            let size = 17
            var attempts = 0
            let mapping = cycles([size], stride: 7).findIsomorphism(
                to: cycles([size], stride: 5),
                using: .vf2().matchingVertices { _, _ in
                    attempts += 1
                    return true
                }
            )
            #expect(mapping != nil)
            #expect(attempts <= 40 * size)
        }

        @Test func aDifferentShapeWithTheSameDegreesIsRejectedEarly() {
            var attempts = 0
            let strategy = VF2<InlineGraph<Int, SimpleEdge<Int>>>().matchingVertices { _, _ in
                attempts += 1
                return true
            }
            #expect(cycles([5, 12], stride: 5).findIsomorphism(to: cycles([8, 9], stride: 3), using: strategy) == nil)
            #expect(attempts <= 40 * 17)
        }

        @Test(arguments: [[11], [3, 8], [3, 3, 5], [4, 7], [1, 1, 9]], [2, 3, 4, 5])
        func observedAndUnobservedSearchesFindTheSameMapping(sizes: [Int], stride: Int) {
            let first = cycles(sizes, stride: 7)
            for other in [sizes, sizes.reversed(), [5, 6]] {
                let second = cycles(other, stride: stride)
                var attempts = 0
                let observed = first.findIsomorphism(
                    to: second,
                    using: .vf2().observing { event in
                        if case .mappingTried = event { attempts += 1 }
                    }
                )
                #expect(first.findIsomorphism(to: second) == observed, "\(other) after \(attempts) attempts")
            }
        }
    }
#endif
