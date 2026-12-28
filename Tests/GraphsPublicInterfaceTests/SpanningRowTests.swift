#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct SpanningRowTests {
        // Two parallel links, one loop and a link into an otherwise separate component.
        // Bit zero selects the incidence. Each row is available once.
        private class Roads: VertexListGraph, UndirectedIncidenceGraph, EdgeValuedGraph {
            let links = [(0, 1, 2), (0, 1, 2), (0, 0, -5), (2, 1, -1)]
            var opened: [Int] = []
            var read: [Int] = []
            var paired = true
            var exposesBothIncidences: Bool { paired }
            func vertices() -> [Int] { [1, 2, 0, 1, 3] }
            func edgeIdentity(of edge: Int) -> Int { edge / 2 }
            func source(of edge: Int) -> Int? { edge.isMultiple(of: 2) ? links[edge / 2].0 : links[edge / 2].1 }
            func destination(of edge: Int) -> Int? { source(of: edge ^ 1) }
            func outgoingEdges(of vertex: Int) -> [Int] {
                defer { opened.append(vertex) }
                guard !opened.contains(vertex) else { return [] }
                return (0 ..< 8).filter { source(of: $0) == vertex && (paired || $0 != 7) }
            }
            subscript(edge: Int) -> Int {
                read.append(edge)
                return links[edge / 2].2
            }
        }

        private final class Listed: Roads, EdgeListGraph {
            func edges() -> [Int] { [2, 0, 4, 6] }
        }

        @Test(arguments: [false, true])
        func undirectedRowsKeepTheChosenPair(kruskal: Bool) {
            let roads = Roads()
            var examined: [Int] = []
            func record(_ event: MinimumSpanningTreeEvent<Int, Int, Int>) {
                if case .edgeExamined(let edge) = event { examined.append(edge) }
            }
            let forest =
                kruskal
                ? roads.minimumSpanningForest(using: .kruskal().breakingTies(by: >).observing(record))
                : roads.minimumSpanningForest(using: .boruvka().breakingTies(by: >).observing(record))
            #expect(roads.opened == [1, 2, 0, 3])
            #expect(roads.read == [1, 3, 7, 4])
            #expect(examined.sorted() == [1, 3, 4, 7])
            #expect(forest.vertexCount == 4 && forest.edgeCount == 2 && forest.totalWeight == 1)
            #expect(forest.edge(from: 1, to: 0) == 3)
            #expect(forest.edge(from: 0, to: 1) == 2)
            #expect(forest.edge(from: 2, to: 1) == 6)
            #expect(!forest.contains(edge: 0))
        }

        @Test(arguments: [false, true])
        func aSplitPairMakesEveryIncidenceDirected(kruskal: Bool) {
            let roads = Roads()
            roads.paired = false
            let forest = kruskal ? roads.minimumSpanningForest(weight: .value) : roads.minimumSpanningForest(using: .boruvka())
            #expect(roads.read == [1, 3, 6, 0, 2, 4, 5])
            #expect(forest.edge(from: 2, to: 1) == 6)
            #expect(forest.edge(from: 1, to: 2) == nil)
        }

        @Test(arguments: [false, true])
        func listedRepresentativesDecideTies(kruskal: Bool) {
            let roads = Listed()
            let forest = kruskal ? roads.minimumSpanningForest(using: .kruskal()) : roads.minimumSpanningForest(using: .boruvka())
            #expect(roads.read == roads.edges())
            #expect(forest.edges().sorted() == [2, 6])
        }

        @Test(arguments: [false, true])
        func firstRequestReadsEachRowOnce(kruskal: Bool) {
            let roads = Roads()
            let stream = kruskal ? roads.spanningTreeEdges(using: .kruskal()) : roads.spanningTreeEdges(using: .boruvka())
            #expect(roads.opened.isEmpty)
            #expect(Array(stream) == [7, 1])
            #expect(roads.opened == [1, 2, 0, 3])
        }

        @Test(arguments: [false, true])
        func cancellingAWeightStopsBeforeTheNextRow(kruskal: Bool) async {
            await Task {
                let roads = Roads()
                _ = try? roads.withTaskCancellation { graph in
                    let weight = CostDefinition<CancellableGraphView<Roads>, Int>.edge { edge in
                        withUnsafeCurrentTask { $0?.cancel() }
                        return roads[edge]
                    }
                    let forest = kruskal ? graph.minimumSpanningForest(weight: weight) : graph.minimumSpanningForest(using: .boruvka(weight: weight))
                    #expect(forest.vertexCount == 0)
                }
                #expect(Task.isCancelled && roads.opened == [1] && roads.read == [1])
            }.value
        }
    }
#endif
