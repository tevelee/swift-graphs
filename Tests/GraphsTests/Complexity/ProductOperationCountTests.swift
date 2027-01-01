#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Testing

    @testable import Graphs

    struct ProductOperationCountTests {
        @Test func onlyLexicographicConstructionListsTheRightVertices() {
            let left = CountedGraph(vertices: 2, arcs: [(0, 1)])
            let right = CountedGraph(vertices: 3, arcs: [(0, 1), (1, 2)])
            _ = left.cartesianProduct(with: right)
            _ = left.tensorProduct(with: right)
            _ = left.strongProduct(with: right)
            #expect(left.localOnly && right.localOnly)

            _ = left.lexicographicProduct(with: right)
            #expect(left.localOnly)
            #expect(right.listings.count == 1)
            #expect(right.listings.first?.consumedOnce == true)
            #expect(left.rows.isEmpty && right.rows.isEmpty)
            #expect(left.incomingRows.isEmpty && right.incomingRows.isEmpty)
        }

        // Regression budget. Once either row is known empty, the product is empty,
        // even if the other factor can keep generating incidences indefinitely.
        @Test(arguments: [1, 2, 128])
        func emptyRightRowStopsTensorProduct(size: Int) {
            let left = GraphFamily.parallel.make(size: size).graph
            let right = CountedGraph(vertices: 1, arcs: [])
            let product = left.tensorProduct(with: right)
            #expect(Array(product.outgoingEdges(of: .init(0, 0))).isEmpty)
            #expect(Array(product.incomingEdges(of: .init(1, 0))).isEmpty)
            #expect(left.sequences.first?.pulls == 1)
            #expect(left.incomingSequences.first?.pulls == 1)
            #expect(right.sequences.first?.consumedOnce == true)
            #expect(right.incomingSequences.first?.consumedOnce == true)
            #expect(left.localOnly && right.localOnly)
        }

        // A non-collection row must be buffered only as far as the prefix requested.
        @Test(arguments: [1, 8, 32])
        func tensorReplaysOnlyConsumedIncidences(size: Int) {
            let left = GraphFamily.parallel.make(size: size).graph
            let right = GraphFamily.star.make(size: size).graph
            let product = left.tensorProduct(with: right)
            var row = product.outgoingEdges(of: .init(0, 0)).makeIterator()
            let first = row.next()
            #expect(first?.destination == .init(1, 1))
            #expect(left.edgePulls == 1 && right.edgePulls == 1)
            var count = 1
            while let edge = row.next() {
                #expect(edge.destination == .init(1, count % size + 1))
                count += 1
            }
            #expect(count == size * size)
            #expect(left.edgePulls == size && right.edgePulls == size)
            #expect(right.sequences.first?.consumedOnce == true)
            #expect(left.localOnly && right.localOnly)
        }
    }

    extension ProductOperationCountTests {
        @Test(arguments: [1, 2, 128])
        func strongProductStopsItsTensorPhase(size: Int) {
            let left = GraphFamily.parallel.make(size: size).graph
            let right = CountedGraph(vertices: 1, arcs: [])
            let product = left.strongProduct(with: right)
            #expect(Array(product.outgoingEdges(of: .init(0, 0))).count == size)
            #expect(Array(product.incomingEdges(of: .init(1, 0))).count == size)
            #expect(left.sequences.count == 1 && left.sequences.first?.consumedOnce == true)
            #expect(left.incomingSequences.count == 1 && left.incomingSequences.first?.consumedOnce == true)
        }
    }

    extension ProductOperationCountTests {
        // In this bidirectional star, all requests for a row at the center share a cursor.
        private struct SinglePass: BidirectionalGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = SimpleEdge<Int>
            let outgoing: CountedSequence<EdgeDescriptor>
            let incoming: CountedSequence<EdgeDescriptor>

            init(_ neighbors: [Int]) {
                outgoing = CountedSequence(neighbors.map { .init(source: 0, destination: $0) })
                incoming = CountedSequence(neighbors.map { .init(source: $0, destination: 0) })
            }

            func outDegree(of vertex: Int) -> Int { outgoingEdges(of: vertex).elements.count }
            func inDegree(of vertex: Int) -> Int { incomingEdges(of: vertex).elements.count }

            func outgoingEdges(of vertex: Int) -> CountedSequence<EdgeDescriptor> {
                vertex == 0 ? outgoing : CountedSequence(incoming.elements.filter { $0.source == vertex })
            }

            func incomingEdges(of vertex: Int) -> CountedSequence<EdgeDescriptor> {
                vertex == 0 ? incoming : CountedSequence(outgoing.elements.filter { $0.destination == vertex })
            }

            func source(of edge: EdgeDescriptor) -> Int? { edge.source }
            func destination(of edge: EdgeDescriptor) -> Int? { edge.destination }
        }

        @Test func memoizedFactorsShareSinglePassRowsAcrossProductVertices() {
            let left = SinglePass([1])
            let right = SinglePass([2])
            let product = left.memoized().cartesianProduct(with: right.memoized())
            let first = [Pair(1, 0), Pair(0, 2)]
            #expect(product.outgoingEdges(of: .init(0, 0)).map(\.destination) == first)
            #expect(product.incomingEdges(of: .init(0, 0)).map(\.source) == first)

            for vertex in first {
                #expect(product.outgoingEdges(of: vertex).map(\.destination).contains(.init(1, 2)))
                #expect(product.incomingEdges(of: vertex).map(\.source).contains(.init(1, 2)))
            }
            #expect(left.outgoing.consumedOnce && right.outgoing.consumedOnce)
            #expect(left.incoming.consumedOnce && right.incoming.consumedOnce)
        }

        @Test(arguments: [0, 1, 2, 7], [0, 1, 3, 8])
        func strongProductAdvancesAfterEachCompleteRightRow(leftCount: Int, rightCount: Int) {
            let x = Array(0 ..< leftCount)
            let y = Array(0 ..< rightCount)
            let left = SinglePass(x)
            let right = SinglePass(y)
            let product = left.strongProduct(with: right)
            let singles = x.map { Pair($0, 0) } + y.map { Pair(0, $0) }
            let simultaneous = x.flatMap { u in y.map { Pair(u, $0) } }
            let origin = Pair(0, 0)
            #expect(product.outgoingEdges(of: origin).map(\.destination) == singles + simultaneous)
            #expect(product.incomingEdges(of: origin).map(\.source) == singles + simultaneous)
            #expect(left.outgoing.consumedOnce && right.outgoing.consumedOnce)
            #expect(left.incoming.consumedOnce && right.incoming.consumedOnce)
        }

        @Test func strongProductRetainsEveryMoveFromSinglePassRows() {
            let left = SinglePass([1, 1, 0])
            let right = SinglePass([2, 3])
            let product = left.strongProduct(with: right)
            let expected = [
                Pair(1, 0), Pair(1, 0), Pair(0, 0),
                Pair(0, 2), Pair(0, 3),
                Pair(1, 2), Pair(1, 3), Pair(1, 2), Pair(1, 3), Pair(0, 2), Pair(0, 3),
            ]
            #expect(product.outgoingEdges(of: .init(0, 0)).map(\.destination) == expected)
            #expect(product.incomingEdges(of: .init(0, 0)).map(\.source) == expected)
            #expect(left.outgoing.consumedOnce && right.outgoing.consumedOnce)
            #expect(left.incoming.consumedOnce && right.incoming.consumedOnce)
        }

        @Test func oneSinglePassFactorOnEitherSide() {
            let collection = InlineGraph(edges: [(0, 1), (0, 2)])
            let from = Pair(0, 0)
            let left = SinglePass([3]).strongProduct(with: collection)
            let right = collection.strongProduct(with: SinglePass([3]))
            #expect(left.outgoingEdges(of: from).map(\.destination) == [Pair(3, 0), Pair(0, 1), Pair(0, 2), Pair(3, 1), Pair(3, 2)])
            #expect(right.outgoingEdges(of: from).map(\.destination) == [Pair(1, 0), Pair(2, 0), Pair(0, 3), Pair(1, 3), Pair(2, 3)])
        }

        @Test func filteredProductSavesSimultaneousMovesForLaterSearches() {
            let left = SinglePass([1])
            let right = SinglePass([2])
            let start = Pair(0, 0)
            let end = Pair(1, 2)
            let graph = left.strongProduct(with: right).filterVertices { $0 == start || $0 == end }.memoized()
            for _ in 0 ..< 2 {
                #expect(graph.shortestPath(from: start, to: end, using: .bfs())?.edges.count == 1)
                #expect(graph.reversed().shortestPath(from: start, to: end, using: .bfs())?.edges.count == 1)
            }
            #expect(left.outgoing.consumedOnce && right.outgoing.consumedOnce)
            #expect(left.incoming.consumedOnce && right.incoming.consumedOnce)
        }

        @Test(arguments: [1, 8, 32])
        func strongProductReadsEachFactorRowOnce(size: Int) {
            let left = GraphFamily.parallel.make(size: size).graph
            let right = GraphFamily.parallel.make(size: size).graph
            let product = left.strongProduct(with: right)
            var row = product.outgoingEdges(of: .init(0, 0)).makeIterator()
            #expect(left.edgePulls == 0 && right.edgePulls == 0)
            #expect(row.next()?.destination == .init(1, 0))
            #expect(left.edgePulls == 1 && right.edgePulls == 0)
            #expect(right.rows.isEmpty)
            let count = size * size + 2 * size
            #expect(1 + Array(IteratorSequence(row)).count == count)
            var incoming = product.incomingEdges(of: .init(1, 1)).makeIterator()
            #expect(incoming.next()?.source == .init(0, 1))
            #expect(right.incomingRows.isEmpty)
            #expect(1 + Array(IteratorSequence(incoming)).count == count)
            for factor in [left, right] {
                #expect(factor.rows == [0] && factor.incomingRows == [1])
                #expect(factor.edgePulls == size && factor.incomingSequences.first?.consumedOnce == true)
                #expect(factor.localOnly)
            }
        }
    }

    extension ProductOperationCountTests {
        @Test func explicitStrongProductRowsKeepTheirOwnTensorInputs() {
            let graph = CountedGraph(vertices: 4, arcs: [(0, 1), (0, 2), (0, 3)])
            let row = StrongProductGraph<CountedGraph, CountedGraph>.OutgoingEdges(
                vertex: .init(0, 0),
                leftOutgoing1: CountedSequence([0]),
                rightOutgoing1: CountedSequence([1]),
                leftOutgoing2: CountedSequence([2, 1]),
                rightOutgoing2: CountedSequence([0, 2]),
                left: graph,
                right: graph
            )
            #expect(row.map(\.destination) == [Pair(1, 0), Pair(0, 2), Pair(3, 1), Pair(3, 3), Pair(2, 1), Pair(2, 3)])
            #expect(graph.rows.isEmpty)
        }

        @Test func resumedStrongProductFinishesItsPartialIncomingRow() {
            let graph = CountedGraph(vertices: 4, arcs: [(1, 0), (2, 0), (3, 0)])
            let iterator = StrongProductGraph<CountedGraph, CountedGraph>.IncomingEdges.Iterator(
                vertex: .init(0, 0),
                leftIter1: CountedSequence([]),
                rightIter1: CountedSequence([]),
                leftIter2: CountedSequence([2]),
                currentLeftSrc: 1,
                rightIncoming2: CountedSequence([0, 1]),
                rightIter2: CountedSequence([1]),
                left: graph,
                right: graph,
                phase: 2
            )
            #expect(IteratorSequence(iterator).map(\.source) == [Pair(1, 2), Pair(3, 1), Pair(3, 2)])
            #expect(graph.incomingRows.isEmpty)
        }
    }

    extension ProductOperationCountTests {
        @Test func cartesianLeftMovesDoNotOpenTheRightRow() {
            let left = CountedGraph(vertices: 2, arcs: [(0, 1)])
            let right = CountedGraph(vertices: 2, arcs: [(0, 1)])
            let product = left.cartesianProduct(with: right)
            var outward = product.outgoingEdges(of: .init(0, 0)).makeIterator()
            var inward = product.incomingEdges(of: .init(1, 1)).makeIterator()
            #expect(outward.next()?.destination == .init(1, 0))
            #expect(inward.next()?.source == .init(0, 1))
            #expect(right.rows.isEmpty && right.incomingRows.isEmpty)
            #expect(outward.next()?.destination == .init(0, 1))
            #expect(inward.next()?.source == .init(1, 0))
            #expect(outward.next() == nil && inward.next() == nil)
            #expect(right.rows == [0] && right.incomingRows == [1])
        }

        @Test func lexicographicFanOutDoesNotRequestTheSecondRow() {
            let left = CountedGraph(vertices: 2, arcs: [(0, 1)])
            let right = CountedGraph(vertices: 2, arcs: [(0, 1)])
            let product = left.lexicographicProduct(with: right)
            var outward = product.outgoingEdges(of: .init(0, 0)).makeIterator()
            var inward = product.incomingEdges(of: .init(1, 1)).makeIterator()
            #expect(outward.next()?.destination == .init(1, 0))
            #expect(outward.next()?.destination == .init(1, 1))
            #expect(inward.next()?.source == .init(0, 0))
            #expect(inward.next()?.source == .init(0, 1))
            #expect(right.rows.isEmpty && right.incomingRows.isEmpty)
            #expect(outward.next()?.destination == .init(0, 1))
            #expect(inward.next()?.source == .init(1, 0))
            #expect(right.rows == [0] && right.incomingRows == [1])
        }
    }

    extension ProductOperationCountTests {
        private final class Removed: BidirectionalGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var checks = 0

            func outgoingEdges(of vertex: Int) -> [Int] { [1, 2] }
            func incomingEdges(of vertex: Int) -> [Int] { [1, 2] }
            func source(of edge: Int) -> Int? {
                checks += 1
                return edge == 0 ? 0 : nil
            }
            func destination(of edge: Int) -> Int? {
                checks += 1
                return edge == 0 ? 1 : nil
            }
        }

        @Test(arguments: [1, 8, 128])
        func aTensorRowWithNoRemainingEndpointsStopsAfterOneLeftMove(size: Int) {
            let left = GraphFamily.parallel.make(size: size).graph
            let right = Removed()
            let product = left.tensorProduct(with: right)
            #expect(Array(product.outgoingEdges(of: .init(0, 0))).isEmpty)
            #expect(Array(product.incomingEdges(of: .init(1, 1))).isEmpty)
            #expect(left.sequences.first?.pulls == 1)
            #expect(left.incomingSequences.first?.pulls == 1)
            #expect(right.checks == 4)
        }

        @Test func theStrongProductStopsOnlyItsSimultaneousMoves() {
            let left = GraphFamily.parallel.make(size: 16).graph
            let right = Removed()
            let tensorRow = left.outgoingEdges(of: 0)
            let moves = StrongProductGraph<CountedGraph, Removed>.OutgoingEdges(
                vertex: .init(0, 0),
                leftOutgoing1: CountedSequence([0]),
                rightOutgoing1: [0],
                leftOutgoing2: tensorRow,
                rightOutgoing2: [1, 2],
                left: left,
                right: right
            )
            #expect(moves.map(\.destination) == [Pair(1, 0), Pair(0, 1)])
            #expect(tensorRow.pulls == 1)
            #expect(right.checks == 3)
        }

        @Test func anEmptySuffixDoesNotProveTheWholeRightRowEmpty() {
            let left = GraphFamily.parallel.make(size: 1).graph
            let right = Removed()
            let resumed = TensorProductGraph<CountedGraph, Removed>.OutgoingEdges.Iterator(
                vertex: .init(0, 0),
                leftIter: left.outgoingEdges(of: 0),
                currentLeftDest: 1,
                rightOutgoing: [0, 1],
                rightIter: [1].makeIterator(),
                left: left,
                right: right
            )
            #expect(IteratorSequence(resumed).map(\.destination) == [Pair(1, 1)])
        }
    }

    extension ProductOperationCountTests {
        @Test func emptyVertexProductsStopBeforeBufferingTheOtherListing() {
            func check<P: VertexListGraph>(_ build: (CountedGraph, CountedGraph) -> P) where P.VertexDescriptor == Pair<Int, Int> {
                let left = CountedGraph(vertices: 128, arcs: [])
                let right = CountedGraph(vertices: 128, arcs: [])
                let empty = CountedGraph(vertices: 0, arcs: [])
                #expect(Array(build(empty, right).vertices()).isEmpty)
                #expect(right.listings.isEmpty)
                #expect(Array(build(left, empty).vertices()).isEmpty)
                #expect(left.listings.count == 1)
                #expect(left.listings.first?.pulls == 1)
                #expect(left.counts == 0 && right.counts == 0 && empty.counts == 0)
            }
            check { $0.cartesianProduct(with: $1) }
            check { $0.tensorProduct(with: $1) }
            check { $0.strongProduct(with: $1) }
        }

        @Test func productListingsKeepTheFirstPairAndConsumeEachFactorOnce() {
            func check<P: VertexListGraph>(_ build: (CountedGraph, CountedGraph) -> P) where P.VertexDescriptor == Pair<Int, Int> {
                let left = CountedGraph(vertices: 2, arcs: [])
                let right = CountedGraph(vertices: 2, arcs: [])
                let listing = build(left, right).vertices()
                let expected = [Pair(0, 0), Pair(0, 1), Pair(1, 0), Pair(1, 1)]
                #expect(Array(listing) == expected)
                #expect(Array(listing) == expected)
                for factor in [left, right] {
                    #expect(factor.listings.count == 1)
                    #expect(factor.listings.first?.consumedOnce == true)
                    #expect(factor.counts == 0)
                }
            }
            check { $0.cartesianProduct(with: $1) }
            check { $0.tensorProduct(with: $1) }
            check { $0.strongProduct(with: $1) }
        }
    }
#endif
