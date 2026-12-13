import Graphs
import Testing

@Test func declaresVerticesInOrder() {
    let extra = true
    let graph = InlineGraph {
        Vertex("Home", to: "School", "Park", "Park")
        Vertex("Park", to: "School")
        if extra { Vertex("Isolated") }
        for stop in ["Depot"] { Vertex(stop) }
    }
    #expect(Array(graph.vertices()) == ["Home", "Park", "Isolated", "Depot", "School"])
    #expect(Array(graph.successors(of: "Home")) == ["School", "Park", "Park"])
    #expect(graph.outDegree(of: "Isolated") == 0)
}
