import Graphs
import Testing

struct FlowCertificateInputTests {
    enum Read: Equatable, Sendable {
        case vertices, edges
        case source(Int)
        case destination(Int)
        case capacity(Int)
    }

    // Two occurrences of 0 → 1 cross the cut. The reverse edge and loop stay unused.
    private final class Input: VertexListGraph, EdgeListGraph, IncidenceGraph {
        let arcs = [(0, 1), (1, 0), (1, 1)]
        var trace: [Read] = []
        var stop: Int?

        func read(_ step: Read) {
            trace.append(step)
            if trace.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
        }

        var listing = [0, 1]
        var vertexCount: Int { listing.count }
        func vertices() -> [Int] {
            read(.vertices)
            return listing
        }
        var edgeCount: Int { 4 }
        func edges() -> [Int] {
            read(.edges)
            return [0, 1, 0, 2]
        }
        func outgoingEdges(of v: Int) -> [Int] { v == 0 ? [0, 0] : [1, 2] }
        func source(of edge: Int) -> Int? {
            read(.source(edge))
            return arcs[edge].0
        }
        func destination(of edge: Int) -> Int? {
            read(.destination(edge))
            return arcs[edge].1
        }
    }

    private static func result(
        cut: [Int] = [0, 0],
        sourceSide: Set<Int> = [0],
        sinkSide: Set<Int> = [1]
    ) -> MaximumFlowResult<Int, Int, UInt> {
        MaximumFlowResult(
            flowValue: 6,
            edgeFlows: [0: 6, 1: 0, 2: 0],
            residualCapacities: [0: 0, 1: 3, 2: 3],
            cutEdges: cut,
            sourceSideVertices: sourceSide,
            sinkSideVertices: sinkSide
        )
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test(arguments: [false, true])
        func repeatedVerticesBelongToOnlyOneSideOfTheCut(checkCancellation: Bool) throws {
            let input = Input()
            input.listing = [0, 1, 0, 2, 1]
            let result: MaximumFlowResult<Int, Int, UInt>
            if checkCancellation {
                result = try input.withTaskCancellation { graph in
                    graph.flow(from: 0, to: 1).maximum(capacity: .uniform(3))
                }
            } else {
                result = input.flow(from: 0, to: 1).maximum(capacity: .uniform(3))
            }
            #expect(result.sourceSideVertices == [0])
            #expect(result.sinkSideVertices == [1, 2])
            #expect(result.flowValue == 6)
            #expect(result.cutEdges == [0, 0])
            #expect(input.trace.filter { $0 == .vertices }.count == 1)
            try result.verify(in: input, from: 0, to: 1, capacity: .uniform(3))
        }
    #endif

    @Test func equalTerminalsDoNotOpenTheVertexListing() {
        let input = Input()
        #expect(throws: VerificationError.invalidTerminals) {
            try Self.result().verify(in: input, from: 0, to: 0, capacity: .uniform(3))
        }
        #expect(input.trace.isEmpty)
    }

    @Test func cutMustAccountForEachDistinctVertexBeforeReadingEdges() throws {
        let input = Input()
        input.listing = [0, 1, 0, 2, 1, 3]
        // A correct total can hide an overlap, a missing isolate or an unknown vertex.
        for (left, right) in [([0, 2], [1, 2]), ([0, 2], [1, 4]), ([0, 2], [1, 3, 4]), ([1, 2], [0, 3])] {
            let flow = Self.result(sourceSide: Set(left), sinkSide: Set(right))
            #expect(throws: VerificationError.invalidCut) { try flow.verify(in: input, from: 0, to: 1, capacity: .uniform(3)) }
        }
        #expect(!input.trace.contains(.edges))
        let valid = Self.result(sourceSide: [0, 2], sinkSide: [1, 3])
        try valid.verify(in: input, from: 0, to: 1, capacity: .uniform(3))
        #expect(input.trace.filter { $0 == .edges }.count == 1)
    }

    @Test func readsEndpointsPerDescriptorAndCapacityPerOccurrence() throws {
        let input = Input()
        try Self.result().verify(
            in: input,
            from: 0,
            to: 1,
            capacity: .edge {
                input.read(.capacity($0))
                return 3
            }
        )
        #expect(input.trace.filter { $0 == .vertices }.count == 1)
        #expect(input.trace.filter { $0 == .edges }.count == 1)
        for edge in input.arcs.indices {
            #expect(input.trace.filter { $0 == .source(edge) }.count == 1)
            #expect(input.trace.filter { $0 == .destination(edge) }.count == 1)
            let occurrences = edge == 0 ? 2 : 1
            #expect(input.trace.filter { $0 == .capacity(edge) }.count == occurrences)
        }
        for cut in [[0], [0, 0, 0], [0, 1]] {
            #expect(throws: VerificationError.invalidCut) {
                try Self.result(cut: cut).verify(in: Input(), from: 0, to: 1, capacity: .uniform(3))
            }
        }
    }

    @Test func cancellationStopsAtTheInterruptedRead() async throws {
        let control = Input()
        try control.withTaskCancellation { graph in
            try Self.result().verify(
                in: graph,
                from: 0,
                to: 1,
                capacity: .edge {
                    control.read(.capacity($0))
                    return 3
                }
            )
        }
        let trace = control.trace
        for stop in 1 ... trace.count {
            await Task {
                let input = Input()
                input.stop = stop
                let completed = try? input.withTaskCancellation { graph in
                    // Check the verifier's own error before the outer scope checks the task.
                    #expect(throws: CancellationError.self) {
                        try Self.result().verify(
                            in: graph,
                            from: 0,
                            to: 1,
                            capacity: .edge {
                                input.read(.capacity($0))
                                return 3
                            }
                        )
                    }
                    return true
                }
                #expect(completed == nil)
                #expect(input.trace == Array(trace.prefix(stop)))
            }.value
        }
    }
}
