extension PlanarityCore {
    /// Computes a straight-line planar drawing of `graph`, or `nil` if the graph is non-planar.
    static func drawing<Graph>(_ graph: Graph) -> PlanarDrawing<Graph.VertexDescriptor>?
    where
        Graph: IncidenceGraph & VertexListGraph & EdgeListGraph,
        Graph.VertexDescriptor: Hashable
    {
        guard let indexed = indexed(graph) else { return nil }
        let engine = LeftRightPlanarity(n: indexed.vertices.count, adj: indexed.adjacency)
        guard let rotation = engine.planarEmbedding(), !graph.hasRunOut else { return nil }

        return drawing(vertices: indexed.vertices, rotation: rotation)
    }

    static func drawing<Vertex: Hashable>(vertices: [Vertex], rotation: [[Int]]) -> PlanarDrawing<Vertex> {
        let coordinates = PlanarDrawingCore.positions(rotation: rotation)
        var positions: [Vertex: PlanarPoint] = [:]
        positions.reserveCapacity(coordinates.count)
        for (index, coordinate) in coordinates.enumerated() {
            positions[vertices[index]] = PlanarPoint(x: coordinate.x, y: coordinate.y)
        }
        return PlanarDrawing(positions: positions)
    }
}

extension PlanarEmbedding {
    /// Draws this saved simple rotation system without running a planarity search again.
    /// Returns nil for malformed or positive-genus rotations.
    public func straightLineDrawing() -> PlanarDrawing<Vertex>? {
        drawing(vertices: Array(rotationSystem.keys), adjacency: nil)
    }

    func drawing(vertices: [Vertex], adjacency: [[Int]]?) -> PlanarDrawing<Vertex>? {
        guard vertices.count == vertexCount, isValid else { return nil }
        let indices = Dictionary(uniqueKeysWithValues: zip(vertices, vertices.indices))
        var rotation: [[Int]] = []
        for (i, vertex) in vertices.enumerated() {
            guard let row = rotationSystem[vertex] else { return nil }
            let neighbors = row.compactMap { indices[$0] }
            guard neighbors.count == row.count, !neighbors.contains(i), Set(neighbors).count == neighbors.count else { return nil }
            if let adjacency, Set(adjacency[i]) != Set(neighbors) { return nil }
            rotation.append(neighbors)
        }
        // Each nontrivial component must have Euler characteristic two.
        // An isolate contributes one because faces() enumerates half-edge orbits.
        var expected = 0
        var visited = Set<Int>()
        for i in rotation.indices where visited.insert(i).inserted {
            expected += rotation[i].isEmpty ? 1 : 2
            var pending = [i]
            while let v = pending.popLast() {
                for w in rotation[v] where visited.insert(w).inserted { pending.append(w) }
            }
        }
        guard eulerCharacteristic == expected else { return nil }
        return PlanarityCore.drawing(vertices: vertices, rotation: rotation)
    }
}
