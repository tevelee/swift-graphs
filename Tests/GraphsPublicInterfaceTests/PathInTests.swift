import Graphs
import Testing

// Client extensions on a list spell paths the same way as extensions on any other graph.
extension StorageBackedAdjacencyList where VertexDescriptor: Hashable {
    fileprivate func fewestSteps(from start: VertexDescriptor, to end: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        shortestPath(from: start, to: end)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
    extension BipartiteAdjacencyList {
        fileprivate func fewestSteps(from start: VertexDescriptor, to end: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            shortestPath(from: start, to: end)
        }
    }
#endif

struct PathInTests {
    private typealias Roads = WeightedGraph<String, UInt>
    private let roads = Roads {
        ("Home", "Park", 3)
        ("Park", "School", 1)
    }

    private func route<G: IncidenceGraph>(in graph: G, from start: G.VertexDescriptor, to end: G.VertexDescriptor) -> PathIn<G>?
    where G.VertexDescriptor: Hashable {
        graph.shortestPath(from: start, to: end)
    }

    @Test func extensionsOnAListCanReturnAPath() throws {
        var streets = AdjacencyList()
        let home = streets.addVertex()
        let park = streets.addVertex()
        let insertion = streets.addEdge(from: home, to: park)
        let edge = try #require(insertion)
        let path: PathIn<AdjacencyList>? = streets.fewestSteps(from: home, to: park)
        #expect(path?.edges == [edge])
    }

    @Test func namesThePathOfAGraphThatStoresItsOwnKeys() {
        let path: PathIn<Roads>? = roads.shortestPath(from: "Home", to: "School")
        #expect(path?.vertices == ["Home", "Park", "School"])
    }

    @Test func namesThePathOfAViewInsideAGenericFunction() {
        let path: PathIn<ReversedGraphView<Roads>>? = route(in: roads.reversed(), from: "School", to: "Home")
        #expect(path?.vertices == ["School", "Park", "Home"])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
        @Test func extensionsOnABipartiteListCanReturnAPath() throws {
            var shifts = BipartiteAdjacencyList()
            let worker = shifts.addVertex(to: .left)
            let shift = shifts.addVertex(to: .right)
            let insertion = shifts.addEdge(from: worker, to: shift)
            let edge = try #require(insertion)
            let path: PathIn<BipartiteAdjacencyList>? = shifts.fewestSteps(from: worker, to: shift)
            #expect(path?.edges == [edge])
        }
    #endif
}
