import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    struct FlowVerificationTests {
        @Test func repeatedOccurrencesAndOppositeEdges() throws {
            let graph = InlineGraph(edges: [(0, 1), (0, 1), (1, 0), (0, 2)])
            let flow = graph.maximumFlow(from: 0, to: 1, capacity: .uniform(UInt(3)))
            try flow.verify(in: graph, from: 0, to: 1, capacity: .uniform(3))
            #expect(throws: VerificationError.invalidCapacity) {
                try flow.verify(in: graph, from: 0, to: 1, capacity: .uniform(2))
            }
            #expect(throws: VerificationError.overflow) {
                try flow.verify(in: graph, from: 0, to: 1, capacity: .uniform(.max))
            }
            #expect(throws: VerificationError.invalidTerminals) {
                try flow.verify(in: graph, from: 0, to: 0, capacity: .uniform(3))
            }
        }

        @Test func forgedFlowAndCut() throws {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let a = graph.edges()[0]
            let b = graph.edges()[1]
            func check(_ first: Int, _ second: Int, _ cut: [SimpleEdge<Int>]) throws {
                let flow = MaximumFlowResult(
                    flowValue: first,
                    edgeFlows: [a: first, b: second],
                    residualCapacities: [a: 3 - first, b: 3 - second],
                    cutEdges: cut,
                    sourceSideVertices: [0],
                    sinkSideVertices: [1, 2]
                )
                try flow.verify(in: graph, from: 0, to: 2, capacity: .uniform(3))
            }
            try check(3, 3, [a])
            #expect(throws: VerificationError.invalidCut) { try check(2, 2, [a]) }
            #expect(throws: VerificationError.invalidCut) { try check(3, 3, [b]) }
            #expect(throws: VerificationError.invalidCut) { try check(3, 3, [a, a]) }
            #expect(throws: VerificationError.invalidFlow) { try check(3, 2, [a]) }
        }

        @Test func terminalsMustBeListed() throws {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let flow = graph.maximumFlow(from: 0, to: 2, capacity: .uniform(3))
            #expect(throws: VerificationError.invalidTerminals) {
                try flow.verify(in: graph, from: 9, to: 2, capacity: .uniform(3))
            }
            #expect(throws: VerificationError.invalidTerminals) {
                try flow.verify(in: graph, from: 0, to: 9, capacity: .uniform(3))
            }
        }

        /// No edge with capacity crosses these cuts. Only the sides themselves show that a zero flow is not proven maximum.
        @Test func cutMustSeparateTheTerminals() throws {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let a = graph.edges()[0]
            let b = graph.edges()[1]
            func check(_ sourceSide: Set<Int>, _ sinkSide: Set<Int>, cut: [SimpleEdge<Int>], second: Int) throws {
                let flow = MaximumFlowResult(
                    flowValue: 0,
                    edgeFlows: [a: 0, b: 0],
                    residualCapacities: [a: 3, b: second],
                    cutEdges: cut,
                    sourceSideVertices: sourceSide,
                    sinkSideVertices: sinkSide
                )
                try flow.verify(in: graph, from: 0, to: 2, capacity: .edge { $0 == a ? 3 : second })
            }
            try check([0, 1], [2], cut: [b], second: 0)
            #expect(throws: VerificationError.invalidCut) { try check([], [0, 1, 2], cut: [], second: 3) }
            #expect(throws: VerificationError.invalidCut) { try check([0, 1, 2], [], cut: [], second: 3) }
            #expect(throws: VerificationError.invalidCut) { try check([0, 1], [0, 2], cut: [b], second: 0) }
        }

        @Test func zeroCapacityEdgesStillCrossTheCut() throws {
            let graph = InlineGraph(edges: [(0, 1), (1, 0), (1, 2)])
            let flow = graph.maximumFlow(from: 0, to: 2, using: .dinic(capacity: .uniform(0)))
            try flow.verify(in: graph, from: 0, to: 2, capacity: .uniform(0))
        }
    }
#endif
