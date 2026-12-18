#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct WeakLabelInputTests {
        // The fork 1 -> 0, 1 -> 2 needs both directions. Vertex 3 is isolated.
        private final class Input: BidirectionalGraph, VertexListGraph {
            let links = [(1, 0), (1, 2), (1, 2), (0, 0)]
            var vertexCount: Int { 4 }
            var listings = 0
            var forward: [Int] = []
            var backward: [Int] = []

            func vertices() -> AnyIterator<Int> {
                listings += 1
                let order = listings == 1 ? [3, 0, 2, 1] : []
                return AnyIterator(order.makeIterator())
            }

            func outgoingEdges(of v: Int) -> [Int] {
                guard !forward.contains(v) else {
                    Issue.record("Reopened outgoing row at \(v)")
                    return []
                }
                forward.append(v)
                return links.indices.filter { links[$0].0 == v }
            }

            func incomingEdges(of v: Int) -> [Int] {
                guard !backward.contains(v) else {
                    Issue.record("Reopened incoming row at \(v)")
                    return []
                }
                backward.append(v)
                return links.indices.filter { links[$0].1 == v }
            }

            func source(of edge: Int) -> Int? { links[edge].0 }
            func destination(of edge: Int) -> Int? { links[edge].1 }
        }

        private struct Labels: MutablePropertyMap {
            var values: [Int: Int] = [:]
            let step: () -> Void
            subscript(key: Int) -> Int? {
                get {
                    step()
                    return values[key]
                }
                set {
                    step()
                    values[key] = newValue
                }
            }
        }

        @Test func cancellingDuringALabelReadDoesNotWriteAnotherLabel() async {
            await Task {
                let input = Input()
                var steps = 0
                var labels = Labels {
                    steps += 1
                    // Four clears followed by the first root lookup.
                    if steps == 5 { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let count = try? input.withTaskCancellation { graph in
                    graph.labelWeaklyConnectedComponents(storingIn: &labels)
                }
                #expect(count == nil)
                #expect(steps == 5)
                #expect(input.forward.isEmpty && input.backward.isEmpty)
            }.value
        }

        private func labelOutgoing<G: IncidenceGraph & VertexListGraph>(_ graph: G, into map: inout some MutablePropertyMap<Int, Int?>) -> Int
        where G.VertexDescriptor == Int {
            graph.labelWeaklyConnectedComponents(storingIn: &map)
        }

        @Test func outgoingOnlyLabelsWriteOneFinalValuePerVertex() {
            let input = Input()
            var steps = 0
            var labels = Labels { steps += 1 }
            let count = labelOutgoing(input, into: &labels)
            #expect(count == 2)
            #expect(steps == input.vertexCount)
            #expect(labels.values == [3: 0, 0: 1, 1: 1, 2: 1])
        }

        @Test(arguments: [false, true])
        func bothOverloadsLabelInListingOrder(bidirectional: Bool) {
            let graph = Input()
            var labels = IndexedPropertyMap(count: 5, repeating: Int?.some(42))
            let count =
                bidirectional
                ? graph.labelWeaklyConnectedComponents(storingIn: &labels)
                : labelOutgoing(graph, into: &labels)
            #expect(count == 2)
            #expect((0 ..< 5).map { labels[$0] } == [1, 1, 1, 0, 42])
            #expect(graph.listings == 1)
            #expect(graph.forward.sorted() == [0, 1, 2, 3])
            #expect(graph.backward.count == (bidirectional ? 4 : 0))
        }
    }
#endif
