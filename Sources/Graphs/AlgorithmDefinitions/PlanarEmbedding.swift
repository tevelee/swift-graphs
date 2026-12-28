extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
    /// Finds a planar embedding or a certificate of nonplanarity.
    /// The Planarity trait provides `.leftRight()`.
    ///
    /// - Parameter algorithm: The planar embedding algorithm to use.
    /// - Returns: `.planar` with a combinatorial embedding (rotation system) if the graph is
    ///   planar, otherwise `.nonPlanar` with a Kuratowski subgraph certificate.
    @inlinable
    public func planarEmbedding(
        using algorithm: some PlanarEmbeddingAlgorithm<Self>
    ) -> PlanarEmbeddingResult<VertexDescriptor> {
        algorithm.planarEmbedding(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
        /// Computes a planar embedding of the graph using the Left-Right algorithm as the default.
        ///
        /// - Returns: `.planar` with a combinatorial embedding (rotation system) if the graph is
        ///   planar, otherwise `.nonPlanar` with a Kuratowski subgraph certificate.
        @inlinable
        public func planarEmbedding() -> PlanarEmbeddingResult<VertexDescriptor> {
            planarEmbedding(using: .leftRight())
        }
    }
#endif

/// A protocol for algorithms that compute a planar embedding of a graph.
public protocol PlanarEmbeddingAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph & EdgeListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Computes a planar embedding of the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to embed.
    ///   - observation: An optional algorithm observation.
    /// - Returns: The planar embedding result.
    func planarEmbedding(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> PlanarEmbeddingResult<Graph.VertexDescriptor>
}

extension ObservedAlgorithm: PlanarEmbeddingAlgorithm
where Base: PlanarEmbeddingAlgorithm {
    // swift-format-ignore
    #if compiler(>=6.2) && compiler(<6.3)
        // Swift 6.2 needs a distinct witness name to reconstruct observed results in debug builds.
        @_spi(Swift62)
        @_implements(PlanarEmbeddingAlgorithm, Graph)
        public typealias EmbeddingGraph = Base.Graph
    #endif
    public typealias Graph = Base.Graph

    @inlinable
    public func planarEmbedding(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> PlanarEmbeddingResult<Base.Graph.VertexDescriptor> {
        withObservation(observation) { base, combined in base.planarEmbedding(in: graph, observation: combined) }
    }
}

// MARK: - Result Types

/// The result of a planar embedding algorithm: either a planar embedding or a certificate
/// of non-planarity.
public enum PlanarEmbeddingResult<Vertex: Hashable> {
    /// The graph is planar; carries a combinatorial embedding (rotation system).
    case planar(PlanarEmbedding<Vertex>)
    /// The graph is non-planar; carries a Kuratowski subgraph (a K5 or K3,3 subdivision).
    case nonPlanar(KuratowskiSubgraph<Vertex>)

    /// Whether the graph is planar.
    @inlinable
    public var isPlanar: Bool {
        if case .planar = self { true } else { false }
    }

    /// The planar embedding, if the graph is planar.
    @inlinable
    public var embedding: PlanarEmbedding<Vertex>? {
        if case .planar(let embedding) = self { embedding } else { nil }
    }

    /// The Kuratowski subgraph certificate, if the graph is non-planar.
    @inlinable
    public var kuratowskiSubgraph: KuratowskiSubgraph<Vertex>? {
        if case .nonPlanar(let subgraph) = self { subgraph } else { nil }
    }
}

extension PlanarEmbeddingResult: Sendable where Vertex: Sendable {}

/// A combinatorial planar embedding represented as a rotation system: for each vertex, the
/// clockwise cyclic order of its incident edges (given as the ordered list of neighbors).
public struct PlanarEmbedding<Vertex: Hashable> {
    /// The clockwise neighbor order around each vertex.
    public let rotationSystem: [Vertex: [Vertex]]

    /// Each row owns a contiguous range of half-edges. Adding the local
    /// neighbor index to the row offset identifies one directed edge.
    @usableFromInline
    let positions: [Vertex: (offset: Int, indices: [Vertex: Int])]

    @usableFromInline
    let halfEdgeCount: Int

    /// Creates a planar embedding from a rotation system.
    ///
    /// - Parameter rotationSystem: The clockwise neighbor order around each vertex.
    @inlinable
    public init(rotationSystem: [Vertex: [Vertex]]) {
        self.rotationSystem = rotationSystem
        var positions: [Vertex: (offset: Int, indices: [Vertex: Int])] = [:]
        positions.reserveCapacity(rotationSystem.count)
        var offset = 0
        for (vertex, neighbors) in rotationSystem {
            var map: [Vertex: Int] = [:]
            map.reserveCapacity(neighbors.count)
            for (index, neighbor) in neighbors.enumerated() { map[neighbor] = index }
            positions[vertex] = (offset, map)
            offset += neighbors.count
        }
        self.positions = positions
        halfEdgeCount = offset
    }

    /// The number of vertices in the embedding.
    @inlinable
    public var vertexCount: Int { rotationSystem.count }

    /// The number of undirected edges in the embedding.
    @inlinable
    public var edgeCount: Int { halfEdgeCount / 2 }

    /// The clockwise neighbor order around `vertex`.
    @inlinable
    public func neighbors(of vertex: Vertex) -> [Vertex] {
        rotationSystem[vertex] ?? []
    }

    /// The boundary walks of the embedding, including each component's outer face.
    /// Isolated vertices contribute no walks. Returns an empty array if the rotation
    /// fails the structural checks described by ``isValid``.
    @inlinable
    public func faces() -> [[Vertex]] { walkFaces(.all)?.faces ?? [] }

    /// The number of faces in the embedding, or zero for a malformed rotation.
    @inlinable
    public var faceCount: Int { walkFaces(.count)?.count ?? 0 }

    /// The first longest boundary returned by ``faces()``, or an empty array
    /// when there are no boundaries or the rotation is malformed.
    @inlinable
    public var outerFace: [Vertex] { walkFaces(.longest)?.longest ?? [] }

    @usableFromInline
    enum FaceQuery { case all, count, longest }

    /// A valid rotation partitions the directed edges into closed walks.
    /// Discard partial results if a walk cannot return to its starting edge.
    @inlinable
    func walkFaces(_ query: FaceQuery) -> (faces: [[Vertex]], count: Int, longest: [Vertex])? {
        var faces: [[Vertex]] = []
        var longest: [Vertex] = []
        var visited = Array(repeating: false, count: halfEdgeCount)
        var count = 0
        for (vertex, neighbors) in rotationSystem {
            guard let row = positions[vertex], row.indices.count == neighbors.count else { return nil }
            for (index, neighbor) in neighbors.enumerated() {
                let start = row.offset + index
                if visited[start] { continue }
                var face: [Vertex] = []
                var current = start
                var from = vertex
                var to = neighbor
                repeat {
                    guard !visited[current], from != to, let next = positions[to],
                        let reverse = next.indices[from], let rotation = rotationSystem[to]
                    else { return nil }
                    visited[current] = true
                    if query != .count { face.append(from) }
                    // Turn counterclockwise from the incoming half-edge.
                    let outgoing = reverse == 0 ? rotation.count - 1 : reverse - 1
                    current = next.offset + outgoing
                    from = to
                    to = rotation[outgoing]
                } while current != start
                count += 1
                switch query {
                    case .all: faces.append(face)
                    case .longest: if face.count > longest.count { longest = face }
                    case .count: break
                }
            }
        }
        return (faces, count, longest)
    }

    /// The Euler characteristic `V - E + F`. Each connected planar component
    /// with an edge contributes two, and each isolated vertex contributes one.
    @inlinable
    public var eulerCharacteristic: Int {
        vertexCount - edgeCount + faceCount
    }

    /// Whether the rotation describes a simple undirected graph. Neighbors
    /// must be distinct, different from the vertex, and listed reciprocally.
    /// This structural check does not test the genus of the rotation.
    @inlinable
    public var isValid: Bool {
        for (vertex, neighbors) in rotationSystem {
            guard positions[vertex]?.indices.count == neighbors.count else { return false }
            for neighbor in neighbors {
                guard neighbor != vertex, positions[neighbor]?.indices[vertex] != nil else {
                    return false
                }
            }
        }
        return true
    }
}

extension PlanarEmbedding: Sendable where Vertex: Sendable {}

/// A Kuratowski subgraph: a subdivision of K5 or K3,3 that certifies non-planarity
/// (by Kuratowski's theorem, every non-planar graph contains one).
public struct KuratowskiSubgraph<Vertex: Hashable> {
    /// Which forbidden minor the subgraph is a subdivision of.
    public enum Kind: Sendable {
        /// A subdivision of K5 (the complete graph on five vertices).
        case k5
        /// A subdivision of K3,3 (the complete bipartite graph on 3+3 vertices).
        case k33
    }

    /// Whether this is a K5 or K3,3 subdivision.
    public let kind: Kind
    /// The branch vertices (degree-3+ vertices: 5 for K5, 6 for K3,3).
    public let branchVertices: [Vertex]
    /// The edges of the subgraph, each as a two-element `[u, v]` pair.
    public let edges: [[Vertex]]

    /// Creates a Kuratowski subgraph certificate.
    @inlinable
    public init(kind: Kind, branchVertices: [Vertex], edges: [[Vertex]]) {
        self.kind = kind
        self.branchVertices = branchVertices
        self.edges = edges
    }

    /// The number of edges in the subgraph.
    @inlinable
    public var edgeCount: Int { edges.count }
}

extension KuratowskiSubgraph: Sendable where Vertex: Sendable {}

extension PlanarEmbeddingAlgorithm {
    /// Computes a planar embedding without observing algorithm events.
    @inlinable
    public func planarEmbedding(in graph: Graph) -> PlanarEmbeddingResult<Graph.VertexDescriptor> {
        planarEmbedding(in: graph, observation: nil)
    }
}
