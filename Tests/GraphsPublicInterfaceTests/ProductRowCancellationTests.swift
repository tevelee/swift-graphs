#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct ProductRowCancellationTests {
        enum Stop: CaseIterable, Sendable {
            case beforeProvider, inProvider, beforeIterator, inIterator
        }

        private final class Factor: BidirectionalGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var stop: Stop?
            var opens = 0
            var iterators = 0

            struct Row: Sequence {
                let factor: Factor
                func makeIterator() -> IndexingIterator<[Int]> {
                    factor.iterators += 1
                    if factor.stop == .inIterator { withUnsafeCurrentTask { $0?.cancel() } }
                    return [1].makeIterator()
                }
            }

            func outgoingEdges(of vertex: Int) -> Row {
                opens += 1
                if stop == .inProvider { withUnsafeCurrentTask { $0?.cancel() } }
                return Row(factor: self)
            }

            func incomingEdges(of vertex: Int) -> Row { outgoingEdges(of: vertex) }
            func inDegree(of vertex: Int) -> Int { 1 }
            func outDegree(of vertex: Int) -> Int { 1 }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { 1 }
        }

        @MainActor
        @Test(arguments: ProductCancellationTests.Kind.allCases, Stop.allCases)
        func interruptedRowsCannotResumeInAnotherTask(kind: ProductCancellationTests.Kind, stop: Stop) async throws {
            let left = Factor()
            let right = try InlineGraph(edges: [(0, 1)]).indexingIncomingEdges().withTaskCancellation { $0 }

            func check<S: Sequence>(_ make: @escaping @MainActor () -> S) async throws {
                left.stop = stop
                left.opens = 0
                left.iterators = 0
                var row: S?
                var cursor: S.Iterator?
                await Task { @MainActor in
                    if stop == .beforeProvider { withUnsafeCurrentTask { $0?.cancel() } }
                    let sequence = make()
                    if stop == .beforeIterator { withUnsafeCurrentTask { $0?.cancel() } }
                    if stop == .inIterator || stop == .beforeIterator {
                        cursor = sequence.makeIterator()
                    } else {
                        row = sequence
                    }
                    #expect(Task.isCancelled)
                }.value

                left.stop = nil
                if let row {
                    #expect(Array(row).isEmpty)
                } else {
                    var saved = try #require(cursor)
                    #expect(saved.next() == nil)
                    #expect(saved.next() == nil)
                }
                #expect(left.opens == (stop == .beforeProvider ? 0 : 1))
                #expect(left.iterators == (stop == .inIterator ? 1 : 0))
                #expect(!Array(make()).isEmpty)
            }

            func verify<G: BidirectionalGraph>(_ product: G) async throws where G.VertexDescriptor == Pair<Int, Int> {
                try await check { product.outgoingEdges(of: Pair(0, 0)) }
                try await check { product.incomingEdges(of: Pair(1, 1)) }
            }

            switch kind {
                case .cartesian: try await verify(CartesianProductGraph(left: left, right: right))
                case .tensor: try await verify(TensorProductGraph(left: left, right: right))
                case .strong: try await verify(StrongProductGraph(left: left, right: right))
                case .lexicographic: try await verify(LexicographicProductGraph(left: left, right: right))
            }
        }
    }
#endif
