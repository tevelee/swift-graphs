#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct SinglePassColoringTests {
        final class Input: BidirectionalGraph, VertexListGraph, EdgeListGraph {
            let arcs: [(Int, Int)]
            var listing = [2, 0, 3, 1]
            var vertexCount: Int { listing.count }
            var listings = 0
            var endpointReads: [Int] = []
            var rows: [Int] = []
            var incomingRows: [Int] = []
            var repeatable = false
            var repeatListing = false

            init(_ arcs: [(Int, Int)]) { self.arcs = arcs }

            func vertices() -> AnyIterator<Int> {
                listings += 1
                return AnyIterator((repeatable || repeatListing || listings == 1 ? listing : []).makeIterator())
            }

            func edges() -> Range<Int> { arcs.indices }

            func outgoingEdges(of vertex: Int) -> [Int] {
                defer { rows.append(vertex) }
                return !repeatable && rows.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].0 == vertex }
            }

            func incomingEdges(of vertex: Int) -> [Int] {
                defer { incomingRows.append(vertex) }
                return !repeatable && incomingRows.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].1 == vertex }
            }

            func source(of edge: Int) -> Int? {
                endpointReads.append(edge)
                return arcs[edge].0
            }

            func destination(of edge: Int) -> Int? {
                endpointReads.append(edge)
                return arcs[edge].1
            }
        }

        @Test func directedTriangleWithLoopAndIsolate() {
            func check(_ algorithm: some ColoringAlgorithm<Input, Int>) {
                let graph = Input([(0, 1), (1, 2), (2, 0), (2, 2)])
                let result = graph.coloring(using: algorithm)
                #expect(!result.isProper)
                #expect(result.colorCount == 3)
                #expect(result.color(for: 3) == 0)
                #expect(Set(result.orderedVertices) == Set(graph.listing))
                #expect(graph.listings == 1)
                #expect(graph.rows == [2, 0, 3, 1])
            }
            check(.greedy())
            check(.dsatur())
            check(.welshPowell())
        }

        @Test func allDirectedGraphsOnThreeVerticesPlusAnIsolate() {
            for mask in 0 ..< 512 {
                let edges = (0 ..< 9).filter { mask & (1 << $0) != 0 }.map { ($0 / 3, $0 % 3) }
                func check(_ algorithm: some ColoringAlgorithm<Input, Int>) {
                    let graph = Input(edges)
                    var colors = IndexedPropertyMap(count: 5, repeating: Int?.some(9))
                    let summary = graph.coloring(storingIn: &colors, using: algorithm)
                    let assigned = (0 ..< 4).compactMap { colors[$0] }
                    let conflicts = edges.filter { $0.0 != $0.1 && colors[$0.0] == colors[$0.1] }
                    #expect(conflicts.isEmpty, "mask \(mask)")
                    #expect(summary.isProper == !edges.contains { $0.0 == $0.1 }, "mask \(mask)")
                    #expect(assigned.count == 4 && Set(assigned) == Set(0 ..< summary.colorCount))
                    #expect(colors[3] == 0 && colors[4] == 9)
                    #expect(graph.listings == 1 && graph.rows.sorted() == [0, 1, 2, 3])
                }
                check(.greedy())
                check(.dsatur().breakingTies(by: >))
                check(.welshPowell())
                check(.greedy().ordered(by: <))
            }
        }

        @Test func observationsKeepParallelEdgesAndRepeatedCandidateVisits() {
            var examined: [Int] = []
            func check(_ algorithm: some ColoringAlgorithm<Input, Int>, _ expected: [Int]) {
                let graph = Input([(0, 1), (0, 1), (1, 2), (2, 0), (2, 2)])
                _ = graph.coloring(using: algorithm)
                #expect(examined == expected)
                #expect(graph.rows == [2, 0, 3, 1])
                examined.removeAll()
            }
            check(.greedy().observing(.edgeExamined) { examined.append($0) }, [3, 4, 0, 1, 2])
            check(.dsatur().observing(.edgeExamined) { examined.append($0) }, [0, 1, 2])
            check(.welshPowell().observing(.edgeExamined) { examined.append($0) }, [0, 1, 2, 2])
        }
    }
#endif
