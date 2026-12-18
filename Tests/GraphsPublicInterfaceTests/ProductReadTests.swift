import Graphs
import Testing

struct ProductReadTests {
    private final class Trace {
        let stop: Int?
        var calls: [String] = []
        init(stop: Int? = nil) { self.stop = stop }

        func read(_ operation: String) {
            calls.append(operation)
            if calls.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
        }
    }

    private struct Factor: BidirectionalGraph, VertexListGraph {
        let name: String
        let trace: Trace
        func vertices() -> Range<Int> { 0 ..< 2 }
        func outDegree(of vertex: Int) -> Int { vertex == 0 ? 1 : 0 }
        func inDegree(of vertex: Int) -> Int { vertex == 1 ? 1 : 0 }
        func source(of edge: Int) -> Int? {
            trace.read(name + ".source")
            return 0
        }

        func destination(of edge: Int) -> Int? {
            trace.read(name + ".destination")
            return 1
        }

        private func row(_ count: Int) -> AnySequence<Int> {
            trace.read(name + ".row")
            return AnySequence {
                trace.read(name + ".iterator")
                var values = (0 ..< count).makeIterator()
                return AnyIterator {
                    trace.read(name + ".next")
                    return values.next()
                }
            }
        }

        func outgoingEdges(of vertex: Int) -> AnySequence<Int> { row(outDegree(of: vertex)) }
        func incomingEdges(of vertex: Int) -> AnySequence<Int> { row(inDegree(of: vertex)) }
    }

    private static func scan<L: BidirectionalGraph, R: BidirectionalGraph & VertexListGraph>(
        _ kind: ProductCancellationTests.Kind,
        left: L,
        right: R,
        incoming: Bool,
        trace: Trace
    ) where L.VertexDescriptor == Int, R.VertexDescriptor == Int {
        func drain<G: BidirectionalGraph>(_ graph: G) where G.VertexDescriptor == Pair<Int, Int> {
            if incoming {
                for _ in graph.incomingEdges(of: .init(1, 1)) { trace.read("emitted") }
            } else {
                for _ in graph.outgoingEdges(of: .init(0, 0)) { trace.read("emitted") }
            }
        }
        switch kind {
            case .strong: drain(left.strongProduct(with: right))
            case .tensor: drain(left.tensorProduct(with: right))
            case .cartesian: drain(left.cartesianProduct(with: right))
            case .lexicographic: drain(left.lexicographicProduct(with: right))
        }
    }

    private static func run(_ kind: ProductCancellationTests.Kind, incoming: Bool, left: Bool, trace: Trace) throws {
        let a = Factor(name: "a", trace: trace)
        let b = Factor(name: "b", trace: trace)
        try (left ? a : b).withTaskCancellation { view in
            trace.read("before")
            if left {
                scan(kind, left: view, right: b, incoming: incoming, trace: trace)
            } else {
                scan(kind, left: a, right: view, incoming: incoming, trace: trace)
            }
        }
    }

    @Test(arguments: ProductCancellationTests.Kind.allCases, [true, false])
    func cancellationEndsTheCurrentStep(_ kind: ProductCancellationTests.Kind, incoming: Bool) async throws {
        for left in [true, false] {
            let baseline = Trace()
            try Self.run(kind, incoming: incoming, left: left, trace: baseline)
            let expected = baseline.calls
            #expect(expected.contains("emitted"))
            for stop in 1 ... expected.count {
                await Task {
                    let trace = Trace(stop: stop)
                    #expect(throws: CancellationError.self) {
                        try Self.run(kind, incoming: incoming, left: left, trace: trace)
                    }
                    #expect(trace.calls == Array(expected.prefix(stop)))
                }.value
            }
        }
    }
}
