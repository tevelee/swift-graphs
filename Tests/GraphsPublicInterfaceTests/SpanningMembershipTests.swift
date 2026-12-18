import Graphs
import Testing

struct SpanningMembershipTests {
    @Test func explicitSelectionRejectsOtherEdgesEvenWithTheSameEndpoints() throws {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (0, 1, 9)
            (1, 2, 3)
        }
        let edges = Array(graph.edges())
        let kept = edges[0]
        let parallel = edges[1]
        let outside = edges[2]
        let tree = try #require(MinimumSpanningTree(in: graph, vertices: [0, 1], edges: [kept], totalWeight: 1))
        let rooted = try #require(tree.rooted(at: 0))
        #expect(tree.source(of: kept) == 0 && tree.destination(of: kept) == 1)
        #expect(rooted.edge(from: 0, to: 1) == kept)
        for rejected in [parallel, outside] {
            #expect(!tree.contains(edge: rejected))
            #expect(tree.source(of: rejected) == nil)
            #expect(tree.destination(of: rejected) == nil)
            #expect(rooted.source(of: rejected) == nil)
            #expect(rooted.destination(of: rejected) == nil)
        }
    }

    private struct Links: UndirectedIncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Incidence

        struct Incidence {
            let from: Int
            let id: Int
        }
        func outgoingEdges(of vertex: Int) -> [Incidence] { [0, 1].map { Incidence(from: vertex, id: $0) } }
        func source(of edge: Incidence) -> Int? { edge.from }
        func destination(of edge: Incidence) -> Int? { 1 - edge.from }
        func edgeIdentity(of edge: Incidence) -> Int { edge.id }
    }

    @Test func undirectedIdentityWorksWithoutEquatableIncidences() throws {
        let graph = Links()
        let kept = Links.Incidence(from: 0, id: 1)
        let forest = try #require(MinimumSpanningForest(in: graph, vertices: [0, 1], edges: [kept], totalWeight: 1))
        for vertex in 0 ... 1 {
            let rows = graph.outgoingEdges(of: vertex)
            #expect(forest.source(of: rows[0]) == nil)
            #expect(forest.destination(of: rows[0]) == nil)
            #expect(forest.source(of: rows[1]) == vertex)
            #expect(forest.destination(of: rows[1]) == 1 - vertex)
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func spanningStrategiesOnlyExposeBothIncidencesOfAcceptedLinks() throws {
            let links = WeightedGraph<Int, Int> {
                (0, 1, 8)
                (0, 1, 2)
                (1, 0, 9)
                (1, 2, 1)
                (2, 0, 7)
                (1, 1, 0)
            }.undirected()
            let forests = [
                links.minimumSpanningForest(using: .kruskal(weight: .value)),
                links.minimumSpanningForest(using: .prim(weight: .value)),
                links.minimumSpanningForest(using: .boruvka(weight: .value)),
            ]
            for forest in forests {
                let tree = try #require(forest.tree())
                for vertex in links.vertices() {
                    for edge in links.outgoingEdges(of: vertex) {
                        let selected = links[edge] == 1 || links[edge] == 2
                        let endpoint = selected ? links.destination(of: edge) : nil
                        #expect(forest.contains(edge: edge) == selected)
                        #expect(forest.source(of: edge) == (selected ? vertex : nil))
                        #expect(forest.destination(of: edge) == endpoint)
                        #expect(tree.source(of: edge) == (selected ? vertex : nil))
                        #expect(tree.destination(of: edge) == endpoint)
                    }
                }
            }
        }
    #endif
}
