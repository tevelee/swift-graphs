import Graphs
import Testing

struct OrderedGraphTests {
    private struct Order<G: IncidenceGraph>: TopologicalSortAlgorithm where G.VertexDescriptor == Int {
        typealias Graph = G
        typealias Event = Never
        let vertices: [Int]

        func topologicalSort(in graph: G, observation: AlgorithmObservation<Never>?) -> TopologicalSortResult<Int> {
            TopologicalSortResult(sortedVertices: vertices)
        }
    }

    private func order<G: TopologicallyOrderedGraph>(_ graph: G) -> [G.VertexDescriptor] {
        Array(graph.topologicalOrder)
    }

    @Test func validatesTheSuppliedOrder() throws {
        let graph = WeightedGraph<Int, Int>(vertices: [2, 1, 0]) {
            (0, 1, -3)
            (0, 1, 8)
        }
        let dag = try #require(graph.acyclicView(using: Order(vertices: [0, 2, 1])))
        #expect(order(dag) == [0, 2, 1])
        #expect(Array(dag.vertices()) == [2, 1, 0])
        #expect(dag.edges().map { dag[$0] } == [-3, 8])
        #expect(dag.inDegree(of: 1) == 2)
        for invalid in [[0, 1], [1, 0, 2], [0, 0, 1], [0, 1, 3]] {
            #expect(graph.acyclicView(using: Order(vertices: invalid)) == nil)
        }
    }

    @Test func restrictionAndReversalCompose() throws {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (1, 2, 1)
            (2, 3, 1)
        }
        let dag = try #require(graph.acyclicView(using: Order(vertices: [0, 1, 2, 3])))
        let reversed = dag.filterVertices { $0 != 1 }.reversed()
        #expect(order(reversed) == [3, 2, 0])
        #expect(order(reversed.filterEdges { _ in false }) == [3, 2, 0])
        #expect(Array(reversed.successors(of: 3)) == [2])
        #expect(order(dag.reversed().reversed()) == order(dag))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func diagnosesCyclesAndRetainsIsolates() throws {
            let empty = WeightedGraph<Int, Int>()
            #expect(empty.acyclicView()?.topologicalOrder.isEmpty == true)
            let cycle = InlineGraph(edges: [(0, 1), (1, 0)])
            #expect(cycle.acyclicView() == nil)
            #expect(InlineGraph(edges: [(0, 0)]).acyclicView() == nil)
            let graph = WeightedGraph<Int, Int>(vertices: [2]) { (0, 1, 1) }
            var visits = 0
            let result = graph.acyclicView(using: .kahn().observing(.vertexDiscovered) { _ in visits += 1 })
            let dag = try #require(result)
            #expect(order(dag.reversed()) == Array(order(dag).reversed()))
            #expect(Set(dag.topologicalOrder) == [0, 1, 2])
            #expect(visits == 3)
        }
    #endif
}
