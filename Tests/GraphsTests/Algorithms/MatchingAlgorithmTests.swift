#if !GRAPHS_USES_TRAITS || (GRAPHS_OPTIMIZATION && GRAPHS_BIPARTITE_GRAPH)
    import Testing
    @testable import Graphs

    struct MatchingAlgorithmTests {

        @Test func reversedEligibilityEdgesPreserveTheirDescriptorsAndEventEndpoints() throws {
            var graph = BipartiteAdjacencyList()
            let left = graph.addVertex(to: .left)
            let right = graph.addVertex(to: .right)
            let edge = graph.addEdge(from: right, to: left)
            let expected = try #require(edge)
            typealias Solver = HopcroftKarp<BipartiteAdjacencyList>
            var updates: [Solver.MatchingUpdate] = []
            let result = graph.maximumMatching(using: Solver().observing(Solver.EventCases.matchingUpdated) { updates.append($0) })
            #expect(result.matchingEdges == [expected])
            #expect(result.partner(of: left) == right && result.partner(of: right) == left)
            #expect(updates.count == 1 && updates.first?.source == right && updates.first?.destination == left)
        }

        // Try leaving each left vertex unmatched or assigning any free eligible right
        // vertex. This uses only the input mask, independent of graph storage and BFS.
        private func optimum(_ mask: Int, left: Int, right: Int) -> Int {
            func search(_ row: Int, used: Int) -> Int {
                guard row < left else { return 0 }
                var best = search(row + 1, used: used)
                for column in 0 ..< right {
                    let bit = 1 << column
                    if used & bit == 0, mask & (bit << (row * right)) != 0 {
                        best = max(best, 1 + search(row + 1, used: used | bit))
                    }
                }
                return best
            }
            return search(0, used: 0)
        }

        private typealias Vertex = BipartiteAdjacencyList.VertexDescriptor
        private typealias Edge = BipartiteAdjacencyList.EdgeDescriptor

        private func validate(
            _ result: MatchingResult<Vertex, Edge>,
            size: Int,
            left: Set<Vertex>,
            right: Set<Vertex>,
            endpoints: [Edge: (Vertex, Vertex)]
        ) -> String? {
            guard result.matchingSize == size, result.matchingEdges.count == size else { return "wrong cardinality, expected \(size)" }
            var partners: [Vertex: Vertex] = [:]
            for edge in result.matchingEdges {
                guard let (u, v) = endpoints[edge] else { return "unknown edge" }
                guard partners[u] == nil, partners[v] == nil else { return "reused vertex" }
                partners[u] = v
                partners[v] = u
            }

            let matched = Set(partners.keys)
            let vertices = left.union(right)
            guard result.matchedVertices == matched, result.unmatchedVertices == vertices.subtracting(matched),
                result.matchedLeftVertices == left.intersection(matched), result.matchedRightVertices == right.intersection(matched),
                result.unmatchedLeftVertices == left.subtracting(matched), result.unmatchedRightVertices == right.subtracting(matched)
            else { return "incorrect partition membership" }

            for v in vertices {
                guard result.partner(of: v) == partners[v], result.isMatched(v) == matched.contains(v),
                    result.isUnmatched(v) == (partners[v] == nil)
                else { return "inconsistent partner or status" }
            }
            return nil
        }

        @Test(arguments: 0 ... 3, 0 ... 3)
        func maximumMatchingOnSmallPartitions(leftCount: Int, rightCount: Int) {
            for mask in 0 ..< (1 << (leftCount * rightCount)) {
                let size = optimum(mask, left: leftCount, right: rightCount)
                for mixed in [false, true] {
                    var graph = BipartiteAdjacencyList()
                    let left = (0 ..< leftCount).map { _ in graph.addVertex(to: .left) }
                    let right = (0 ..< rightCount).map { _ in graph.addVertex(to: .right) }
                    var endpoints: [Edge: (Vertex, Vertex)] = [:]
                    for i in left.indices {
                        for j in right.indices where mask & (1 << (i * rightCount + j)) != 0 {
                            let u = left[i]
                            let v = right[j]
                            let reversed = mixed && (i + j).isMultiple(of: 2)
                            guard let edge = graph.addEdge(from: reversed ? v : u, to: reversed ? u : v) else {
                                Issue.record("Rejected eligible pair (\(i), \(j))")
                                return
                            }
                            endpoints[edge] = (u, v)
                        }
                    }
                    let results = [graph.maximumMatching(), graph.maximumMatching(using: .hopcroftKarp())]
                    for (index, result) in results.enumerated() {
                        if let failure = validate(result, size: size, left: Set(left), right: Set(right), endpoints: endpoints) {
                            let strategy = index == 0 ? "default" : "Hopcroft-Karp"
                            Issue.record("\(strategy), mask \(mask), mixed \(mixed): \(failure)")
                            return
                        }
                    }
                }
            }
        }

        // MARK: - Observation Support

        /// Exercises all six Hopcroft-Karp events through an ordered observation chain.
        ///
        /// Graph: bipartite graph L1−R1, L2−R2 (perfect matching of size 2).
        /// - `iterationStarted` fires at the start of each BFS phase.
        /// - `vertexExamined` fires for each vertex examined during BFS/DFS.
        /// - `edgeExamined` fires for each edge examined.
        /// - `augmentingPathFound` fires when an augmenting path is found.
        /// - `matchingAugmentationStarted` fires when matching augmentation begins.
        /// - `matchingUpdated` fires for each left−right vertex pair added to the matching.
        @Test func composedObservationsReceiveAllEvents() {
            var graph = BipartiteAdjacencyList()
            let left1 = graph.addVertex(to: .left)
            let left2 = graph.addVertex(to: .left)
            let right1 = graph.addVertex(to: .right)
            let right2 = graph.addVertex(to: .right)
            graph.addEdge(from: left1, to: right1)
            graph.addEdge(from: left2, to: right2)

            var first: [String] = []
            var second: [String] = []

            typealias Cases = HopcroftKarp<BipartiteAdjacencyList>.EventCases
            let algorithm = HopcroftKarp<BipartiteAdjacencyList>()
                .observing(Cases.iterationStarted) { _ in first.append("iterationStarted") }
                .observing(Cases.vertexExamined) { _ in first.append("vertexExamined") }
                .observing(Cases.edgeExamined) { _ in first.append("edgeExamined") }
                .observing(Cases.augmentingPathFound) { _ in first.append("augmentingPathFound") }
                .observing(Cases.matchingAugmentationStarted) { _ in first.append("matchingAugmentationStarted") }
                .observing(Cases.matchingUpdated) { _ in first.append("matchingUpdated") }
                .observing(Cases.iterationStarted) { _ in second.append("iterationStarted") }
                .observing(Cases.vertexExamined) { _ in second.append("vertexExamined") }
                .observing(Cases.edgeExamined) { _ in second.append("edgeExamined") }
                .observing(Cases.augmentingPathFound) { _ in second.append("augmentingPathFound") }
                .observing(Cases.matchingAugmentationStarted) { _ in second.append("matchingAugmentationStarted") }
                .observing(Cases.matchingUpdated) { _ in second.append("matchingUpdated") }

            _ = graph.maximumMatching(using: algorithm)

            #expect(Set(first).count == 6)
            #expect(first == second)
        }
    }
#endif
