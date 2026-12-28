#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct OutgoingOrderingTests {
        private final class Input: IncidenceGraph, VertexListGraph {
            let listing = [2, 0, 1, 3, 3, 2]
            var arcs = [(3, 0), (1, 1), (0, 0), (1, 2), (1, 3), (2, 3), (2, 2), (1, 2)]
            var listings = 0
            var reads: [Int] = []
            var cancelOnDestination = false

            func vertices() -> [Int] {
                listings += 1
                return listings == 1 ? listing : []
            }

            func outgoingEdges(of vertex: Int) -> [Int] {
                defer { reads.append(vertex) }
                return reads.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].0 == vertex }
            }

            func source(of edge: Int) -> Int? { arcs[edge].0 }

            func destination(of edge: Int) -> Int? {
                if cancelOnDestination { withUnsafeCurrentTask { $0?.cancel() } }
                return arcs[edge].1
            }
        }

        @Test func orderingUsesTheFirstAppearanceOfEachSourceForIncomingTies() {
            let graph = Input()
            // The incoming row at 3 sees 2 before 1, even though (1, 3) precedes (2, 3) in storage.
            #expect(graph.vertexOrder(using: .reverseCuthillMcKee()).orderedVertices == [1, 2, 3, 0])
            #expect(graph.listings == 1)
            #expect(graph.reads == [2, 0, 1, 3])

            let byDegree = Input()
            #expect(byDegree.vertexOrder(using: .largestDegreeFirst()).orderedVertices == [2, 1, 2, 0, 3, 3])
            #expect(byDegree.reads == [2, 0, 1, 3])

            let sorted = Input()
            #expect(sorted.vertexOrder(using: .sorted { _, _ in false }).orderedVertices == sorted.listing)
            #expect(sorted.reads.isEmpty)
        }

        @Test func coloringSharesRowsAndReportsOriginalOutgoingEdges() {
            func check(_ order: some VertexOrderingAlgorithm<Input>) {
                let input = Input()
                var seen: [Int] = []
                var examined: [Int] = []
                let result = input.coloring(
                    using: .greedy().ordered(using: order.observing { _ in }).observing { event in
                        if case .vertexExamined(let vertex) = event { seen.append(vertex) }
                        if case .edgeExamined(let edge) = event { examined.append(edge) }
                    }
                )
                #expect(input.listings == 1)
                #expect(input.reads.sorted() == [0, 1, 2, 3])
                #expect(seen.sorted() == [0, 1, 2, 3])
                #expect(examined == seen.flatMap { vertex in input.arcs.indices.filter { input.arcs[$0].0 == vertex } })
                #expect(!result.isProper)
                for (a, b) in input.arcs where a != b {
                    #expect(result.color(for: a) != result.color(for: b))
                }
            }
            check(.smallestLastVertex())
            check(.reverseCuthillMcKee())
            check(.largestDegreeFirst())
            check(.sorted(by: >))
        }

        @Test func communitiesUseOutgoingRowsWithoutAnEdgeList() {
            let plain = Input()
            plain.arcs = [(2, 0), (0, 2), (3, 1), (1, 3)]
            let result = plain.communities()
            #expect(result.communities == [[2, 0], [1, 3]])
            #expect(result.modularity == 0.5)
            #expect(plain.listings == 1)
            #expect(plain.reads == [2, 0, 1, 3])

            // Split one link across two parallel incidences and give the bridge zero strength.
            let weighted = Input()
            weighted.arcs = [(2, 0), (2, 0), (0, 2), (3, 1), (1, 3), (0, 1)]
            let strengths = [1.0, 2, 1, 2, 2, 0]
            var visited: [Int] = []
            let groups = weighted.communities(
                using: .louvain().ordered(using: .largestDegreeFirst()).weighted(
                    by: .edge { edge in
                        visited.append(edge)
                        return strengths[edge]
                    }
                )
            )
            #expect(groups.communities == result.communities)
            #expect(groups.modularity == result.modularity)
            #expect(visited == [0, 1, 2, 5, 4, 3])
            #expect(weighted.listings == 1)
            #expect(weighted.reads == [2, 0, 1, 3])
        }

        @Test func communityOrderingReusesThePartitionListing() {
            let graph = Input()
            let actual = graph.communities(using: .louvain().ordered(using: .smallestLastVertex()))
            let expected = Input().snapshot().indexingIncomingEdges().communities(using: .louvain().ordered(using: .smallestLastVertex()))
            #expect(actual.communities == expected.communities)
            #expect(graph.listings == 1)
            #expect(graph.reads == [2, 0, 1, 3])
        }

        @Test func sortingForCommunityDetectionCanCancelBeforeReadingEdges() async {
            await Task {
                let input = Input()
                _ = try? input.withTaskCancellation { graph in
                    _ = graph.communities(
                        using: .louvain().ordered(
                            using: .sorted(by: <).observing { _ in
                                withUnsafeCurrentTask { $0?.cancel() }
                            }
                        )
                    )
                }
                #expect(input.listings == 1)
                #expect(input.reads.isEmpty)
            }.value
        }

        @Test func cancelWhileIndexingStopsBeforeTheNextVertex() async {
            await Task {
                let input = Input()
                input.cancelOnDestination = true
                var visited: [Int] = []
                _ = try? input.withTaskCancellation { graph in
                    _ = graph.coloring(
                        using: .sequential(orderUsing: .smallestLastVertex()).observing { event in
                            if case .vertexExamined(let vertex) = event { visited.append(vertex) }
                        }
                    )
                }
                #expect(visited.isEmpty)
                #expect(input.reads == [2])
            }.value
        }
    }
#endif
