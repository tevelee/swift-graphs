import Graphs
import Testing

struct OrderedEndpointTests {
    private final class Roads: BidirectionalGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var opened: [Int] = []
        var checked: [Int] = []
        var onRead: ((Int) -> Void)?
        var onOpen: (() -> Void)?

        func outgoingEdges(of vertex: Int) -> [Int] {
            opened.append(vertex)
            onOpen?()
            return vertex == 0 ? [0, 1, 2, 3] : []
        }

        func incomingEdges(of vertex: Int) -> [Int] {
            switch vertex {
                case 1: [0, 2]
                case 2: [1]
                case 3: [3]
                default: []
            }
        }

        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? {
            checked.append(edge)
            onRead?(edge)
            return [1, 2, 1, 3][edge]
        }
    }

    @Test(arguments: [false, true], [false, true])
    func repeatedQueriesCheckEachEndpointOnce(reverse: Bool, preload: Bool) {
        let input = Roads()
        let sorted = input.orderingOutgoingEdges(by: >)
        func exercise<G: BidirectionalGraph & EdgeLookupGraph>(_ graph: G)
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            let cache = graph.memoized(capacity: 2)
            let copy = cache
            func lookup(_ target: Int) -> Int? {
                copy.edge(from: reverse ? target : 0, to: reverse ? 0 : target)
            }
            if preload {
                let row = reverse ? cache.incomingEdges(of: 0) : cache.outgoingEdges(of: 0)
                #expect(row == [3, 2, 1, 0])
                #expect(input.checked.isEmpty)
            }
            #expect(lookup(1) == 2)
            #expect(input.checked == [3, 2])
            #expect(lookup(3) == 3)
            #expect(lookup(1) == 2)
            #expect(input.checked == [3, 2])
            for _ in 0 ..< 8 {
                #expect(lookup(9) == nil)
                #expect(lookup(2) == 1)
            }
            #expect(input.checked == [3, 2, 1, 0])
            #expect(input.opened == [0])
            cache.invalidate()
            #expect(lookup(1) == 2)
            #expect(input.checked.suffix(2) == [3, 2])
            #expect(input.opened == [0, 0])
        }
        if reverse { exercise(sorted.reversed()) } else { exercise(sorted) }
    }

    @Test(arguments: [false, true], [false, true])
    func aNestedLookupSharesCompletedEndpoints(reverse: Bool, nestedMiss: Bool) {
        let input = Roads()
        let sorted = input.orderingOutgoingEdges(by: >)
        func exercise<G: BidirectionalGraph & EdgeLookupGraph>(_ graph: G)
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            let cache = graph.memoized(capacity: 1)
            func lookup(_ target: Int) -> Int? {
                cache.edge(from: reverse ? target : 0, to: reverse ? 0 : target)
            }
            input.onRead = { edge in
                guard edge == 2 else { return }
                input.onRead = nil
                if nestedMiss { #expect(lookup(9) == nil) } else { #expect(lookup(3) == 3) }
            }
            #expect(lookup(9) == nil)
            // Only edge 2 is still being resolved when the nested lookup starts.
            let expected = nestedMiss ? [3, 2, 2, 1, 0] : [3, 2, 1, 0]
            #expect(input.checked == expected)
            #expect(lookup(1) == 2)
            #expect(lookup(2) == 1)
            #expect(lookup(9) == nil)
            #expect(input.checked == expected)
            #expect(input.opened == [0])
        }
        if reverse { exercise(sorted.reversed()) } else { exercise(sorted) }
    }

    @Test func aNestedMissKeepsItsProgressWhenTheOuterLookupStops() {
        let input = Roads()
        let graph = input.orderingOutgoingEdges(by: >).memoized()
        input.onRead = { edge in
            guard edge == 2 else { return }
            input.onRead = nil
            #expect(graph.edge(from: 0, to: 9) == nil)
        }
        #expect(graph.edge(from: 0, to: 1) == 2)
        #expect(input.checked == [3, 2, 2, 1, 0])
        #expect(graph.edge(from: 0, to: 2) == 1)
        #expect(graph.edge(from: 0, to: 9) == nil)
        #expect(input.checked == [3, 2, 2, 1, 0])
        #expect(input.opened == [0])
    }

    @MainActor
    @Test func aCancelledEndpointReadKeepsOnlyTheCompletedPrefix() async throws {
        let input = Roads()
        let graph = try input.withTaskCancellation { $0.orderingOutgoingEdges(by: >).memoized() }
        input.onRead = { edge in
            if edge == 2 { withUnsafeCurrentTask { $0?.cancel() } }
        }
        await Task { @MainActor in
            #expect(graph.edge(from: 0, to: 1) == nil)
            #expect(Task.isCancelled)
        }.value
        input.onRead = nil
        #expect(graph.edge(from: 0, to: 1) == 2)
        #expect(input.checked == [3, 2, 2])
        #expect(input.opened == [0])
    }

    @Test func evictionDropsEndpointProgressWithTheRow() {
        let input = Roads()
        let graph = input.orderingOutgoingEdges(by: >).memoized(capacity: 1)
        #expect(graph.edge(from: 0, to: 1) == 2)
        #expect(graph.edge(from: 0, to: 3) == 3)
        #expect(graph.outgoingEdges(of: 1).isEmpty)
        #expect(graph.edge(from: 0, to: 1) == 2)
        #expect(input.opened == [0, 1, 0])
        #expect(input.checked == [3, 2, 3, 2])
    }

    @Test func invalidationDuringLoadKeepsTheReplacementRow() {
        let input = Roads()
        let graph = input.orderingOutgoingEdges(by: >).memoized(capacity: 1)
        input.onOpen = {
            input.onOpen = nil
            graph.invalidate()
            #expect(graph.outgoingEdges(of: 1).isEmpty)
        }
        #expect(graph.edge(from: 0, to: 1) == 2)
        #expect(graph.outgoingEdges(of: 1).isEmpty)
        #expect(graph.edge(from: 0, to: 1) == 2)
        #expect(input.opened == [0, 1, 0])
        #expect(input.checked == [3, 2, 3, 2])
    }
}
