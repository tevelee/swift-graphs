import Graphs
import Testing

struct FilteredEdgeMembershipTests {
    private struct Services<Edge: Hashable>: EdgeListGraph, IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Edge
        let services: Set<Edge>
        func edges() -> Set<Edge> { services }
        func outgoingEdges(of vertex: Int) -> Set<Edge> { vertex == 0 ? services : [] }
        func source(of edge: Edge) -> Int? { 0 }
        func destination(of edge: Edge) -> Int? { 1 }
    }

    @Test func onlyListedEdgesReachTheFilter() {
        var checked: [Int] = []
        let graph = Services(services: [1, 2, 3]).filterEdges {
            checked.append($0)
            return $0 != 2
        }
        #expect(!graph.contains(edge: 4))
        #expect(checked.isEmpty)
        #expect(!graph.edges().contains(2))
        #expect(checked == [2])
    }

    @Test func equalTicketsCanCarryDifferentServiceNames() {
        struct Ticket: Hashable {
            let id: Int
            let name: String
            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
            func hash(into hasher: inout Hasher) { hasher.combine(id) }
        }
        let graph = Services(services: [Ticket(id: 1, name: "Express")])
        let query = Ticket(id: 1, name: "Local")
        #expect(graph.filterEdges { $0.name == "Express" }.contains(edge: query))
        #expect(!graph.filterEdges { $0.name == "Local" }.contains(edge: query))
    }

    @Test func cancellingTheFilterDiscardsTheMatch() async throws {
        try await Task {
            let graph = Services(services: [1, 2, 3])
            let checked = try graph.withTaskCancellation { $0 }
            var calls: [Int] = []
            let filtered = checked.filterEdges {
                calls.append($0)
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
            #expect(!filtered.edges().contains(2))
            #expect(Task.isCancelled)
            #expect(!filtered.contains(edge: 1))
            #expect(calls == [2])
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        @Test func cellMembershipChecksOnlyTheRequestedMove() throws {
            var cells: [Int] = []
            var moves: [GridGraph.Edge] = []
            let grid = GridGraph.cells(in: [0 ..< 32], allowedDirections: [.right]) { cell in
                cells.append(cell)
                return cell != 0
            }.filterEdges { edge in
                moves.append(edge)
                return true
            }
            let a = GridGraph.Vertex(x: 30, y: 0)
            let b = GridGraph.Vertex(x: 31, y: 0)
            let step = GridGraph.Edge(source: a, destination: b)
            #expect(!grid.contains(edge: .init(source: b, destination: a)))
            #expect(cells.isEmpty && moves.isEmpty)
            try grid.withTaskCancellation { checked in
                #expect(checked.contains(edge: step))
            }
            #expect(cells == [30, 31])
            #expect(moves == [step])
        }

        @Test func filteringAnUndirectedGridVisitsOnlyTheQueriedEndpoints() {
            let grid = GridGraph(width: 32, height: 1, allowedDirections: [.right])
            let a = GridGraph.Vertex(x: 30, y: 0)
            let b = GridGraph.Vertex(x: 31, y: 0)
            let step = GridGraph.Edge(source: a, destination: b)
            var visited: [GridGraph.Vertex] = []
            let paths = grid.undirected().filterVertices {
                visited.append($0)
                return $0.x > 0
            }
            for flipped in [false, true] {
                visited.removeAll()
                #expect(paths.contains(edge: .init(base: step, flipped: flipped)))
                #expect(Set(visited) == [a, b])
                // Source validation and the edge listing can each check the pair.
                #expect(visited.count <= 4)
            }
        }

        @Test func aSplitPairListsOnlyTheSurvivingDirection() throws {
            let links = GridGraph(width: 2, height: 1, allowedDirections: [.right]).undirected()
            let forward = try #require(links.edges().first { _ in true })
            let back = try #require(links.outgoingEdges(of: .init(x: 1, y: 0)).first { _ in true })
            let split = links.filterEdges { $0.flipped }
            #expect(!split.contains(edge: forward))
            #expect(split.contains(edge: back))
            #expect(split.edges().contains(back))
        }
    #endif
}
