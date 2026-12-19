import Graphs
import Testing

struct PairedPredecessorTests {
    private final class Input: BidirectionalGraph, VertexListGraph, EdgeListGraph {
        let arcs = [(0, 1), (0, 1), (2, 1), (0, 2), (1, 3), (3, 2), (4, 5)]
        var opened: [String] = []
        func vertices() -> Range<Int> { 0 ..< 6 }
        func edges() -> Range<Int> { arcs.indices }
        func source(of edge: Int) -> Int? { arcs[edge].0 }
        func destination(of edge: Int) -> Int? { arcs[edge].1 }

        func outgoingEdges(of vertex: Int) -> [Int] {
            let key = "out \(vertex)"
            defer { opened.append(key) }
            return opened.contains(key) ? [] : arcs.indices.filter { arcs[$0].0 == vertex }
        }

        func incomingEdges(of vertex: Int) -> [Int] {
            let key = "in \(vertex)"
            defer { opened.append(key) }
            return opened.contains(key) ? [] : arcs.indices.reversed().filter { arcs[$0].1 == vertex }
        }
    }

    private typealias Edge = UndirectedGraphView<Input>.EdgeDescriptor

    @Test(arguments: ["plain", "filtered", "selected"])
    func discoveryLimitStopsInsideTheFirstRow(mode: String) {
        let input = Input()
        let links = input.undirected()
        var examined: [Int] = []
        func check<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == Edge {
            let saved = graph.shortestPaths(from: 0, using: .bfs().stoppingAfterDiscovering(2).recordingAllPredecessors())
            #expect(!saved.isComplete)
            #expect(saved.predecessors.isEmpty && saved.distances.isEmpty)
            #expect(input.opened == ["out 0"])
        }
        switch mode {
            case "filtered":
                check(
                    links.filterEdges {
                        examined.append($0.base)
                        return true
                    }
                )
                #expect(Set(examined) == [0])
            case "selected": check(links.induced(by: 0 ..< 6))
            default: check(links)
        }
    }

    @Test(arguments: ["filterThenSelect", "selectThenFilter", "reverseInside", "reverseOutside", "nested", "checked"])
    func discoveryStopsAtTheFirstVisibleEdgeThroughNestedSelections(mode: String) throws {
        let input = Input()
        let links = input.undirected()
        var examined: [Int] = []
        let filtered = links.filterEdges {
            examined.append($0.base)
            return $0.base != 0
        }
        let selected = links.induced(by: 0 ..< 6)
        func check<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == Edge {
            let saved = graph.shortestPaths(from: 0, using: .bfs().stoppingAfterDiscovering(2).recordingAllPredecessors())
            #expect(!saved.isComplete)
            #expect(saved.predecessors.isEmpty && saved.distances.isEmpty)
            #expect(input.opened == ["out 0"])
            #expect(Set(examined) == [0, 1])
        }
        switch mode {
            case "filterThenSelect": check(filtered.induced(by: 0 ..< 6))
            case "selectThenFilter":
                check(
                    selected.filterEdges {
                        examined.append($0.base)
                        return $0.base != 0
                    }
                )
            case "reverseInside": check(filtered.reversed().induced(by: 0 ..< 6))
            case "reverseOutside": check(filtered.induced(by: 0 ..< 6).reversed())
            case "checked": try filtered.induced(by: 0 ..< 6).withTaskCancellation { check($0) }
            default: check(filtered.induced(by: 0 ..< 6).induced(by: [0, 1, 2]))
        }
    }

    @Test(arguments: ["plain", "filtered", "selected", "sorted", "bounded"])
    func anotherSearchCanSaveTheReversedPaths(mode: String) throws {
        let input = Input()
        let links = input.undirected()
        func check<G: BidirectionalGraph & VertexListGraph & EdgeListGraph>(_ graph: G) throws
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Edge {
            let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
            let paths = try #require(saved.predecessorSubgraph(to: 3, in: graph))
            let reverse = paths.reversed()
            let back = reverse.shortestPaths(from: 3, using: .bfs().recordingAllPredecessors())
            #expect(input.opened.count == 8)
            let result = try #require(back.predecessorSubgraph(to: 0, in: reverse))
            #expect(result.outgoingEdges(of: 3).map(\.base) == [5, 4])
            #expect(result.incomingEdges(of: 0).map(\.base) == (mode == "sorted" ? [3, 1, 0] : [0, 1, 3]))
            #expect(result.edges().map(\.base).sorted() == [0, 1, 3, 4, 5])
            #expect(result.reversed().reachableVertices(from: 0) == [0, 1, 2, 3])
            #expect(input.opened.count == 8)
        }
        let selected = links.induced(by: [1, 3, 2, 0, 5, 4])
        switch mode {
            case "filtered": try check(links.filterEdges { $0.base != 2 })
            case "selected": try check(selected)
            case "sorted": try check(selected.orderingOutgoingEdges { $0.base > $1.base })
            case "bounded": try check(links.memoized(capacity: 1))
            default: try check(links)
        }
    }

