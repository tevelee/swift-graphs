#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct OrderedColoringRowTests {
        typealias Input = SinglePassColoringTests.Input

        @Test func orderingAndColoringShareIncomingAndOutgoingRows() {
            let arcs = [(0, 1), (0, 1), (1, 2), (2, 0), (2, 2)]
            func check(_ order: some VertexOrderingAlgorithm<Input>) {
                let reference = Input(arcs)
                reference.repeatable = true
                let vertices = reference.orderVertices(using: order).orderedVertices
                let expected = vertices.flatMap { reference.outgoingEdges(of: $0) }
                var colors: [Int: Int] = [:]
                for vertex in vertices {
                    let adjacent = arcs.compactMap { a, b in a == vertex ? b : (b == vertex ? a : nil) }
                    let unavailable = Set(adjacent.compactMap { colors[$0] })
                    colors[vertex] = (0 ... unavailable.count).first { !unavailable.contains($0) }
                }
                let graph = Input(arcs)
                var examined: [Int] = []
                let result = graph.colorGraph(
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
            let result = input.undirected().colorGraph(
                using: .greedy().ordered(using: .sorted(by: <)).observing(.edgeExamined) { edge in
                    steps.append(2 * edge.base + (edge.flipped ? 1 : 0))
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
            let result = graph.colorGraph(
                using: .greedy().ordered(using: .sorted(by: <)).observing(.edgeExamined) { edges.append($0.base) }
            )
            #expect(edges == [0, 1, 2])
            #expect(result.isProper && result.colorCount == 3)
            #expect(input.listings == 1)
            #expect(input.rows == [0, 1, 2, 3])
            #expect(input.incomingRows == [0, 1, 2, 3])
        }

        @Test func nestedObserversKeepOrderingAndAssignmentEvents() {
            let graph = Input([(0, 1), (1, 2), (2, 0)])
            var removed: [Int] = []
            var assigned: [Int] = []
            let result = graph.colorGraph(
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
            func orderVertices(in graph: Input, observation: AlgorithmObservation<Int>?) -> [Int] {
                Array(graph.vertices()).reversed()
            }
        }

        @Test func aCustomOrderKeepsTheOriginalGraphType() {
            let graph = Input([(0, 1), (1, 2)])
            let result = graph.colorGraph(using: .greedy().ordered(using: Custom()))
            #expect(graph.rows == [1, 3, 0, 2])
            #expect(result.color(for: 1) == 0 && result.colorCount == 2)
        }
    }
#endif
