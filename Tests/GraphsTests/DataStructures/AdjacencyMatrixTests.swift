import Testing

@testable import Graphs

struct AdjacencyMatrixTests {
    private struct Generator: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var value = state
            value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
            value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
            return value ^ (value >> 31)
        }
    }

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
        #expect(Array(graph.adjacentVertices(of: center)) == [vertices[1], center, vertices[4]])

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

    @Test func incomingEdgesStayInVertexOrderAcrossWordBoundaries() {
        var graph = AdjacencyMatrix()
        let width = UInt.bitWidth
        var vertices = (0 ... 2 * width).map { _ in graph.addVertex() }
        let target = vertices[1]
        for (i, vertex) in vertices.enumerated().reversed() where i % 3 != 0 {
            graph.addEdge(from: vertex, to: target)
            graph.addEdge(from: target, to: vertex)
        }
        let snapshot = graph
        let incoming = snapshot.incomingEdges(of: target)
        for index in [width - 1, 0, width, width - 2] {
            graph.remove(vertex: vertices.remove(at: index))
            let expected = vertices.compactMap { snapshot.edge(from: $0, to: target) }
            #expect(graph.incomingEdges(of: target) == expected)
            #expect(graph.inDegree(of: target) == expected.count)
            #expect(vertices.allSatisfy { graph.edge(from: $0, to: target) == snapshot.edge(from: $0, to: target) })
        }

        for _ in 0 ..< 4 {
            let vertex = graph.addVertex()
            #expect(graph.edge(from: vertex, to: target) == nil)
            graph.addEdge(from: vertex, to: target)
            vertices.append(vertex)
        }
        #expect(graph.incomingEdges(of: target).compactMap(graph.source(of:)) == vertices.filter { graph.edge(from: $0, to: target) != nil })
        #expect(snapshot.incomingEdges(of: target) == incoming)
        graph.remove(vertex: target)
        #expect(graph.edgeCount == 0)
        #expect(graph.vertices().allSatisfy { graph.inDegree(of: $0) == 0 })
    }

    @Test(arguments: 0 ..< 8)
    func randomEditsMatchAListOfEdges(seed: Int) {
        var random = Generator(state: UInt64(seed))
        var graph = AdjacencyMatrix()
        var vertices: [AdjacencyMatrix.Vertex] = []
        var removed: [AdjacencyMatrix.Vertex] = []
        var expected: [(edge: AdjacencyMatrix.Edge, source: AdjacencyMatrix.Vertex, destination: AdjacencyMatrix.Vertex)] = []

        for _ in 0 ..< 200 {
            switch Int.random(in: 0 ..< 20, using: &random) {
                case 0 ... 2:
                    vertices.append(graph.addVertex())
                case 3 where !vertices.isEmpty:
                    let vertex = vertices.remove(at: Int.random(in: vertices.indices, using: &random))
                    graph.remove(vertex: vertex)
                    removed.append(vertex)
                    expected.removeAll { $0.source == vertex || $0.destination == vertex }
                case 4 ... 6 where !expected.isEmpty:
                    let entry = expected.remove(at: Int.random(in: expected.indices, using: &random))
                    graph.remove(edge: entry.edge)
                    #expect(graph.source(of: entry.edge) == nil && graph.destination(of: entry.edge) == nil)
                default:
                    guard let source = vertices.randomElement(using: &random), let destination = vertices.randomElement(using: &random) else { continue }
                    let edge = graph.addEdge(from: source, to: destination)
                    if let existing = expected.first(where: { $0.source == source && $0.destination == destination }) {
                        #expect(edge == existing.edge)
                    } else if let edge {
                        expected.append((edge, source, destination))
                    }
            }

            #expect(graph.vertices().elements == vertices)
            #expect(graph.edges().elements == expected.map(\.edge))
            #expect(expected.allSatisfy { graph.source(of: $0.edge) == $0.source && graph.destination(of: $0.edge) == $0.destination })
            for vertex in vertices + removed {
                // Rows and columns list their edges in the order of the vertices.
                let outgoing = vertices.compactMap { end in expected.first { $0.source == vertex && $0.destination == end } }
                let incoming = vertices.compactMap { start in expected.first { $0.source == start && $0.destination == vertex } }
                #expect(graph.outgoingEdges(of: vertex) == outgoing.map(\.edge))
                #expect(graph.incomingEdges(of: vertex) == incoming.map(\.edge))
                #expect(graph.adjacentVertices(of: vertex) == outgoing.map(\.destination))
                #expect(graph.outDegree(of: vertex) == outgoing.count && graph.inDegree(of: vertex) == incoming.count)
                #expect(vertices.allSatisfy { end in graph.edge(from: vertex, to: end) == outgoing.first { $0.destination == end }?.edge })
            }
        }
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

        // Adjacency follows the edges, so b has no neighbors of its own.
        #expect(g.adjacentVertices(of: a) == [b, c])
        #expect(g.adjacentVertices(of: b).isEmpty)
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
        #expect(graph.rows.count == graph.vertexCount)
        #expect(!graph.rows.contains { $0.destinations.contains(removed) || $0.edges.contains(where: deleted.contains) })
        #expect(graph.rows.reduce(0) { $0 + $1.edges.count } == graph.edgeCount)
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