    @Test func aReversedSearchResumesThePrefixRetainedAfterCheckingSymmetry() throws {
        let input = Input()
        let graph = input.undirected().filterEdges { !$0.flipped }
        #expect(!graph.exposesBothIncidences)
        #expect(graph.outgoingEdges(of: 1).first(where: { _ in true })?.base == 4)
        let reverse = graph.reversed()
        let saved = reverse.shortestPaths(from: 3, using: .bfs().recordingAllPredecessors())
        let paths = try #require(saved.predecessorSubgraph(to: 0, in: reverse))
        #expect(paths.outgoingEdges(of: 1).map(\.base) == [1, 0])
        #expect(paths.incomingEdges(of: 0).map(\.base) == [0, 1])
        #expect(input.opened.filter { $0 == "out 1" }.count == 1)
    }

    @Test(arguments: [false, true])
    func reversingASortStreamsTheUnsortedSide(filtered: Bool) {
        let input = Input()
        let links = input.undirected()
        var comparisons = 0
        func check<G: BidirectionalGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == Edge {
            let reverse = graph.orderingOutgoingEdges { left, right in
                comparisons += 1
                return left.base < right.base
            }.reversed()
            let saved = reverse.shortestPaths(from: 0, using: .bfs().stoppingAfterDiscovering(2).recordingAllPredecessors())
            #expect(!saved.isComplete)
            #expect(saved.predecessors.isEmpty && saved.distances.isEmpty)
            #expect(input.opened == ["out 0"])
            #expect(comparisons == 0)
        }
        if filtered { check(links.filterEdges { $0.base != 0 }) } else { check(links) }
    }

    @Test func aReversedSortComparesOnlyVisiblePredecessors() throws {
        let input = Input()
        var compared: Set<Int> = []
        let graph = input.undirected().filterEdges { $0.base != 2 }.orderingOutgoingEdges { a, b in
            compared.insert(a.base)
            compared.insert(b.base)
            return a.base < b.base
        }.reversed()
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let paths = try #require(saved.predecessorSubgraph(to: 3, in: graph))
        #expect(paths.incomingEdges(of: 3).map(\.base) == [4, 5])
        #expect(compared == [0, 1, 4, 5])
        #expect(input.opened.count == 8)
    }

    @Test func reversingASortedSelectionKeepsItsIncomingSort() throws {
        let input = Input()
        let graph = input.undirected().induced(by: [1, 3, 2, 0, 5, 4]).orderingOutgoingEdges { $0.base < $1.base }.reversed()
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let paths = try #require(saved.predecessorSubgraph(to: 3, in: graph))
        #expect(paths.incomingEdges(of: 3).map(\.base) == [4, 5])
        #expect(paths.edges().map(\.base) == [4, 5, 0, 1, 3])
        #expect(paths.edgeCount == 5)
        #expect(input.opened.count == 8)
    }

    @Test func savingDirectionsDoesNotRetestHiddenIncidences() {
        let input = Input()
        var hidden: [Int] = []
        let graph = input.undirected().filterEdges { edge in
            if edge.flipped { hidden.append(edge.base) }
            return !edge.flipped
        }
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        #expect(saved.isComplete)
        #expect(hidden.sorted() == [0, 1, 2, 3, 4, 5])
    }

    @Test func listingSavedEdgesChecksOnlyTheirEndpoints() throws {
        let input = Input()
        let graph = input.undirected().filterEdges { !$0.flipped }
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        for destination in [0, 2, 3] {
            let paths = try #require(saved.predecessorSubgraph(to: destination, in: graph))
            var checks = 0
            let narrowed = paths.filterVertices { _ in
                checks += 1
                return true
            }
            let expected: [Int] =
                switch destination {
                    case 0: []
                    case 2: [3]
                    default: [0, 1, 4]
                }
            #expect(narrowed.edges().map(\.base) == expected)
            #expect(checks <= 2 * expected.count)
        }
        #expect(input.opened.count == 8)
    }

