#if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
    import Graphs
    import Testing

    struct InlineIsomorphismTests {
        private final class Counter {
            var reads = 0
        }

        private struct Arc: EdgeProtocol {
            let source: Int
            let end: Int
            let counter: Counter
            var destination: Int {
                counter.reads += 1
                return end
            }
        }

        @Test
        func rejectsDifferentSizesAndDegreesBeforeResolvingInlineEdges() {
            let counter = Counter()
            func graph(_ pairs: [(Int, Int)]) -> InlineGraph<Int, Arc> {
                InlineGraph(edges: pairs.map { Arc(source: $0.0, end: $0.1, counter: counter) })
            }
            let cycle = graph([(0, 1), (1, 2), (2, 0)])
            let extra = graph([(0, 1), (1, 2), (2, 0), (0, 1)])
            let fork = graph([(0, 1), (0, 2), (2, 0)])
            counter.reads = 0
            #expect(!cycle.isIsomorphic(to: extra))
            #expect(cycle.findIsomorphism(to: fork, using: .enhancedWeisfeilerLehman()) == nil)
            #expect(counter.reads == 0)

            counter.reads = 0
            #expect(cycle.findIsomorphism(to: cycle) == [0: 0, 1: 1, 2: 2])
            #expect(counter.reads == 6)
        }
    }
#endif
