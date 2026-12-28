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

@Test func combinesRowsFromWorkersInDeclarationOrder() async {
    let morning = Task.detached {
        [Vertex("Home", to: "Park", "Park"), Vertex("Depot")]
    }
    let evening = Task.detached {
        [Vertex("Home", to: "School"), Vertex("Park", to: "Home")]
    }
    let rows = await morning.value + evening.value
    let network = InlineGraph {
        for row in rows { row }
    }
    #expect(Array(network.vertices()) == ["Home", "Depot", "Park", "School"])
    #expect(Array(network.successors(of: "Home")) == ["Park", "Park", "School"])
    #expect(network.outDegree(of: "Depot") == 0)
}