    @Test func directionalFiltersKeepTheVisibleIncomingOrientation() throws {
        let input = Input()
        let graph = input.undirected().filterEdges { !$0.flipped }
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let paths = try #require(saved.predecessorSubgraph(to: 3, in: graph))
        #expect(paths.incomingEdges(of: 3).map(\.base) == [4])
        #expect(paths.reversed().reachableVertices(from: 3) == [0, 1, 3])
        #expect(paths.edges().map(\.base) == [0, 1, 4])
        #expect(input.opened.count == 8)
    }

    @Test func checkingSymmetryDoesNotConsumeSavedRoads() throws {
        let input = Input()
        let graph = input.undirected().induced(by: [1, 3, 2, 0, 5, 4])
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let paths = try #require(saved.predecessorSubgraph(to: 3, in: graph))
        let opened = input.opened
        let narrowed = paths.filterEdges { $0.base != 1 }
        #expect(!narrowed.exposesBothIncidences)
        #expect(narrowed.edgeCount == 4)
        #expect(narrowed.edges().map(\.base) == [4, 5, 0, 3])
        #expect(paths.edges().map(\.base) == [4, 5, 0, 1, 3])
        #expect(input.opened == opened)
    }

    @Test(arguments: [false, true])
    func aSecondSearchKeepsAllThreeOrdersOnSavedRoads(cached: Bool) throws {
        let input = Input()
        let graph = input.undirected().induced(by: [1, 3, 2, 0, 5, 4]).orderingOutgoingEdges { $0.base > $1.base }
        let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        let paths = try #require(saved.predecessorSubgraph(to: 3, in: graph))
        func check<G: BidirectionalGraph & VertexListGraph & EdgeListGraph>(_ view: G) throws
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Edge {
            let again = view.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
            let other = try #require(again.predecessorSubgraph(to: 1, in: view))
            #expect(other.outgoingEdges(of: 0).map(\.base) == [1, 0])
            #expect(other.incomingEdges(of: 1).map(\.base) == [1, 0])
            #expect(other.edges().map(\.base) == [0, 1])
            #expect(input.opened.sorted() == (0 ..< 4).flatMap { ["in \($0)", "out \($0)"] }.sorted())
        }
        if cached { try check(paths.memoized()) } else { try check(paths) }
    }

    @Test(arguments: ["plain", "ordered", "selected", "selectedReversed", "sorted", "sortedFiltered", "filtered", "reversed", "bounded"])
    func reverseTravelUsesTheSavedDirections(mode: String) throws {
        let input = Input()
        let links = input.undirected()
        func check<G: BidirectionalGraph & VertexListGraph & EdgeListGraph>(_ graph: G) throws
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Edge {
            let saved = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
            let paths = try #require(saved.predecessorSubgraph(to: 3, in: graph))
            #expect(paths.incomingEdges(of: 3).map(\.base) == [5, 4])
            #expect(paths.inDegree(of: 3) == 2)
            #expect(paths.reversed().reachableVertices(from: 3) == [0, 1, 2, 3])
            #expect(paths.filterVertices { $0 != 2 }.reversed().reachableVertices(from: 3) == [0, 1, 3])
            let other = try #require(saved.predecessorSubgraph(to: 1, in: graph))
            #expect(other.reversed().outgoingEdges(of: 1).map(\.base) == [1, 0])
            #expect(other.outgoingEdges(of: 0).map(\.base) == (["sorted", "sortedFiltered", "ordered"].contains(mode) ? [1, 0] : [0, 1]))
            if ["selected", "selectedReversed", "sorted", "sortedFiltered"].contains(mode) {
                #expect(paths.edges().map(\.base) == [4, 5, 0, 1, 3])
                #expect(paths.edgeCount == 5)
            }
            #expect(input.opened.sorted() == (0 ..< 4).flatMap { ["in \($0)", "out \($0)"] }.sorted())
        }
        switch mode {
            case "ordered": try check(links.orderingOutgoingEdges { $0.base > $1.base })
            case "selected": try check(links.induced(by: [1, 3, 2, 0, 5, 4]))
            case "selectedReversed": try check(links.induced(by: [1, 3, 2, 0, 5, 4]).reversed())
            case "sorted": try check(links.induced(by: [1, 3, 2, 0, 5, 4]).orderingOutgoingEdges { $0.base > $1.base })
            case "sortedFiltered":
                let sorted = links.induced(by: [1, 3, 2, 0, 5, 4]).orderingOutgoingEdges { $0.base > $1.base }
                try check(sorted.filterEdges { $0.base != 2 })
            case "filtered": try check(links.filterEdges { $0.base != 2 })
            case "reversed": try check(links.reversed())
            case "bounded": try check(links.memoized(capacity: 1))
            default: try check(links)
        }
    }
}
