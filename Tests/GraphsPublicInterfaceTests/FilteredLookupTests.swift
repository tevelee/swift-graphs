import Graphs
import Testing

struct FilteredLookupTests {
    final class Rows: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var opened: [Int] = []
        var destinations: [Int] = []
        var cancelAt: Int?
        func outgoingEdges(of vertex: Int) -> [Int] {
            opened.append(vertex)
            return vertex == 0 ? [0, 1, 2, 3, 4] : []
        }
        func outDegree(of vertex: Int) -> Int { vertex == 0 ? 5 : 0 }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? {
            destinations.append(edge)
            if cancelAt == edge { withUnsafeCurrentTask { $0?.cancel() } }
            return [0, 1, 2, 2, 2][edge]
        }
    }

    private func first<G: EdgeLookupGraph>(_ graph: G) -> Int? where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
        graph.edge(from: 0, to: 2)
    }

    @Test(arguments: [false, true])
    func edgeOnlyFiltersRequireBothEndpoints(chained: Bool) {
        struct Partial: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int

            func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [1, 2, 3] : [] }
            func source(of edge: Int) -> Int? { edge == 0 ? nil : 0 }
            func destination(of edge: Int) -> Int? { edge == 1 ? nil : edge }
        }

        var checked: [Int] = []
        let first = Partial().filterEdges { $0 != 2 }
        let view =
            chained
            ? first.filterEdges {
                checked.append($0)
                return true
            } : first
        #expect(view.destination(of: 0) == nil)
        #expect(view.source(of: 1) == nil)
        #expect(view.destination(of: 2) == nil)
        #expect(view.destination(of: 3) == 3)
        #expect(checked == (chained ? [3] : []))
        #expect(view.filterVertices { $0 != 3 }.source(of: 3) == nil)
    }

    @Test(arguments: [false, true])
    func visitsEachCandidateOnce(chained: Bool) {
        let input = Rows()
        var checked: [Int] = []
        let view = input.filterEdges { edge in
            checked.append(edge)
            return edge != 2
        }
        let query = chained ? view.filterEdges { $0 != 1 } : view
        #expect(first(query) == 3)
        #expect(input.opened == [0])
        #expect(checked == [0, 1, 2, 3])
        #expect(input.destinations == [0, 1, 3])
    }

    @Test(arguments: [0, 2])
    func hiddenEndpointNeedsNoRow(hidden: Int) {
        let input = Rows()
        #expect(first(input.filterVertices { $0 != hidden }) == nil)
        #expect(input.opened.isEmpty)
    }

    @Test(arguments: [true, false], [true, false])
    func interruptedMatchIsNotReturned(inPolicy: Bool, chained: Bool) async {
        await Task {
            let input = Rows()
            if !inPolicy { input.cancelAt = 2 }
            let completed = try? input.withTaskCancellation { graph in
                let filtered = graph.filterEdges { edge in
                    #expect(!Task.isCancelled)
                    if inPolicy && edge == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                    return true
                }
                let query =
                    chained
                    ? filtered.filterEdges { _ in
                        #expect(!Task.isCancelled)
                        return true
                    } : filtered
                #expect(first(query) == nil)
                #expect(input.destinations == (inPolicy ? [0, 1] : [0, 1, 2]))
                return true
            }
            #expect(completed == nil)
        }.value
    }

    @Test(arguments: [false, true])
    func cancellingTheSourceCheckSkipsLaterVertexRules(combined: Bool) async {
        await Task {
            let input = Rows()
            let completed = try? input.withTaskCancellation { graph in
                let base = graph.filterVertices { _ in
                    withUnsafeCurrentTask { $0?.cancel() }
                    return true
                }
                var calls = 0
                let rule: (Int) -> Bool = { _ in
                    calls += 1
                    return true
                }
                let view = combined ? base.filtered(includeVertex: rule, includeEdge: nil) : base.filterVertices(where: rule)
                #expect(first(view) == nil)
                #expect(calls == 0)
                #expect(input.opened.isEmpty)
                return true
            }
            #expect(completed == nil)
        }.value
    }

    @Test func lookupAgreesWithVisibleRowsForAllMasks() {
        let input = Rows()
        let targets = [0, 1, 2, 2, 2]
        for vertices in 0 ..< 8 {
            for edges in 0 ..< 32 {
                func visible(_ vertex: Int) -> Bool { vertices & (1 << vertex) != 0 }
                func allowed(_ edge: Int) -> Bool { edges & (1 << edge) != 0 }
                let view = input.filterVertices(where: visible).filterEdges(where: allowed)
                for target in 0 ... 2 {
                    let expected = targets.indices.filter { visible(0) && visible(target) && allowed($0) && targets[$0] == target }
                    #expect(view.edge(from: 0, to: target) == expected.first)
                    #expect(matches(view, to: target) == expected)
                }
            }
        }
    }
}

extension FilteredLookupTests {
    @Test(arguments: [false, true])
    func aSecondEdgeRuleDoesNotResolveTheDestinationTwice(wrapped: Bool) throws {
        let input = Rows()
        let inner = input.filterEdges { $0 != 1 }
        if wrapped {
            try inner.withTaskCancellation { graph in
                #expect(Array(graph.filterEdges { $0 != 2 }.outgoingEdges(of: 0)) == [0, 3, 4])
            }
        } else {
            #expect(Array(inner.filterEdges { $0 != 2 }.outgoingEdges(of: 0)) == [0, 3, 4])
        }
        #expect(input.destinations == [0, 2, 3, 4])
    }
}

