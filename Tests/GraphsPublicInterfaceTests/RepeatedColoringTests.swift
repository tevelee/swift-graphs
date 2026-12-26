#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct RepeatedColoringTests {
        // Two parallel edges join 0 to 1. Each row is available once.
        private final class Roads: BidirectionalGraph, VertexListGraph {
            var outgoing: [Int] = []
            var incoming: [Int] = []

            func vertices() -> [Int] { [0, 1, 1, 2, 0] }
            func outgoingEdges(of vertex: Int) -> [Int] {
                defer { outgoing.append(vertex) }
                return vertex == 0 && !outgoing.contains(vertex) ? [0, 1] : []
            }
            func incomingEdges(of vertex: Int) -> [Int] {
                defer { incoming.append(vertex) }
                return vertex == 1 && !incoming.contains(vertex) ? [0, 1] : []
            }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { 1 }
        }

        @Test func eachAssignmentSurvivesRepeatedPositions() {
            func check<A: ColoringAlgorithm<Roads, Int>>(
                _ strategy: A
            ) where A.Event: ColorAssignedEvent, A.Event.ColoredVertex == Int, A.Event.AssignedColor == Int {
                let graph = Roads()
                var assigned: [Int] = []
                let result = graph.coloring(using: strategy.observing(.colorAssigned) { assigned.append($0.vertex) })
                #expect(result.isProper)
                #expect(result.colorCount == 2)
                #expect(result.color(for: 0) != result.color(for: 1))
                #expect(assigned.sorted() == [0, 1, 2])
                #expect(graph.outgoing.sorted() == [0, 1, 2])
            }
            check(.greedy())
            check(.dsatur())
            check(.welshPowell())
            check(.greedy().ordered(by: <))
        }

        @Test func callerOwnedColorsKeepTheFirstAssignment() {
            let graph = Roads()
            var colors = IndexedPropertyMap(count: 4, repeating: Int?.some(8))
            let summary = graph.coloring(storingIn: &colors)
            #expect(summary.isProper && summary.colorCount == 2)
            #expect((0 ..< 4).map { colors[$0] } == [0, 1, 0, 8])
            #expect(graph.outgoing == [0, 1, 2])
        }

        private enum OneColor: Int, IntegerBasedColor { case only }

        @Test func aRepeatedVertexCannotRetryAnExhaustedPalette() {
            let graph = Roads()
            var colors = IndexedPropertyMap(count: 3, repeating: OneColor?.none)
            let summary = graph.coloring(storingIn: &colors)
            #expect(!summary.isProper && summary.colorCount == 1)
            #expect((0 ..< 3).map { colors[$0] } == [.only, nil, .only])
            #expect(graph.incoming == [0, 1, 2])
        }

        @Test func observersStillSeeBothParallelEdges() {
            var examined: [Int] = []
            _ = Roads().coloring(using: .greedy().observing(.edgeExamined) { examined.append($0) })
            #expect(examined == [0, 1])
        }
    }
#endif
