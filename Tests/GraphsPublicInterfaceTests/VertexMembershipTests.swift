import Graphs
import Testing

/// Every graph that lists its vertices answers whether it has one.
struct VertexMembershipTests {
    private func members<G: VertexListGraph>(_ graph: G, of candidates: [G.VertexDescriptor]) -> [Bool]
    where G.VertexDescriptor: Equatable {
        candidates.map(graph.contains(vertex:))
    }

    /// Counts comparisons, so a scan of every vertex shows.
    private struct Stop: Hashable {
        final class Counter { var comparisons = 0 }
        let id: Int
        let counter: Counter

        static func == (a: Self, b: Self) -> Bool {
            a.counter.comparisons += 1
            return a.id == b.id
        }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    @Test func removedVerticesAreNoMembers() {
        var list = AdjacencyList()
        let a = list.addVertex()
        let b = list.addVertex()
        list.remove(vertex: a)
        #expect(members(list, of: [a, b]) == [false, true])

        var matrix = AdjacencyMatrix()
        let c = matrix.addVertex()
        let d = matrix.addVertex()
        matrix.remove(vertex: c)
        #expect(members(matrix, of: [c, d]) == [false, true])
    }

    @Test func viewsAnswerForTheVerticesTheyList() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        #expect(members(graph, of: [0, 3]) == [true, false])
        #expect(members(graph.filterVertices { $0 != 1 }, of: [0, 1, 3]) == [true, false, false])
        #expect(members(graph.snapshot(), of: [2, 3]) == [true, false])
        let tree = LazyTree(root: 1) { (v: Int) in v < 4 ? [2 * v, 2 * v + 1] : [] }.indexed()
        #expect(members(tree, of: [1, 7, 8]) == [true, true, false])
        #expect(tree.subtree(rootedAt: 2).map { members($0, of: [1, 2, 5]) } == [false, true, true])
    }

    @Test func externalEndpointsAreCheckedAgainstTheSearchedView() {
        let roads = InlineGraph(vertices: ["Island", "A", "B", "Closed"]) { city in
            city == "A" ? ["B"] : []
        }
        let open = roads.filterVertices { $0 != "Closed" }
        let index = open.vertexIndex()

        func stops(from origin: String, to destination: String) -> [String]? {
            guard index[origin] != nil, index[destination] != nil else { return nil }
            return open.shortestPath(from: origin, to: destination)?.vertices
        }

        #expect(stops(from: "A", to: "B") == ["A", "B"])
        #expect(stops(from: "Island", to: "Island") == ["Island"])
        #expect(open.unweightedDistance(from: "Island", to: "Island") == 0)
        #expect(open.shortestPathCount(from: "Island", to: "Island", as: Int.self) == 1)
        #expect(stops(from: "Unknown", to: "Unknown") == nil)
        #expect(stops(from: "Unknown", to: "B") == nil)
        #expect(stops(from: "A", to: "Unknown") == nil)
        #expect(roads.contains(vertex: "Closed"))
        #expect(stops(from: "Closed", to: "Closed") == nil)
    }

    @Test func implicitSearchStartsAtTheSeed() {
        var expanded: [Int] = []
        let successors = LazyIncidenceGraph { (n: Int) -> [Int] in
            expanded.append(n)
            return n < Int.max ? [n + 1] : []
        }
        #expect(successors.shortestPath(from: 4, to: 4)?.vertices == [4])
        #expect(expanded.isEmpty)
        #expect(successors.shortestPath(from: 4, to: 6)?.vertices == [4, 5, 6])
        #expect(expanded == [4, 5])
    }

    @Test func sparseSelectionOnlyChecksRequestedVerticesInAnIndexedListing() throws {
        let graph = InlineGraph(vertices: 0 ..< 1024) { _ -> [Int] in [] }
        var checked: [Int] = []
        let filtered = graph.filterVertices { vertex in
            checked.append(vertex)
            return vertex != 512
        }
        let requested = [1023, 512, 2048, 1023, 0]
        func select<G: IncidenceGraph>(_ input: G) -> [Int] where G.VertexDescriptor == Int {
            input.induced(by: requested).vertices()
        }
        #expect(select(filtered) == [1023, 0])
        #expect(checked.count == 3)
        checked.removeAll()
        try filtered.withTaskCancellation { view in
            #expect(select(view) == [1023, 0])
        }
        #expect(checked.count == 3)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        @Test func sparseGridSelectionSkipsUnrelatedCells() {
            let grid = GridGraph(width: 128, height: 128)
            let last = GridGraph.Vertex(x: 127, y: 127)
            var checks = 0
            let filtered = grid.filterVertices { _ in
                checks += 1
                return true
            }
            let selection = filtered.induced(by: [last, .init(x: 128, y: 0), last])
            #expect(selection.vertices() == [last])
            #expect(checks == 1)
        }
    #endif

    @Test func aHashedGraphStaysFastBehindViews() throws {
        let counter = Stop.Counter()
        let stops = (0 ..< 1000).map { Stop(id: $0, counter: counter) }
        let graph = InlineGraph(vertices: stops) { _ in [Stop]() }
        let filtered = graph.filterVertices { $0.id != 500 }
        counter.comparisons = 0
        #expect(filtered.contains(vertex: stops[999]) && !filtered.contains(vertex: stops[500]))
        #expect(!filtered.contains(vertex: Stop(id: 1000, counter: counter)))
        try graph.withTaskCancellation { #expect($0.contains(vertex: stops[999])) }
        try filtered.withTaskCancellation { #expect($0.contains(vertex: stops[999])) }
        #expect(counter.comparisons < 200)
    }

    @Test func aCancelledTaskFindsNoMember() async {
        await Task {
            let graph = InlineGraph(edges: [(0, 1)])
            var predicateRuns = 0
            #expect(throws: CancellationError.self) {
                try graph.withTaskCancellation { graph in
                    let filtered = graph.filterVertices { _ in
                        predicateRuns += 1
                        withUnsafeCurrentTask { $0?.cancel() }
                        return true
                    }
                    #expect(graph.contains(vertex: 0))
                    #expect(!filtered.contains(vertex: 0))
                    #expect(!filtered.contains(vertex: 0) && !graph.contains(vertex: 0))
                }
            }
            #expect(predicateRuns == 1)
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        @Test func gridsKnowTheirCells() {
            let grid = GridGraph(width: 1_000_000, height: 1_000_000)
            #expect(members(grid, of: [.init(x: 999_999, y: 999_999), .init(x: 1_000_000, y: 0), .init(x: 0, y: -1)]) == [true, false, false])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
        @Test func familiesKnowTheirVertices() {
            #expect(members(CompleteGraph(vertices: ["a", "b"]), of: ["a", "c"]) == [true, false])
            #expect(members(CompleteGraph(leftCount: 2, rightCount: 3), of: [0, 4, 5]) == [true, true, false])
            #expect(members(CycleGraph(vertexCount: 4), of: [3, 4]) == [true, false])
        }
    #endif
}
