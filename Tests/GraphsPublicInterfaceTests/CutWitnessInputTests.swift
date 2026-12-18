#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct CutWitnessInputTests {
        private final class Input: UndirectedIncidenceGraph, VertexListGraph {
            let arcs: [(Int, Int)]
            let exposesBothIncidences: Bool
            var vertexCount: Int { 4 }
            var listings = 0
            var rows: [Int] = []

            init(_ arcs: [(Int, Int)], symmetric: Bool = false) {
                self.arcs = arcs
                exposesBothIncidences = symmetric
            }

            func vertices() -> AnyIterator<Int> {
                listings += 1
                return AnyIterator((0 ..< (listings == 1 ? vertexCount : 0)).makeIterator())
            }

            func outgoingEdges(of v: Int) -> AnyIterator<Int> {
                let repeated = rows.contains(v)
                rows.append(v)
                return AnyIterator(arcs.indices.filter { !repeated && arcs[$0].0 == v }.makeIterator())
            }

            func outDegree(of v: Int) -> Int { arcs.filter { $0.0 == v }.count }
            func source(of edge: Int) -> Int? { arcs[edge].0 }
            func destination(of edge: Int) -> Int? { arcs[edge].1 }
            func edgeIdentity(of edge: Int) -> Int { exposesBothIncidences ? edge / 2 : edge }
        }

        @Test func reciprocalArcsPairOnceAndKeepUnmatchedParallelArcs() {
            let graph = Input([(0, 1), (1, 0), (1, 2), (1, 2), (2, 1), (3, 2), (2, 2)])
            var examined: [Int] = []
            let result = graph.articulationPoints(using: .tarjan().observing(.edgeExamined) { examined.append($0) })
            #expect(result.cutVertices == [1, 2])
            #expect(result.bridges == [5, 0])
            #expect(examined == [0, 1, 2, 4, 6, 3, 5, 5, 3])
            #expect(graph.listings == 1)
            #expect(graph.rows.sorted() == [0, 1, 2, 3])
        }

        @Test func reverseBridgeLookupUsesTheIncidenceSeenDuringDFS() {
            let graph = Input([(0, 1), (1, 0), (0, 1), (1, 0), (2, 1), (1, 2)], symmetric: true)
            let result = graph.articulationPoints()
            #expect(result.cutVertices == [1])
            #expect(result.bridges == [5])
            #expect(graph.arcs.indices.filter(result.isBridge) == [4, 5])
            #expect(graph.listings == 1)
            #expect(graph.rows.sorted() == [0, 1, 2, 3])
        }

        @Test func cancellationStopsAtEachEventAndDropsPartialWitnesses() async {
            let arcs = [(0, 1), (1, 0), (1, 2), (2, 1), (1, 3), (3, 1), (3, 3), (3, 3)]
            var events = 0
            let expected = Input(arcs, symmetric: true).articulationPoints(using: .tarjan().observing { _ in events += 1 })
            #expect(expected.cutVertices == [1])
            #expect(expected.bridges.count == 3)
            for stop in 0 ..< events {
                await Task {
                    var calls = 0
                    let result = try? Input(arcs, symmetric: true).withTaskCancellation { graph in
                        let partial = graph.articulationPoints(
                            using: .tarjan().observing { _ in
                                calls += 1
                                if calls == stop + 1 { withUnsafeCurrentTask { $0?.cancel() } }
                            }
                        )
                        #expect(partial.cutVertices.isEmpty && partial.bridges.isEmpty)
                        return partial
                    }
                    #expect(result == nil)
                    #expect(calls == stop + 1)
                }.value
            }
        }
    }
#endif
