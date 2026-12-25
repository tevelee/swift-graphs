#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct ProductReadTests {
        private final class Trace {
            var resume: (() -> Bool)?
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
                func read<S: Sequence>(_ values: S) {
                    var iterator = values.makeIterator()
                    while iterator.next() != nil { trace.read("emitted") }
                    if trace.stop != nil { trace.resume = { iterator.next() != nil } }
                }
                if incoming {
                    read(graph.incomingEdges(of: .init(1, 1)))
                } else {
                    read(graph.outgoingEdges(of: .init(0, 0)))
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

        @MainActor
        @Test(arguments: ProductCancellationTests.Kind.allCases, [true, false])
        func cancellationEndsTheCurrentStep(_ kind: ProductCancellationTests.Kind, incoming: Bool) async throws {
            for left in [true, false] {
                let baseline = Trace()
                try Self.run(kind, incoming: incoming, left: left, trace: baseline)
                let expected = baseline.calls
                #expect(expected.contains("emitted"))
                for stop in 1 ... expected.count {
                    let trace = Trace(stop: stop)
                    defer { trace.resume = nil }
                    await Task<Void, Never> { @MainActor in
                        #expect(throws: CancellationError.self) {
                            try Self.run(kind, incoming: incoming, left: left, trace: trace)
                        }
                    }.value
                    // A request from the parent task must neither yield an edge nor read another factor.
                    #expect(trace.resume?() == false)
                    #expect(trace.calls == Array(expected.prefix(stop)))
                }
            }
        }
    }

    extension ProductReadTests {
        enum Count: CaseIterable, Sendable {
            case vertices, edges, outgoing, incoming, total
        }

        // One loop at 0 and an isolated vertex. A filter may expose just one
        // orientation of the loop, while its edge listing still has one entry.
        private struct Loop: BidirectionalGraph, VertexListGraph, EdgeListGraph, UndirectedIncidenceGraph {
            let name: String
            let paired: Bool
            let trace: Trace

            private func read(_ operation: String, _ value: Int) -> Int {
                trace.read(name + "." + operation)
                return value
            }

            func vertices() -> [Int] { [0, 1] }
            var vertexCount: Int { read("vertices", 2) }
            func edges() -> [Int] { [0] }
            var edgeCount: Int { read("edges", 1) }
            var exposesBothIncidences: Bool {
                trace.read(name + ".paired")
                return paired
            }
            func edgeIdentity(of edge: Int) -> Int { edge }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { 0 }
            func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? (paired ? [0, 0] : [0]) : [] }
            func incomingEdges(of vertex: Int) -> [Int] { outgoingEdges(of: vertex) }
            func outDegree(of vertex: Int) -> Int { read("out", outgoingEdges(of: vertex).count) }
            func inDegree(of vertex: Int) -> Int { read("in", incomingEdges(of: vertex).count) }
        }

        private static func count<L: BidirectionalGraph & VertexListGraph & EdgeListGraph, R: BidirectionalGraph & VertexListGraph & EdgeListGraph>(
            _ query: Count,
            in kind: ProductCancellationTests.Kind,
            left: L,
            right: R,
            trace: Trace,
            enumerate: Bool = false
        ) -> Int where L.VertexDescriptor == Int, R.VertexDescriptor == Int {
            func read<G: BidirectionalGraph & VertexListGraph & EdgeListGraph>(_ graph: G) -> Int where G.VertexDescriptor == Pair<Int, Int> {
                trace.read("before")
                let origin = Pair(0, 0)
                if enumerate {
                    switch query {
                        case .vertices: return Array(graph.vertices()).count
                        case .edges: return Array(graph.edges()).count
                        case .outgoing: return Array(graph.outgoingEdges(of: origin)).count
                        case .incoming: return Array(graph.incomingEdges(of: origin)).count
                        case .total: return Array(graph.outgoingEdges(of: origin)).count + Array(graph.incomingEdges(of: origin)).count
                    }
                }
                switch query {
                    case .vertices: return graph.vertexCount
                    case .edges: return graph.edgeCount
                    case .outgoing: return graph.outDegree(of: origin)
                    case .incoming: return graph.inDegree(of: origin)
                    case .total: return graph.degree(of: origin)
                }
            }
            switch kind {
                case .strong: return read(left.strongProduct(with: right))
                case .tensor: return read(left.tensorProduct(with: right))
                case .cartesian: return read(left.cartesianProduct(with: right))
                case .lexicographic: return read(left.lexicographicProduct(with: right))
            }
        }

        @Test(arguments: ProductCancellationTests.Kind.allCases, Count.allCases)
        func productCountsStopAtTheCancellingRead(_ kind: ProductCancellationTests.Kind, query: Count) async {
            for a in [false, true] {
                for b in [false, true] {
                    await Self.checkCount(query, in: kind, leftPaired: a, rightPaired: b)
                }
            }
        }

        private static func checkCount(_ query: Count, in kind: ProductCancellationTests.Kind, leftPaired: Bool, rightPaired: Bool) async {
            let baseline = Trace()
            let first = Loop(name: "a", paired: leftPaired, trace: baseline)
            let second = Loop(name: "b", paired: rightPaired, trace: baseline)
            let normal = count(query, in: kind, left: first, right: second, trace: baseline)
            let calls = baseline.calls
            let expected = count(query, in: kind, left: first, right: second, trace: baseline, enumerate: true)
            #expect(normal == expected)
            await Task {
                let trace = Trace(stop: 1)
                let a = Loop(name: "a", paired: leftPaired, trace: trace)
                let b = Loop(name: "b", paired: rightPaired, trace: trace)
                let result = Self.count(query, in: kind, left: a, right: b, trace: trace)
                #expect(result == normal)
                #expect(trace.calls == calls)
            }.value
            #expect(calls.count > 1)
            for stop in 1 ... calls.count {
                for left in [false, true] {
                    await Task {
                        let trace = Trace(stop: stop)
                        let a = Loop(name: "a", paired: leftPaired, trace: trace)
                        let b = Loop(name: "b", paired: rightPaired, trace: trace)
                        #expect(throws: CancellationError.self) {
                            try (left ? a : b).withTaskCancellation { view in
                                let result =
                                    left
                                    ? Self.count(query, in: kind, left: view, right: b, trace: trace)
                                    : Self.count(query, in: kind, left: a, right: view, trace: trace)
                                #expect(result == 0)
                            }
                        }
                        #expect(trace.calls == Array(calls.prefix(stop)))
                    }.value
                }
            }
        }
    }
#endif
