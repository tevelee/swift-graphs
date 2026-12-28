#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Testing

    @testable import Graphs

    struct ProductRowTests {
        private typealias Factor = KeyedGraph<Int, NoValue, NoValue>
        private typealias Tensor = TensorProductGraph<Factor, Factor>
        private typealias Strong = StrongProductGraph<Factor, Factor>

        private func star() -> Factor {
            var graph = Factor()
            graph.addVertex(0)
            for vertex in 1 ... 3 {
                graph.addVertex(vertex)
                graph.addEdge(from: 0, to: vertex, value: NoValue())
                graph.addEdge(from: vertex, to: 0, value: NoValue())
            }
            return graph
        }

        private final class ListedOnce: BidirectionalGraph, VertexListGraph, EdgeListGraph {
            private(set) var listings = 0

            func vertices() -> [Int] {
                listings += 1
                return listings == 1 ? [0, 1, 2] : []
            }

            func edges() -> [Int] { [0] }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { 1 }
            func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [0] : [] }
            func incomingEdges(of vertex: Int) -> [Int] { vertex == 1 ? [0] : [] }
        }

        @Test func anEmptyTensorRowLeavesTheOtherFactorAvailable() {
            final class Once: BidirectionalGraph {
                typealias VertexDescriptor = Int
                typealias EdgeDescriptor = Int
                var outgoing: [Int] = []
                var incoming: [Int] = []

                func outgoingEdges(of vertex: Int) -> [Int] {
                    outgoing.append(vertex)
                    return outgoing == [0] ? [0, 1] : []
                }
                func incomingEdges(of vertex: Int) -> [Int] {
                    incoming.append(vertex)
                    return incoming == [1] ? [1, 0] : []
                }
                func source(of edge: Int) -> Int? { 0 }
                func destination(of edge: Int) -> Int? { 1 }
            }

            let right = Once()
            let product = ListedOnce().products(with: right).tensor()
            #expect(product.outDegree(of: .init(2, 0)) == 0)
            #expect(product.inDegree(of: .init(2, 1)) == 0)
            #expect(right.outgoing.isEmpty && right.incoming.isEmpty)
            #expect(Array(product.outgoingEdges(of: .init(2, 0))).isEmpty)
            #expect(Array(product.incomingEdges(of: .init(2, 1))).isEmpty)
            #expect(right.outgoing.isEmpty && right.incoming.isEmpty)

            let out = product.outgoingEdges(of: .init(0, 0))
            let inward = product.incomingEdges(of: .init(1, 1))
            #expect(right.outgoing.isEmpty && right.incoming.isEmpty)
            #expect(out.map(\.destination) == [Pair(1, 1), Pair(1, 1)])
            #expect(inward.map(\.source) == [Pair(0, 0), Pair(0, 0)])
            #expect(right.outgoing == [0] && right.incoming == [1])
        }

        @Test func lexicographicCountsReuseTheRightVertexList() {
            let right = ListedOnce()
            let product = star().products(with: right).lexicographic()
            #expect(product.vertexCount == Array(product.vertices()).count)
            #expect(product.edgeCount == Array(product.edges()).count)
            let origin = Pair(0, 0)
            let target = Pair(0, 1)
            #expect(product.outDegree(of: origin) == Array(product.outgoingEdges(of: origin)).count)
            #expect(product.inDegree(of: target) == Array(product.incomingEdges(of: target)).count)
            #expect(right.listings == 1)
        }

        @Test func savedCartesianAndLexicographicRowsContinueAfterARemovedEdge() {
            typealias Cartesian = CartesianProductGraph<Factor, Factor>
            typealias Lexicographic = LexicographicProductGraph<Factor, Factor>
            var graph = star()
            let outgoing = graph.outgoingEdges(of: 0)
            let incoming = graph.incomingEdges(of: 0)
            graph[2] = nil

            let origin = Pair(0, 0)
            let out = Cartesian.OutgoingEdges(vertex: origin, leftOutgoing: outgoing, rightOutgoing: outgoing, left: graph, right: graph)
            let inward = Cartesian.IncomingEdges(vertex: origin, leftIncoming: incoming, rightIncoming: incoming, left: graph, right: graph)
            let singles = [Pair(1, 0), Pair(3, 0), Pair(0, 1), Pair(0, 3)]
            #expect(out.map(\.destination) == singles)
            #expect(inward.map(\.source) == singles)

            let vertices = [0, 1, 3]
            let fanOut = Lexicographic.OutgoingEdges(
                vertex: origin,
                leftOutgoing: outgoing,
                rightOutgoing: outgoing,
                hAllVertices: vertices,
                left: graph,
                right: graph
            )
            let fanIn = Lexicographic.IncomingEdges(
                vertex: origin,
                leftIncoming: incoming,
                rightIncoming: incoming,
                hAllVertices: vertices,
                left: graph,
                right: graph
            )
            let moves = [Pair(1, 0), Pair(1, 1), Pair(1, 3), Pair(3, 0), Pair(3, 1), Pair(3, 3), Pair(0, 1), Pair(0, 3)]
            #expect(fanOut.map(\.destination) == moves)
            #expect(fanIn.map(\.source) == moves)
        }

        @Test func savedRowsSkipRemovedEdgesInBothFactors() {
            var graph = star()
            let outgoing = graph.outgoingEdges(of: 0)
            let incoming = graph.incomingEdges(of: 0)
            graph[2] = nil

            let origin = Pair(0, 0)
            let simultaneous = [Pair(1, 1), Pair(1, 3), Pair(3, 1), Pair(3, 3)]
            let outgoingPairs = Tensor.OutgoingEdges(vertex: origin, leftOutgoing: outgoing, rightOutgoing: outgoing, left: graph, right: graph)
            let incomingPairs = Tensor.IncomingEdges(vertex: origin, leftIncoming: incoming, rightIncoming: incoming, left: graph, right: graph)
            #expect(outgoingPairs.map(\.destination) == simultaneous)
            #expect(incomingPairs.map(\.source) == simultaneous)

            let singles = [Pair(1, 0), Pair(3, 0), Pair(0, 1), Pair(0, 3)]
            let outgoingMoves = Strong.OutgoingEdges(
                vertex: origin,
                leftOutgoing1: outgoing,
                rightOutgoing1: outgoing,
                leftOutgoing2: outgoing,
                rightOutgoing2: outgoing,
                left: graph,
                right: graph
            )
            let incomingMoves = Strong.IncomingEdges(
                vertex: origin,
                leftIncoming1: incoming,
                rightIncoming1: incoming,
                leftIncoming2: incoming,
                rightIncoming2: incoming,
                left: graph,
                right: graph
            )
            #expect(outgoingMoves.map(\.destination) == singles + simultaneous)
            #expect(incomingMoves.map(\.source) == singles + simultaneous)
        }

        @Test(arguments: [0, 1, 2])
        func resumeStrongProductAtEachPhase(_ phase: Int) {
            let graph = star()
            let outgoing = graph.outgoingEdges(of: 0)
            let incoming = graph.incomingEdges(of: 0)
            let origin = Pair(0, 0)
            // The current simultaneous move has already visited the first right neighbor.
            let outIterator = Strong.OutgoingEdges.Iterator(
                vertex: origin,
                leftIter1: [outgoing[0]].makeIterator(),
                rightIter1: [outgoing[1]].makeIterator(),
                leftIter2: [outgoing[2]].makeIterator(),
                currentLeftDest: 1,
                rightOutgoing2: [outgoing[0], outgoing[2]],
                rightIter2: [outgoing[2]].makeIterator(),
                left: graph,
                right: graph,
                phase: phase
            )
            let inIterator = Strong.IncomingEdges.Iterator(
                vertex: origin,
                leftIter1: [incoming[0]].makeIterator(),
                rightIter1: [incoming[1]].makeIterator(),
                leftIter2: [incoming[2]].makeIterator(),
                currentLeftSrc: 1,
                rightIncoming2: [incoming[0], incoming[2]],
                rightIter2: [incoming[2]].makeIterator(),
                left: graph,
                right: graph,
                phase: phase
            )
            let moves = [Pair(1, 0), Pair(0, 2), Pair(1, 3), Pair(3, 1), Pair(3, 3)]
            let expected = Array(moves.dropFirst(phase))
            #expect(IteratorSequence(outIterator).map(\.destination) == expected)
            #expect(IteratorSequence(inIterator).map(\.source) == expected)
        }
    }
#endif