extension FilteredLookupTests {
    private func matches<G: IncidenceGraph & EdgeLookupGraph>(_ graph: G, to destination: Int) -> [Int]
    where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
        graph.edges(from: 0, to: destination)
    }

    @Test(arguments: [false, true])
    func hiddenDestinationSkipsSortingASinglePassRow(first: Bool) {
        final class Stream: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var opened = 0

            func outgoingEdges(of vertex: Int) -> [Int] {
                opened += 1
                return opened == 1 && vertex == 0 ? [4, 3, 2, 1] : []
            }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { edge == 3 ? 1 : 2 }
        }

        let input = Stream()
        var comparisons = 0
        let view = input.filterVertices { $0 != 1 }.orderingOutgoingEdges {
            comparisons += 1
            return $0 < $1
        }
        if first {
            #expect(view.edge(from: 0, to: 1) == nil)
        } else {
            #expect(view.edges(from: 0, to: 1).isEmpty)
        }
        #expect(input.opened == 0)
        #expect(comparisons == 0)
        if first {
            #expect(view.edge(from: 0, to: 2) == 1)
        } else {
            #expect(view.edges(from: 0, to: 2) == [1, 2, 4])
        }
        #expect(input.opened == 1)
    }

    @Test func cancellingTheDestinationCheckSkipsTheSort() async {
        await Task {
            let input = Rows()
            let sorted = input.filterVertices { vertex in
                if vertex == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }.orderingOutgoingEdges(by: <)
            let completed: Void? = try? sorted.withTaskCancellation { graph in
                #expect(graph.edges(from: 0, to: 2).isEmpty)
            }
            #expect(completed == nil)
            #expect(input.opened.isEmpty)
        }.value
    }

    @Test func hiddenDestinationLeavesASinglePassRowUnread() {
        struct Stream: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            let row = AnyIterator([1, 2, 3].makeIterator())
            func outgoingEdges(of vertex: Int) -> AnyIterator<Int> { row }
            func outDegree(of vertex: Int) -> Int { 3 }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { edge == 1 ? 1 : 2 }
        }

        let graph = Stream().filterVertices { $0 != 1 }
        #expect(matches(graph, to: 1).isEmpty)
        #expect(matches(graph, to: 2) == [2, 3])
    }

    @Test(arguments: [false, true])
    func allMatchesCheckEachCandidateOnce(chained: Bool) {
        let input = Rows()
        var checked: [Int] = []
        let view = input.filterEdges { edge in
            checked.append(edge)
            return edge != 2
        }
        let query = chained ? view.filterEdges { $0 != 1 } : view
        #expect(matches(query, to: 2) == [3, 4])
        #expect(input.opened == [0])
        #expect(checked == [0, 1, 2, 3, 4])
        #expect(input.destinations == [0, 1, 3, 4])
    }

    @Test func allMatchesSkipRowsOutsideTheInducedSubgraph() {
        let input = Rows()
        let graph = input.induced(by: [0, 2])
        #expect(matches(graph, to: 1).isEmpty)
        #expect(input.opened.isEmpty)
        #expect(matches(graph, to: 2) == [2, 3, 4])
        #expect(input.opened == [0])
        #expect(input.destinations == [0, 1, 2, 3, 4])
    }
}

extension FilteredLookupTests {
    @Test func reversedLookupReadsTheIncomingRowInOrder() {
        let roads = WeightedGraph<Int, Int> {
            (0, 1, 7)
            (2, 1, 9)
            (0, 1, 3)
            (0, 1, 5)
            (1, 0, 2)
        }
        var checked: [Int] = []
        let graph = roads.filterEdges { edge in
            checked.append(roads[edge])
            return roads[edge] != 3
        }.reversed()
        let weights = graph.edges(from: 1, to: 0).map { roads[$0] }
        #expect(weights == [7, 5])
        #expect(checked == roads.incomingEdges(of: 1).map { roads[$0] })
    }

    @Test func filteredLookupOnlyNeedsEquatableVertices() {
        struct Stop: Equatable { let id: Int }
        struct Route: IncidenceGraph {
            typealias VertexDescriptor = Stop
            typealias EdgeDescriptor = Int
            func outgoingEdges(of vertex: Stop) -> [Int] { vertex.id == 0 ? [1, 2, 1] : [] }
            func source(of edge: Int) -> Stop? { Stop(id: 0) }
            func destination(of edge: Int) -> Stop? { Stop(id: edge) }
        }

        var checked: [Int] = []
        let view = Route().filterEdges { edge in
            checked.append(edge)
            return true
        }
        #expect(view.edges(from: Stop(id: 0), to: Stop(id: 1)) == [1, 1])
        #expect(checked == [1, 2, 1])
    }

    @Test(arguments: [false, true])
    func cancellingAllMatchesDiscardsEarlierMatches(wrapped: Bool) async {
        await Task {
            let input = Rows()
            input.cancelAt = 3
            if wrapped {
                let completed: Void? = try? input.filterEdges { _ in true }.withTaskCancellation { graph in
                    #expect(matches(graph, to: 2).isEmpty)
                }
                #expect(completed == nil)
            } else {
                let completed: Void? = try? input.withTaskCancellation { graph in
                    #expect(matches(graph.filterEdges { _ in true }, to: 2).isEmpty)
                }
                #expect(completed == nil)
            }
            #expect(input.destinations == [0, 1, 2, 3])
        }.value
    }
}
