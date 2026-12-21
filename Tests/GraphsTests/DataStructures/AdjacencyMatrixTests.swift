import Testing

@testable import Graphs

struct AdjacencyMatrixTests {
    @Test func addsVerticesAndEdges_countsAndAdjacency() {
        var g = AdjacencyMatrix()

        let u = g.addVertex()
        let v = g.addVertex()
        let w = g.addVertex()

        let uv = g.addEdge(from: u, to: v)!
        let uw = g.addEdge(from: u, to: w)!

        #expect(g.vertexCount == 3)
        #expect(g.edgeCount == 2)
        #expect(g.edge(from: u, to: v) == uv)
        #expect(g.edge(from: u, to: w) == uw)
        #expect(g.edge(from: v, to: u) == nil)
    }

    @Test func queriesFollowVertexOrderAcrossEdits() {
        var graph = AdjacencyMatrix()
        let vertices = (0 ..< 5).map { _ in graph.addVertex() }
        let center = vertices[2]
        let right = graph.addEdge(from: center, to: vertices[4])!
        let loop = graph.addEdge(from: center, to: center)!
        let left = graph.addEdge(from: center, to: vertices[1])!
        let back = graph.addEdge(from: vertices[4], to: center)!
        let first = graph.addEdge(from: vertices[0], to: center)!
        graph.addEdge(from: center, to: vertices[4])

        #expect(Array(graph.outgoingEdges(of: center)) == [left, loop, right])
        #expect(Array(graph.incomingEdges(of: center)) == [first, loop, back])
        #expect(graph.inDegree(of: center) == 3)
        #expect(graph.outDegree(of: center) == 3)
        #expect(Array(graph.adjacentVertices(of: center)) == [vertices[1], center, vertices[4], vertices[0]])

        graph.addEdge(from: center, to: vertices[0])
        graph.addEdge(from: center, to: vertices[3])
        let all = graph.adjacentVertices(of: center)
        graph.remove(edge: loop)
        graph.remove(vertex: vertices[4])
        #expect(Array(all) == vertices)
        #expect(Array(graph.adjacentVertices(of: center)) == [vertices[0], vertices[1], vertices[3]])
        #expect(graph.inDegree(of: center) == 1)
        #expect(graph.outDegree(of: center) == 3)
        #expect(graph.edge(from: center, to: center) == nil)
        #expect(graph.edge(from: center, to: vertices[4]) == nil)
        #expect(graph.edge(from: vertices[4], to: center) == nil)
        #expect(graph.inDegree(of: vertices[4]) == 0)
        #expect(graph.outDegree(of: vertices[4]) == 0)
        #expect(graph.incomingEdges(of: vertices[4]).isEmpty)
        #expect(graph.outgoingEdges(of: vertices[4]).isEmpty)
        #expect(graph.adjacentVertices(of: vertices[4]).isEmpty)
    }

    @Test func incidenceAndDegrees() {
        var g = AdjacencyMatrix()
        let a = g.addVertex()
        let b = g.addVertex()
        let c = g.addVertex()

        let ab = g.addEdge(from: a, to: b)!
        let ac = g.addEdge(from: a, to: c)!
        let cb = g.addEdge(from: c, to: b)!

        #expect(g.outDegree(of: a) == 2)
        #expect(g.inDegree(of: b) == 2)

        #expect(Array(g.outgoingEdges(of: a)) == [ab, ac])
        #expect(Array(g.incomingEdges(of: b)) == [ab, cb])

        // adjacency (neighbors) should include outgoing and incoming
        let neighborsOfB = g.adjacentVertices(of: b)
        #expect(neighborsOfB.contains(a))
        #expect(neighborsOfB.contains(c))
    }

    @Test func removeVertexAndEdge() {
        var g = AdjacencyMatrix()
        let x = g.addVertex()
        let y = g.addVertex()
        g.addEdge(from: x, to: y)
        #expect(g.edgeCount == 1)

        if let e = g.edge(from: x, to: y) {
            g.remove(edge: e)
        }
        #expect(g.edgeCount == 0)

        g.remove(vertex: y)
        #expect(g.vertexCount == 1)
    }

    @Test(arguments: [0, 1, 2, 3, 5])
    func vertexRemovalPreservesEdgeOrderAndProperties(incidentCount: Int) {
        var graph = AdjacencyMatrix()
        let vertices = (0 ..< 5).map { _ in graph.addVertex() }
        let removed = vertices[1]
        graph[removed].label = "removed"
        graph[vertices[2]].label = "kept"

        // Interleave surviving edges with both directions and a loop.
        let incident = [(2, 1), (1, 1), (1, 2), (4, 1), (1, 3)]
        let surviving = [(3, 2), (0, 3), (2, 0), (3, 0), (0, 0)]
        var kept: [AdjacencyMatrix.Edge] = []
        var deleted: [AdjacencyMatrix.Edge] = []
        for i in surviving.indices {
            if i < incidentCount {
                let (from, to) = incident[i]
                let edge = graph.addEdge(from: vertices[from], to: vertices[to])!
                graph[edge].label = "removed"
                deleted.append(edge)
            }
            let (from, to) = surviving[i]
            let edge = graph.addEdge(from: vertices[from], to: vertices[to])!
            graph[edge].label = String(i)
            kept.append(edge)
        }

        let original = graph
        graph.remove(vertex: removed)
        graph.remove(vertex: removed)
        #expect(Array(graph.vertices()) == [vertices[0], vertices[2], vertices[3], vertices[4]])
        #expect(Array(graph.edges()) == kept)
        #expect(graph[removed].label.isEmpty)
        #expect(graph[vertices[2]].label == "kept")
        #expect(original[removed].label == "removed")
        #expect(graph.edgeLookup[removed] == nil)
        #expect(graph.edgeLookup.values.allSatisfy { !$0.isEmpty && $0[removed] == nil })
        for edge in deleted {
            #expect(graph.source(of: edge) == nil)
            #expect(graph.destination(of: edge) == nil)
            #expect(graph[edge].label.isEmpty)
            #expect(original[edge].label == "removed")
        }
        for (i, edge) in kept.enumerated() {
            let (from, to) = surviving[i]
            #expect(graph.edge(from: vertices[from], to: vertices[to]) == edge)
            #expect(graph[edge].label == String(i))
        }
        #expect(Array(graph.incomingEdges(of: vertices[0])) == [kept[4], kept[2], kept[3]])
        #expect(Array(graph.outgoingEdges(of: vertices[3])) == [kept[3], kept[0]])

        let replacement = graph.addVertex()
        #expect(replacement != removed)
        #expect(graph.inDegree(of: replacement) == 0)
        #expect(graph.outDegree(of: replacement) == 0)
    }
}
