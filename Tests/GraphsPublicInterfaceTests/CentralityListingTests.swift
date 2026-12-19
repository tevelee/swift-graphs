#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct CentralityListingTests {
        typealias Input = EigenvectorRowTests.Input

        // This graph offers each row once. Its loop, parallel links and isolate
        // must survive even when a caller supplies a repeated vertex descriptor.
        private func check(_ scores: (Input) throws -> [Int: Double]) rethrows {
            let reference = Input()
            let repeated = Input()
            repeated.order = [2, 3, 2, 0, 1, 0]
            let expected = try scores(reference)
            let actual = try scores(repeated)
            #expect(expected.count == reference.order.count)
            #expect(actual == expected)
            #expect(repeated.listings == 1)
            #expect(repeated.incoming == reference.incoming)
            #expect(repeated.outgoing == reference.outgoing)
        }

        @Test func degreeUsesEachRowOnce() {
            check { $0.centrality(using: .degree()).values }
        }

        @Test func distanceRowsUseOneSourceAndTargetPerVertex() {
            check { $0.centrality(using: .harmonic()).values }
            check { $0.centrality(using: .closeness(using: .bfs())).values }
        }

        @Test func closenessKeepsDistinctPositions() {
            check { $0.centrality(using: .closeness()).values }
        }

        @Test func betweennessKeepsParallelPredecessors() {
            check { $0.centrality(using: .betweenness()).values }
        }

        @Test func predecessorSearchUsesEachSourceOnce() {
            check { $0.centrality(using: .betweenness(using: .bfs().recordingAllPredecessors())).values }
        }

        @Test func eigenvectorKeepsBothIncomingRowsAndStrengths() {
            check { $0.centrality(using: .eigenvector(maxIterations: 3)).values }
            check { $0.centrality(using: .eigenvector(maxIterations: 3).weighted(by: .uniform(1))).values }
        }

        @Test func pageRankKeepsProbabilityMass() {
            check { $0.centrality(using: .pageRank(maxIterations: 0)).values }
            check { $0.centrality(using: .pageRank(maxIterations: 3).observing { _ in }).values }
        }

        @Test func personalizationUsesOneWeightPerVertex() throws {
            var weights = DictionaryPropertyMap<Int, Double>(defaultValue: 1)
            weights[2] = 4
            try check { try $0.centrality(using: .pageRank(personalization: weights).weighted(by: .uniform(1))).values }
        }

        private final class Vertex: Hashable {
            let id: Int
            var onHash: (() -> Void)?

            init(_ id: Int) { self.id = id }
            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                onHash?()
                hasher.combine(id)
            }
        }

        @Test func cancelledIndexingStopsBeforeTheNextVertex() async {
            await Task {
                let vertices = (0 ..< 128).map(Vertex.init)
                var lateHashes = 0
                var rows = 0
                var events = 0
                vertices[64].onHash = { withUnsafeCurrentTask { $0?.cancel() } }
                for vertex in vertices.dropFirst(65) {
                    vertex.onHash = { lateHashes += 1 }
                }
                let graph = LazyIncidenceGraph { (_: Vertex) -> [Vertex] in
                    rows += 1
                    return []
                }.withVertices(vertices)
                let result = try? graph.withTaskCancellation { view in
                    view.centrality(using: .pageRank().observing { _ in events += 1 })
                }
                #expect(result == nil)
                #expect(lateHashes == 0)
                #expect(rows == 0 && events == 0)
            }.value
        }
    }
#endif
