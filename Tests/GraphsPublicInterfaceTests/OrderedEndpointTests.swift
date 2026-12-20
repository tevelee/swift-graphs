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

    private final class Stop: Hashable {
        let id: Int
        var onCompare: (() -> Void)?

        init(_ id: Int) { self.id = id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }
        static func == (lhs: Stop, rhs: Stop) -> Bool {
            lhs.onCompare?()
            rhs.onCompare?()
            return lhs.id == rhs.id
        }
    }

    private final class Route: IncidenceGraph {
        typealias VertexDescriptor = Stop
        typealias EdgeDescriptor = Int
        var stops = (0 ... 129).map(Stop.init)
        var reads: [Int] = []
        var width = 128

        func outgoingEdges(of vertex: Stop) -> [Int] { vertex.id == 0 ? Array(1 ... width) : [] }
        func source(of edge: Int) -> Stop? { stops[0] }
        func destination(of edge: Int) -> Stop? {
            reads.append(edge)
            return stops[edge]
        }
    }

    @Test func repeatedMatchSkipsEarlierComparisonsUntilInvalidation() {
        let route = Route()
        let stops = route.stops
        let graph = route.orderingOutgoingEdges(by: <).memoized()
        #expect(graph.edge(from: stops[0], to: stops[128]) == 128)
        var comparisons = 0
        stops[1].onCompare = { comparisons += 1 }
        #expect(graph.edge(from: stops[0], to: stops[128]) == 128)
        #expect(comparisons == 0)
        #expect(route.reads == Array(1 ... 128))
        graph.invalidate()
        #expect(graph.edge(from: stops[0], to: stops[128]) == 128)
        #expect(comparisons == 1)
    }

    @Test(arguments: [8, 128, 129])
    func invalidationReleasesQueriedEndpoints(width: Int) {
        let route = Route()
        route.width = width
        let graph = route.orderingOutgoingEdges(by: <).memoized()
        let cached = { [weak stop = route.stops[2]] in stop }
        let untouched = { [weak stop = route.stops[3]] in stop }
        #expect(graph.edge(from: route.stops[0], to: route.stops[2]) == 2)
        route.stops.removeAll()
        #expect(cached() != nil)
        #expect(untouched() == nil)
        graph.invalidate()
        #expect(cached() == nil)
    }

    @Test func advancingTargetChecksThePreviousMatchOnlyOnce() {
        let route = Route()
        let stops = route.stops
        let graph = route.orderingOutgoingEdges(by: <).memoized()
        #expect(graph.edge(from: stops[0], to: stops[2]) == 2)
        var comparisons = 0
        stops[2].onCompare = { comparisons += 1 }
        #expect(graph.edge(from: stops[0], to: stops[3]) == 3)
        #expect(comparisons == 1)
        #expect(route.reads == [1, 2, 3])
        #expect(graph.edge(from: stops[0], to: stops[1]) == 1)
        #expect(graph.edge(from: stops[0], to: stops[3]) == 3)
        #expect(route.reads == [1, 2, 3])
    }

    @Test func comparingTheRememberedTargetCanFindAnotherMatch() {
        let route = Route()
        let stops = route.stops
        let graph = route.orderingOutgoingEdges(by: <).memoized()
        #expect(graph.edge(from: stops[0], to: stops[2]) == 2)
        stops[2].onCompare = {
            stops[2].onCompare = nil
            #expect(graph.edge(from: stops[0], to: stops[128]) == 128)
        }
        #expect(graph.edge(from: stops[0], to: stops[2]) == 2)
        #expect(stops[2].onCompare == nil)
        #expect(graph.edge(from: stops[0], to: stops[128]) == 128)
        #expect(route.reads == Array(1 ... 128))
    }

    @Test func aLaterParallelEdgeCannotReplaceTheFirstMatch() {
        let input = Roads()
        let graph = input.orderingOutgoingEdges(by: >).memoized()
        #expect(graph.edge(from: 0, to: 1) == 2)
        #expect(graph.edge(from: 0, to: 9) == nil)
        #expect(graph.edge(from: 0, to: 1) == 2)
        #expect(graph.edge(from: 0, to: 2) == 1)
        #expect(graph.edge(from: 0, to: 1) == 2)
        #expect(graph.edge(from: 0, to: 1) == 2)
        #expect(input.checked == [3, 2, 1, 0])
    }

    @Test(arguments: [8, 128, 129])
    func comparingAKnownEndpointCanExtendTheSameRow(width: Int) {
        let route = Route()
        route.width = width
        let stops = route.stops
        let graph = route.orderingOutgoingEdges(by: <).memoized()
        #expect(graph.edge(from: stops[0], to: stops[2]) == 2)
        // Comparing the first cached endpoint grows the prefix to the end of the row.
        stops[1].onCompare = {
            stops[1].onCompare = nil
            #expect(graph.edge(from: stops[0], to: stops[width]) == width)
        }
        #expect(graph.edge(from: stops[0], to: stops[3]) == 3)
        #expect(route.reads == Array(1 ... width))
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

    @MainActor
    @Test(arguments: [false, true])
    func cancellingAnEndpointComparisonKeepsOnlyPreviouslyCompletedReads(warm: Bool) async throws {
        let route = Route()
        let stops = route.stops
        let graph = try route.withTaskCancellation { $0.orderingOutgoingEdges(by: <).memoized() }
        if warm { #expect(graph.edge(from: stops[0], to: stops[1]) == 1) }
        stops[1].onCompare = {
            stops[1].onCompare = nil
            withUnsafeCurrentTask { $0?.cancel() }
        }
        await Task { @MainActor in
            #expect(graph.edge(from: stops[0], to: stops[1]) == nil)
            #expect(Task.isCancelled)
        }.value
        #expect(route.reads == [1])
        #expect(graph.edge(from: stops[0], to: stops[2]) == 2)
        #expect(route.reads == (warm ? [1, 2] : [1, 1, 2]))
    }

    @MainActor
    @Test func anOrdinaryLookupCanExtendItsPrefixInACancelledTask() async {
        let input = Roads()
        let graph = input.orderingOutgoingEdges(by: >).memoized()
        #expect(graph.edge(from: 0, to: 3) == 3)
        await Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(graph.edge(from: 0, to: 1) == 2)
            #expect(graph.edge(from: 0, to: 3) == 3)
        }.value
        #expect(input.checked == [3, 2])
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

extension OrderedEndpointTests {
    @Test func stringKeysKeepParallelEdgesDistinctInBothDirections() throws {
        let start = "South railway station"
        let end = "North"
        let routes = WeightedGraph<String, Int> {
            (start, end, 12)
            (end, start, 8)
            (start, end, 5)
        }
        let outbound = try #require(routes.edges(from: start, to: end).last)
        let inbound = try #require(routes.edge(from: end, to: start))
        let open = routes.filterEdges { routes[$0] < 10 }
        let direct = open.memoized(capacity: 1)
        let reversed = open.reversed().memoized(capacity: 1)
        for _ in 0 ..< 2 {
            #expect(direct.edge(from: start, to: end) == outbound)
            #expect(reversed.edge(from: end, to: start) == outbound)
            #expect(direct.outgoingEdges(of: start) == [outbound])
            #expect(reversed.incomingEdges(of: start) == [outbound])
            #expect(direct.edge(from: start, to: end) == outbound)
            #expect(reversed.edge(from: end, to: start) == outbound)
            #expect(direct.edge(from: end, to: start) == inbound)
            #expect(reversed.edge(from: start, to: end) == inbound)
        }
    }
}

extension OrderedEndpointTests {
    @Test(arguments: [8, 128, 129])
    func advancingIntegerTargetsKeepTheFirstMatchWhenOrderChanges(width: Int) throws {
        let destinations = [Int.min, -3, 5, 2, 5, Int.max, 7, Int.max] + Array(8 ..< width)
        let input = WeightedGraph<Int, Int> {
            for (position, destination) in destinations.enumerated() {
                (0, destination, position)
            }
        }
        let graph = input.orderingOutgoingEdges { input[$0] < input[$1] }.memoized()
        for target in [Int.min, -3, 5, 2, 5, 7, Int.max, 2] {
            let edge = try #require(graph.edge(from: 0, to: target))
            #expect(input[edge] == destinations.firstIndex(of: target))
        }
        #expect(graph.edge(from: 0, to: -1) == nil)
        let maximum = try #require(graph.edge(from: 0, to: Int.max))
        #expect(input[maximum] == 5)
    }
}
