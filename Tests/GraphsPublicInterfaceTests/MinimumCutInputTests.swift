#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct MinimumCutInputTests {
        private final class Input: UndirectedIncidenceGraph, VertexListGraph, EdgeListGraph {
            // Two parallel links separate vertex 0 from a more tightly joined pair.
            let links = [(0, 1), (1, 0), (1, 2), (1, 2), (2, 1), (0, 0)]
            var rows: [Int] = []
            var listings = 0

            func vertices() -> Range<Int> { 0 ..< 3 }
            var vertexCount: Int { 3 }
            var edgeCount: Int { links.count }

            func edges() -> [Int] {
                listings += 1
                return listings == 1 ? [6, 2, 4, 10, 0, 8] : []
            }

            func outgoingEdges(of v: Int) -> AnyIterator<Int> {
                let repeated = rows.contains(v)
                rows.append(v)
                let row = (0 ..< 2 * links.count).filter { !repeated && source(of: $0) == v }
                return AnyIterator(row.makeIterator())
            }

            func outDegree(of v: Int) -> Int { (0 ..< 2 * links.count).filter { source(of: $0) == v }.count }
            func edgeIdentity(of edge: Int) -> Int { edge / 2 }
            func source(of edge: Int) -> Int? { edge.isMultiple(of: 2) ? links[edge / 2].0 : links[edge / 2].1 }
            func destination(of edge: Int) -> Int? { source(of: edge ^ 1) }
        }

        @Test func bothIncidencesIdentifyEachCutLinkWithoutReopeningRows() throws {
            let graph = Input()
            let cut = try #require(graph.minimumCut(weight: .uniform(1)))
            #expect(cut.cutWeight == 2)
            #expect(cut.cutEdges == [2, 0])
            #expect((0 ..< 12).filter(cut.isCutEdge) == [0, 1, 2, 3])
            #expect(graph.listings == 1)
            #expect(graph.rows.sorted() == [0, 1, 2])
        }

        @Test func cancellationInTheCostStopsConstructionAndWitnessCollection() async {
            for duringListing in [false, true] {
                await Task {
                    let input = Input()
                    var stopped = false
                    try? input.withTaskCancellation { graph in
                        let result = graph.minimumCut(
                            weight: .init { _, _ in
                                #expect(!stopped)
                                if (input.listings > 0) == duringListing {
                                    stopped = true
                                    withUnsafeCurrentTask { $0?.cancel() }
                                }
                                return 1
                            }
                        )
                        #expect(result == nil)
                    }
                    #expect(stopped)
                    #expect(input.rows.count == (duringListing ? 3 : 1))
                }.value
            }
        }

        @Test func cancelledPhasesDoNotPublishPartialCuts() async {
            var events = 0
            let expected = Input().minimumCut(using: .stoerWagner(weight: .uniform(1)).observing { _ in events += 1 })
            #expect(expected?.cutWeight == 2)
            for stop in 0 ..< events {
                await Task {
                    var calls = 0
                    let input = Input()
                    try? input.withTaskCancellation { graph in
                        let result = graph.minimumCut(
                            using: .stoerWagner(weight: .uniform(1)).observing { _ in
                                calls += 1
                                if calls == stop + 1 { withUnsafeCurrentTask { $0?.cancel() } }
                            }
                        )
                        #expect(result == nil)
                    }
                    #expect(calls == stop + 1)
                    #expect(input.listings == 0)
                }.value
            }
        }
    }
#endif
