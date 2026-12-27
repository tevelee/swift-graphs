import Graphs
import Testing

struct PropertyViewEditTests {
    private enum Degree: VertexProperty { static let defaultValue = 0 }
    private enum Loop: EdgeProperty { static let defaultValue = false }

    @Test func removingOneOfTwoParallelEdgesThroughAComputedProperty() throws {
        var graph = AdjacencyList().withVertexProperty(for: Degree.self) { vertex, base in base.outDegree(of: vertex) }
        let source = graph.addVertex()
        let sink = graph.addVertex()
        let firstEdge = graph.addEdge(from: source, to: sink)
        let first = try #require(firstEdge)
        let secondEdge = graph.addEdge(from: source, to: sink)
        let second = try #require(secondEdge)
        graph.remove(edge: first)
        #expect(Array(graph.outgoingEdges(of: source)) == [second])
        #expect(graph[source][Degree.self] == 1)
    }

    // Explore each enabled edit on two vertices. Check the entire history
    // against endpoint pairs, independently of descriptor allocation and reuse.
    @Test func stackedPropertiesTrackEveryFourStepEditHistory() throws {
        typealias Edge = AdjacencyList.EdgeDescriptor
        typealias View = ComputedEdgePropertyGraph<ComputedVertexPropertyGraph<AdjacencyList, Degree>, Loop>
        var initial = AdjacencyList()
            .withVertexProperty(for: Degree.self) { vertex, base in base.outDegree(of: vertex) }
            .withEdgeProperty(for: Loop.self) { edge, base in base.source(of: edge) == base.destination(of: edge) }
        let vertices = [initial.addVertex(), initial.addVertex()]

        func check(_ graph: View, _ model: [Edge: (Int, Int)], remaining: Int) throws {
            #expect(Set(graph.edges()) == Set(model.keys))
            #expect(graph.edgeCount == model.count)
            #expect(Set(graph.vertices()) == Set(vertices))
            for i in vertices.indices {
                let outgoing = model.filter { $0.value.0 == i }
                let incoming = model.filter { $0.value.1 == i }
                #expect(graph[vertices[i]][Degree.self] == outgoing.count)
                #expect(Set(graph.outgoingEdges(of: vertices[i])) == Set(outgoing.keys))
                #expect(Set(graph.incomingEdges(of: vertices[i])) == Set(incoming.keys))
            }
            for (edge, endpoints) in model {
                #expect(graph[edge][Loop.self] == (endpoints.0 == endpoints.1))
            }
            guard remaining > 0 else { return }
            for from in vertices.indices {
                for to in vertices.indices {
                    var next = graph
                    let added = next.addEdge(from: vertices[from], to: vertices[to])
                    let edge = try #require(added)
                    var updated = model
                    updated[edge] = (from, to)
                    try check(next, updated, remaining: remaining - 1)
                }
            }
            for edge in model.keys {
                var next = graph
                next.remove(edge: edge)
                var updated = model
                updated.removeValue(forKey: edge)
                try check(next, updated, remaining: remaining - 1)
            }
        }

        try check(initial, [:], remaining: 4)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
        @Test func computedPropertiesKeepIndependentChildPositions() throws {
            var graph = AdjacencyListWithEdges(edgeStorage: BinaryEdgeStore())
                .withVertexProperty(for: Degree.self) { vertex, base in base.outDegree(of: vertex) }
                .withEdgeProperty(for: Loop.self) { edge, base in base.source(of: edge) == base.destination(of: edge) }
            let root = graph.addVertex()
            let child = graph.addVertex()
            let other = graph.addVertex()
            let right = graph.setRightNeighbor(of: root, to: child)
            let edge = try #require(right)
            #expect(graph.leftEdge(of: root) == nil)
            #expect(graph.rightEdge(of: root) == edge)
            #expect(!graph[edge][Loop.self])
            #expect(graph[root][Degree.self] == 1)

            graph.setLeftNeighbor(of: root, to: other)
            graph.setRightNeighbor(of: root, to: root)
            let loop = try #require(graph.rightEdge(of: root))
            #expect(graph[loop][Loop.self])
            #expect(graph.leftNeighbor(of: root) == other)
            #expect(graph[root][Degree.self] == 2)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
        @Test func computedPropertiesTrackPartitionMoves() throws {
            var graph = BipartiteAdjacencyList()
                .withEdgeProperty(for: Loop.self) { edge, base in base.source(of: edge) == base.destination(of: edge) }
                .withVertexProperty(for: Degree.self) { vertex, base in base.outDegree(of: vertex) }
            let worker = graph.addVertex(to: .left)
            let job = graph.addVertex(to: .right)
            let added = graph.addEdge(from: worker, to: job)
            let edge = try #require(added)
            #expect(!graph[edge][Loop.self])
            #expect(graph[worker][Degree.self] == 1)
            graph.move(vertex: job, to: .left)
            #expect(graph.partition(of: job) == .left)
            #expect(graph.edgeCount == 0)
            #expect(graph[worker][Degree.self] == 0)
        }
    #endif
}
