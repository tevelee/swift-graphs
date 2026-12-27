import Graphs
import Testing

struct EdgeMembershipTests {
    private func members<G: EdgeListGraph>(_ graph: G, of candidates: [G.EdgeDescriptor]) -> [Bool]
    where G.EdgeDescriptor: Equatable {
        candidates.map(graph.contains(edge:))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        @Test func gridEdgeMembershipDoesNotRequireEnumeration() {
            let row = GridGraph(width: .max, height: 1, allowedDirections: [.right])
            let a = GridGraph.Vertex(x: Int.max - 2, y: 0)
            let b = GridGraph.Vertex(x: Int.max - 1, y: 0)
            let last = GridGraph.Edge(source: a, destination: b)
            let back = GridGraph.Edge(source: b, destination: a)
            // Check the Sequence customization directly so a fallback to scanning fails immediately.
            #expect(row.edges()._customContainsEquatableElement(last) == true)
            #expect(row.edges()._customContainsEquatableElement(back) == false)
            let links = row.undirected().edges()
            #expect(links._customContainsEquatableElement(.init(base: last, flipped: false)) == true)
            #expect(links._customContainsEquatableElement(.init(base: last, flipped: true)) == false)
        }

        @Test func gridMembershipMatchesEnumerationForEveryDirectionSet() throws {
            let directions = GridDirection.allCases
            let cells =
                Array(GridGraph(width: 2, height: 2).vertices()) + [
                    GridGraph.Vertex(x: .min, y: 0), GridGraph.Vertex(x: 0, y: .max),
                ]
            let candidates = cells.flatMap { source in
                cells.map { GridGraph.Edge(source: source, destination: $0) }
            }
            for mask in 0 ..< (1 << directions.count) {
                let allowed = UniqueElements(directions.indices.compactMap { mask & (1 << $0) == 0 ? nil : directions[$0] })
                let grid = GridGraph(width: 2, height: 2, allowedDirections: allowed)
                let listed = Set(grid.edges())
                let expected = candidates.map(listed.contains)
                #expect(members(grid, of: candidates) == expected)
                try grid.withTaskCancellation { checked in
                    #expect(members(checked, of: candidates) == expected)
                }
            }
        }
    #endif

    private final class Line: BidirectionalGraph, EdgeListGraph, Sequence {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var scans = 0
        var lookups = 0
        var interrupt = false
        var edgeCount: Int { 4 }
        func edges() -> Line { self }
        func source(of edge: Int) -> Int? { edge }
        func destination(of edge: Int) -> Int? { edge + 1 }
        func outgoingEdges(of vertex: Int) -> [Int] { (0 ..< edgeCount).contains(vertex) ? [vertex] : [] }
        func incomingEdges(of vertex: Int) -> [Int] { (1 ... edgeCount).contains(vertex) ? [vertex - 1] : [] }
        func makeIterator() -> Range<Int>.Iterator {
            scans += 1
            return (0 ..< edgeCount).makeIterator()
        }
        func _customContainsEquatableElement(_ edge: Int) -> Bool? {
            lookups += 1
            if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
            return (0 ..< edgeCount).contains(edge)
        }
    }

    @Test func undirectedMembershipUsesTheBaseLookupForEitherDirection() throws {
        let line = Line()
        let paths = line.undirected()
        typealias Edge = UndirectedGraphView<Line>.EdgeDescriptor
        let last = Edge(base: 3, flipped: false)
        let back = Edge(base: 3, flipped: true)
        let missing = Edge(base: 4, flipped: true)
        #expect(members(paths, of: [last, back, missing]) == [true, true, false])
        #expect(line.lookups == 3)
        #expect(paths.edges().contains(last))
        #expect(!paths.edges().contains(back))
        #expect(line.lookups == 4)

        let nested = paths.undirected()
        let probes = [last, back, missing].flatMap { edge in
            [false, true].map { UndirectedGraphView<UndirectedGraphView<Line>>.EdgeDescriptor(base: edge, flipped: $0) }
        }
        let expected = [true, true, false, false, false, false]
        #expect(members(nested, of: probes) == expected)
        #expect(probes.map(nested.edges().contains) == [true, false, false, false, false, false])
        try paths.withTaskCancellation { checked in
            #expect(members(checked.reversed(), of: [back, missing]) == [true, false])
        }
        #expect(line.scans == 0)
    }

    @Test func listingAReverseIncidenceNormalizesItsInnerDirection() throws {
        let roads = WeightedGraph<Int, UInt>(edges: [(0, 1, 1)]).undirected()
        let back = try #require(roads.outgoingEdges(of: 1).first { _ in true })
        let paired = roads.induced(by: [1, 0]).undirected()
        let listed = try #require(paired.edges().first { _ in true })
        #expect(listed.flipped && !listed.base.flipped)
        #expect(paired.edges().contains(listed))
        #expect(!paired.edges().contains(.init(base: back, flipped: false)))
        #expect(paired.contains(edge: .init(base: listed.base, flipped: false)))

        let split = roads.filterEdges { $0.flipped }.undirected()
        #expect(split.edges().contains(.init(base: back, flipped: false)))
        #expect(!split.edges().contains(.init(base: listed.base, flipped: true)))
    }

    @Test func cancellationInAnUndirectedLookupDiscardsTheMatch() async throws {
        try await Task {
            let line = Line()
            let graph = try line.withTaskCancellation { $0.undirected() }
            line.interrupt = true
            #expect(!graph.contains(edge: .init(base: 2, flipped: true)))
            #expect(Task.isCancelled)
            #expect(line.lookups == 1)
            #expect(line.scans == 0)
        }.value
    }

    @Test func removingOneParallelServiceKeepsTheOther() {
        var trains = WeightedGraph<Int, UInt>(edges: [(0, 1, 3), (0, 1, 3)])
        let services = Array(trains.edges())
        trains.remove(edge: services[0])
        #expect(members(trains, of: services) == [false, true])
        #expect(members(trains.reversed(), of: services) == [false, true])
    }

    @Test func bothDirectionsBelongUntilAFilterSplitsThePair() throws {
        let trails = WeightedGraph<Int, UInt>(edges: [(0, 1, 2), (0, 1, 4), (1, 1, 1)]).undirected()
        let listed = Array(trails.edges())
        let back = try #require(trails.outgoingEdges(of: 1).first { $0.base == listed[0].base })
        let candidates = [listed[0], back, listed[1], listed[2]]
        #expect(members(trails, of: candidates) == [true, true, true, true])
        let selected = trails.retainingEdges([back])
        #expect(members(selected, of: candidates) == [true, true, false, false])
        let oneWay = trails.filterEdges { $0 == back }
        #expect(members(oneWay, of: candidates) == [false, true, false, false])
    }

    @Test func aPairIndexIsLocalToTheSelectedMatching() throws {
        let first = GeneralMatchingResult(vertices: [0, 1, 2], pairs: [(0, 1, "early")])
        let parallel = GeneralMatchingResult(vertices: [0, 1, 2], pairs: [(0, 1, "late")])
        let other = GeneralMatchingResult(vertices: [0, 1, 2], pairs: [(0, 2, "early")])
        let selected = try #require(first.outgoingEdges(of: 0).first)
        let reverse = try #require(first.outgoingEdges(of: 1).first)
        #expect(members(first, of: [selected, reverse]) == [true, true])
        #expect(members(parallel, of: [selected, reverse]) == [false, false])
        #expect(members(other, of: [selected, reverse]) == [false, false])
    }

    @Test func validatingAnIncidenceKeepsOptionalDescriptorsAndHonorsCancellation() async throws {
        final class Loop: EdgeListGraph, UndirectedIncidenceGraph {
            typealias VertexDescriptor = Int?
            typealias EdgeDescriptor = Int?
            var interrupt = false
            var opened = 0
            var identities = 0
            func edges() -> [Int?] {
                opened += 1
                return [nil]
            }
            func outgoingEdges(of vertex: Int?) -> [Int?] { vertex == nil ? [nil, nil] : [] }
            func source(of edge: Int?) -> Int?? {
                if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
                return edge == nil ? .some(nil) : nil
            }
            func destination(of edge: Int?) -> Int?? { edge == nil ? .some(nil) : nil }
            func edgeIdentity(of edge: Int?) -> Int? {
                identities += 1
                return edge
            }
        }
        let loop = Loop()
        #expect(loop.contains(edge: nil))
        try await Task {
            let input = Loop()
            let checked = try input.withTaskCancellation { $0 }
            input.interrupt = true
            #expect(!checked.contains(edge: nil))
            #expect(Task.isCancelled)
            #expect(input.identities == 0 && input.opened == 0)
        }.value
    }

    private final class Listing: EdgeListGraph, VertexListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var opened = 0
        var read = 0
        func vertices() -> [Int] { [0, 1] }
        func edges() -> AnyIterator<Int> {
            opened += 1
            var iterator = (10 ... 15).makeIterator()
            return AnyIterator {
                self.read += 1
                return iterator.next()
            }
        }
        var edgeCount: Int { 6 }
    }

