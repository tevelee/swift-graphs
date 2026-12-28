import Graphs
import Testing

struct InterruptedRowProducerTests {
    enum Stop: CaseIterable {
        case provider, iterator, first, middle, last, end

        var pulledCount: Int {
            switch self {
                case .provider, .iterator: return 0
                case .first: return 1
                case .middle: return 3
                case .last, .end: return 6
            }
        }
    }

    private final class Input: IncidenceGraph, Sequence {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var opened = 0
        var pulled: [Int] = []
        var made = 0
        var finished = 0
        let stop: Stop

        init(stop: Stop) { self.stop = stop }

        func outgoingEdges(of vertex: Int) -> Input {
            opened += 1
            if stop == .provider { withUnsafeCurrentTask { $0?.cancel() } }
            return self
        }

        func makeIterator() -> AnyIterator<Int> {
            made += 1
            if stop == .iterator { withUnsafeCurrentTask { $0?.cancel() } }
            var iterator = (0 ..< 6).makeIterator()
            return AnyIterator { [self] in
                guard opened == 1, made == 1 else { return nil }
                guard let edge = iterator.next() else {
                    finished += 1
                    if stop == .end { withUnsafeCurrentTask { $0?.cancel() } }
                    return nil
                }
                pulled.append(edge)
                if stop != .end && pulled.count == stop.pulledCount { withUnsafeCurrentTask { $0?.cancel() } }
                return edge
            }
        }

        func outDegree(of vertex: Int) -> Int { vertex == 0 ? 6 : 0 }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { edge + 1 }
    }

    @MainActor
    @Test(arguments: Stop.allCases, [false, true])
    func cancellingWhileProducingAnEdgeKeepsTheEntireInput(stop: Stop, sorted: Bool) async throws {
        let input = Input(stop: stop)
        let checked = try input.withTaskCancellation { $0 }
        func check<G: IncidenceGraph & EdgeLookupGraph>(_ graph: G, expected: [Int]) async
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            await Task { @MainActor in
                #expect(graph.edge(from: 0, to: 7) == nil)
                #expect(Task.isCancelled)
            }.value
            #expect(input.made == (stop == .provider ? 0 : 1))
            #expect(input.pulled == Array(0 ..< stop.pulledCount))
            #expect(Array(graph.outgoingEdges(of: 0)) == expected)
            for edge in expected { #expect(graph.edge(from: 0, to: edge + 1) == edge) }
            #expect(input.made == 1)
            #expect(input.finished == 1)
            #expect(input.opened == 1)
            #expect(input.pulled == Array(0 ... 5))
        }
        if sorted {
            await check(checked.orderingOutgoingEdges(by: >).memoized(), expected: [5, 4, 3, 2, 1, 0])
        } else {
            await check(checked.filterEdges { _ in true }.memoized(capacity: 1), expected: [0, 1, 2, 3, 4, 5])
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
        @MainActor
        @Test(arguments: Stop.allCases, [false, true])
        func expandedRowsRetryTheInterruptedStep(stop: Stop, lookupFirst: Bool) async throws {
            let input = Input(stop: stop)
            let checked = try input.withTaskCancellation { $0 }
            var transitions: [Int] = []
            let view = checked.expanded(initialState: 0) { state, edge in
                transitions.append(edge)
                return state + 1
            }
            let start = view.start(at: 0)
            let graph = view.memoized(capacity: 1)
            await Task { @MainActor in
                if lookupFirst {
                    #expect(graph.edge(from: start, to: .init(vertex: 7, state: 1)) == nil)
                } else {
                    #expect(graph.outgoingEdges(of: start).isEmpty)
                }
                #expect(Task.isCancelled)
            }.value
            #expect(input.pulled == Array(0 ..< stop.pulledCount))
            #expect(graph.edge(from: start, to: .init(vertex: 6, state: 1))?.edge == 5)
            #expect(graph.outgoingEdges(of: start).map(\.edge) == Array(0 ... 5))
            #expect(input.opened == 1)
            #expect(input.made == 1)
            #expect(input.finished == 1)
            #expect(input.pulled == Array(0 ... 5))
            #expect(transitions == Array(0 ... 5))
        }
    #endif
}
