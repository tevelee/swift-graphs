#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    extension UndirectedGraphView.EdgeDescriptor where Base.EdgeDescriptor == Int {
        fileprivate var incidenceID: Int { 2 * base + (flipped ? 1 : 0) }
    }

    struct OrderedColoringRowTests {
        typealias Input = SinglePassColoringTests.Input

        @Test func orderingAndColoringShareIncomingAndOutgoingRows() {
            let arcs = [(0, 1), (0, 1), (1, 2), (2, 0), (2, 2)]
            func check(_ order: some VertexOrderingAlgorithm<Input>) {
                let reference = Input(arcs)
                reference.repeatable = true
                let vertices = reference.vertexOrder(using: order).orderedVertices
                let expected = vertices.flatMap { reference.outgoingEdges(of: $0) }
                var colors: [Int: Int] = [:]
                for vertex in vertices {
                    let adjacent = arcs.compactMap { a, b in a == vertex ? b : (b == vertex ? a : nil) }
                    let unavailable = Set(adjacent.compactMap { colors[$0] })
                    colors[vertex] = (0 ... unavailable.count).first { !unavailable.contains($0) }
                }
                let graph = Input(arcs)
                var examined: [Int] = []
                let result = graph.coloring(
                    using: .greedy().ordered(using: order).observing(.edgeExamined) { examined.append($0) }
                )
                #expect(result.vertexColors == colors)
                #expect(result.colorCount == 3 && !result.isProper)
                #expect(result.color(for: 3) == 0)
                #expect(graph.listings == 1)
                #expect(graph.rows.sorted() == [0, 1, 2, 3])
                #expect(graph.incomingRows.sorted() == [0, 1, 2, 3])
                #expect(examined == expected && examined.sorted() == Array(arcs.indices))
            }
            check(.largestDegreeFirst())
            check(.smallestLastVertex())
            check(.reverseCuthillMcKee())
            check(.sorted(by: <))
        }

        @Test func sortedOrderExaminesBothOrientationsOfEachSinglePassEdge() {
            let input = Input([(0, 1), (1, 2), (2, 0), (0, 1), (1, 1)])
            var steps: [Int] = []
            let result = input.undirected().coloring(
                using: .greedy().ordered(using: .sorted(by: <)).observing(.edgeExamined) { edge in
                    steps.append(edge.incidenceID)
                }
            )
            #expect(steps == [0, 6, 5, 2, 8, 1, 7, 9, 4, 3])
            #expect(result.colorCount == 3 && !result.isProper)
            #expect(input.listings == 1)
            #expect(input.rows == [0, 1, 2, 3])
            #expect(input.incomingRows == [0, 1, 2, 3])
        }

        @Test func sortedOrderKeepsConflictsWhenOnlyOneOrientationSurvives() {
            let input = Input([(0, 1), (1, 2), (2, 0)])
            let graph = input.undirected().filterEdges { !$0.flipped }
            var edges: [Int] = []
            let result = graph.coloring(
                using: .greedy().ordered(using: .sorted(by: <)).observing(.edgeExamined) { edges.append($0.base) }
            )
            #expect(edges == [0, 1, 2])
            #expect(result.isProper && result.colorCount == 3)
            #expect(input.listings == 1)
            #expect(input.rows == [0, 1, 2, 3])
            #expect(input.incomingRows == [0, 1, 2, 3])
        }

        @Test func repeatedVerticesKeepTheirDegreeAndEveryPosition() {
            let input = Input([(0, 1), (0, 2)])
            input.listing = [2, 0, 3, 1, 0, 2]
            var emitted: [Int] = []
            let order = input.vertexOrder(using: .largestDegreeFirst().observing { emitted.append($0) })
            // Both occurrences of 0 have degree two. The degree-one tie stays stable.
            #expect(order.orderedVertices == [0, 0, 2, 1, 2, 3])
            #expect(emitted == order.orderedVertices)
            #expect(order.vertexPositions == [0: 0, 2: 2, 1: 3, 3: 5])
            #expect(input.listings == 1)
            #expect(input.rows == [2, 0, 3, 1])
            #expect(input.incomingRows == [2, 0, 3, 1])
        }

        @Test func degreeOrderingChecksSymmetryBeforeConsumingTheVertexList() {
            let input = Input([(0, 1)])
            let view = input.undirected().filterEdges { !$0.flipped }
            let order = view.vertexOrder(using: .largestDegreeFirst())
            // The one surviving incidence contributes to both endpoints.
            #expect(order.orderedVertices == [0, 1, 2, 3])
            #expect(input.listings == 1)
        }

        private struct Listed: BidirectionalGraph, VertexListGraph, EdgeListGraph {
            let input: Input
            let indices: Range<Int>
            var vertexCount: Int { input.vertexCount }
            func vertices() -> AnyIterator<Int> { input.vertices() }
            func edges() -> Range<Int> { indices }
            func source(of edge: Int) -> Int? { input.source(of: edge) }
            func destination(of edge: Int) -> Int? { input.destination(of: edge) }
            func outgoingEdges(of vertex: Int) -> [Int] { input.outgoingEdges(of: vertex) }
            func incomingEdges(of vertex: Int) -> [Int] { input.incomingEdges(of: vertex) }
        }

        @Test func orderingUsesBothRowsAfterAnEdgeFilterSplitsAPair() {
            typealias View = FilteredGraphView<UndirectedGraphView<Listed>>
            let arcs = [(0, 1), (1, 2), (2, 0), (1, 1)]
            func check(_ order: some VertexOrderingAlgorithm<View>) {
                for mask in [1, 2, 21, 31, 63, 85, 255] {
                    func view(_ input: Input) -> View {
                        Listed(input: input, indices: arcs.indices).undirected().filterEdges { edge in
                            mask & (1 << edge.incidenceID) != 0
                        }
                    }
                    let reference = Input(arcs)
                    reference.repeatable = true
                    let vertices = view(reference).vertexOrder(using: order).orderedVertices
                    let expected = vertices.flatMap { vertex in
                        view(reference).outgoingEdges(of: vertex).map(\.incidenceID)
                    }
                    #expect(view(Input(arcs)).vertexOrder(using: order).orderedVertices == vertices)
                    let input = Input(arcs)
                    var examined: [Int] = []
                    let result = view(input).coloring(
                        using: .greedy().ordered(using: order).observing(.edgeExamined) { edge in
                            examined.append(edge.incidenceID)
                        }
                    )
                    #expect(examined == expected)
                    #expect(result.isProper == (mask & 192 == 0))
                    for (i, arc) in arcs.prefix(3).enumerated() where mask & (3 << (2 * i)) != 0 {
                        #expect(result.color(for: arc.0) != result.color(for: arc.1))
                    }
                    #expect(input.listings == 1)
                    #expect(input.rows.sorted() == [0, 1, 2, 3])
                    #expect(input.incomingRows.sorted() == [0, 1, 2, 3])
                }
            }
            check(.largestDegreeFirst())
            check(.smallestLastVertex())
            check(.reverseCuthillMcKee())
        }

        @Test func nestedObserversKeepOrderingAndAssignmentEvents() {
            let graph = Input([(0, 1), (1, 2), (2, 0)])
            var removed: [Int] = []
            var assigned: [Int] = []
            let result = graph.coloring(
                using: .sequential(
                    orderUsing: .smallestLastVertex().observing { event in
                        if case .vertexRemoved(let vertex, _) = event { removed.append(vertex) }
                    }
                ).observing { event in
                    if case .colorAssigned(let vertex, _) = event { assigned.append(vertex) }
                }
            )
            #expect(result.colorCount == 3 && result.isProper)
            #expect(removed.count == 4 && assigned == removed.reversed())
            #expect(graph.rows.count == 4 && graph.incomingRows.count == 4)
        }

        private struct Custom: VertexOrderingAlgorithm {
            func vertexOrder(in graph: Input, observation: AlgorithmObservation<Int>?) -> [Int] {
                Array(graph.vertices()).reversed()
            }
        }

        @Test func aCustomOrderKeepsTheOriginalGraphType() {
            let graph = Input([(0, 1), (1, 2)])
            let result = graph.coloring(using: .greedy().ordered(using: Custom()))
            #expect(graph.rows == [1, 3, 0, 2])
            #expect(result.color(for: 1) == 0 && result.colorCount == 2)
        }
    }
#endif