    @Test func aBareMethodReferenceStillChecksVertices() {
        func test<G: VertexListGraph & EdgeListGraph>(_ graph: G) -> Bool
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            let contains = graph.contains
            return contains(0) && !contains(10)
        }
        let graph = Listing()
        #expect(test(graph))
        #expect(graph.opened == 0)
        #expect(graph.contains(edge: 11))
        #expect(graph.opened == 1 && graph.read == 2)
    }

    @Test func cancellationInAComparisonDiscardsTheMatch() async throws {
        struct Ticket: Equatable {
            static func == (lhs: Self, rhs: Self) -> Bool {
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
        }
        struct Tickets: EdgeListGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Ticket
            func edges() -> [Ticket] { [Ticket()] }
        }
        try await Task {
            let graph = Tickets()
            let checked = try graph.withTaskCancellation { $0 }
            #expect(!checked.contains(edge: Ticket()))
            #expect(Task.isCancelled)
            #expect(graph.contains(edge: Ticket()))
        }.value
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
    extension EdgeMembershipTests {
        @Test func edgeMembershipDoesNotRequireTheCombinedVertexCountToFit() {
            let ladder = LadderGraph(rungCount: .max)
            let rung = SimpleEdge(source: 0, destination: Int.max)
            #expect(ladder.edges()._customContainsEquatableElement(rung) == true)
            #expect(ladder.edge(from: 1, to: .max) == nil)
            #expect(ladder.edge(from: .max - 1, to: .max) == nil)

            let bipartite = CompleteBipartiteGraph(leftCount: .max, rightCount: 1)
            #expect(bipartite.edges()._customContainsEquatableElement(rung) == true)
            #expect(bipartite.edge(from: .max, to: 0) == nil)
        }

        @Test func familyMembershipMatchesEnumerationWithoutScanning() throws {
            func check<G: EdgeListGraph & VertexListGraph>(_ graph: G) throws
            where G.VertexDescriptor == Int, G.EdgeDescriptor == SimpleEdge<Int> {
                let listing = graph.edges()
                let listed = Set(listing)
                let endpoints = Array(graph.vertices()) + [Int.min, -1, Int.max]
                let probes = endpoints.flatMap { source in
                    endpoints.map { SimpleEdge(source: source, destination: $0) }
                }
                let expected = probes.map(listed.contains)
                // A nil customization asks Sequence to scan the entire listing.
                #expect(probes.map(listing._customContainsEquatableElement) == expected.map(Optional.some))
                #expect(members(graph, of: probes) == expected)
                try graph.withTaskCancellation { checked in
                    #expect(members(checked, of: probes) == expected)
                }
            }

            try check(CompleteGraph(vertices: [7, 3, 7, 9]))
            try check(CompleteGraph(leftCount: 2, rightCount: 3))
            try check(CompleteBipartiteGraph(leftCount: 3, rightCount: 0))
            try check(PetersenGraph())
            for n in 1 ... 4 {
                try check(PathGraph(vertexCount: n))
                try check(CycleGraph(vertexCount: n))
                try check(StarGraph(leafCount: n))
                try check(WheelGraph(spokeCount: n))
                try check(LadderGraph(rungCount: n))
                try check(HypercubeGraph(dimension: n))
                try check(CompleteBipartiteGraph(leftCount: n, rightCount: 2))
            }
        }
    }
#endif
