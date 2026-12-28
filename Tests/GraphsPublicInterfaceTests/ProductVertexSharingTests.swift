#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct ProductVertexSharingTests {
        @Test func onlyTheVertexDescriptorsNeedToBeSendable() async {
            let left = LazyIncidenceGraph { (_: Int) -> [Int] in [] }.withVertices([0, 1])
            let right = LazyIncidenceGraph { (_: String) -> [String] in [] }.withVertices(["A", "B"])

            func check<S: Sequence & Sendable>(_ vertices: S) async where S.Element == Pair<Int, String>, S.Iterator: Sendable {
                var cursor = vertices.makeIterator()
                #expect(cursor.next() == Pair(0, "A"))
                let remaining = await Task.detached { [cursor] in Array(IteratorSequence(cursor)) }.value
                #expect(remaining == [Pair(0, "B"), Pair(1, "A"), Pair(1, "B")])
                #expect(cursor.next() == Pair(0, "B"))
                #expect(Array(vertices) == [Pair(0, "A")] + remaining)
            }

            await check(left.cartesianProduct(with: right).vertices())
            await check(left.tensorProduct(with: right).vertices())
            await check(left.strongProduct(with: right).vertices())
            await check(left.lexicographicProduct(with: right).vertices())
        }

        @Test func cancelledCursorStaysExhaustedInTheReceivingTask() async throws {
            let factor = InlineGraph(edges: [(0, 1)])
            let vertices = try factor.withTaskCancellation { view in
                view.cartesianProduct(with: factor).vertices()
            }
            var stopped = await Task.detached {
                var cursor = vertices.makeIterator()
                #expect(cursor.next() == Pair(0, 0))
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(cursor.next() == nil)
                return cursor
            }.value
            #expect(stopped.next() == nil)
            #expect(Array(vertices).count == 4)
        }
    }
#endif
