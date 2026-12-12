import Graphs
import Testing

struct CycleAgreementTests {
    @Test func loopsOnOneVertex() {
        var graph = AdjacencyList()
        let vertex = graph.addVertex()
        graph.addEdge(from: vertex, to: vertex)
        #expect(graph.isCyclic(using: .unionFind()))
        #expect(graph.undirected().isCyclic(using: .unionFind()))
    }

    @Test func directionMattersWhenAnUndirectedCycleExists() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: b, to: c)
        graph.addEdge(from: a, to: c)
        #expect(!graph.isCyclic(using: .unionFind()))
        #expect(graph.undirected().isCyclic(using: .unionFind()))
        let directed = graph.undirected().filterEdges { !$0.flipped }
        #expect(!directed.isCyclic(using: .unionFind()))
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            #expect(graph.findCycle() == nil)
            #expect(graph.topologicalSort().isValid)
        #endif
        graph.addEdge(from: c, to: a)
        #expect(graph.isCyclic(using: .unionFind()))
    }
}
