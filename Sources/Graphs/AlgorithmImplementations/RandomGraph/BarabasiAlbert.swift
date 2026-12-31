/// Barabasi-Albert random graph generation algorithm.
///
/// This algorithm generates scale-free networks using preferential attachment.
/// New vertices are more likely to connect to vertices with higher degrees.
/// Each new vertex attempts to connect to distinct earlier vertices in this batch.
/// Each successful insertion contributes one to the degree of both endpoints.
/// A refused edge consumes an attempt without changing either degree.
///
/// - Complexity: O((V + A) log V) time and O(V) extra space for V vertices and A attachment
///   attempts, assuming constant-time graph operations. Observing the full candidate lists
///   adds time proportional to the total number of candidates reported.
#if GRAPHS_USES_TRAITS && !GRAPHS_GENERATION
    @available(*, unavailable, message: "Enable the \"Generation\" trait of swift-graphs in Package.swift.")
#endif
public struct BarabasiAlbert<Graph: MutableGraph>: RandomGraphAlgorithm, Sendable where Graph.VertexDescriptor: Hashable {
    /// The vertex type of the graph.
    public typealias Vertex = Graph.VertexDescriptor

    /// An event emitted while generating a Barabasi-Albert graph.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// A vertex was added.
        case vertexAdded(Vertex)
        /// An edge was added between two vertices.
        case edgeAdded(source: Vertex, destination: Vertex)
        /// A preferential-attachment target was selected.
        case targetSelected(Vertex, candidates: [Vertex])
        /// The target gained an edge. The degree counts edges added by this call.
        case degreeUpdated(Vertex, degree: Int)
    }

    /// Typed selectors for Barabasi-Albert events.
    public enum EventCases {
        /// Selects added vertices.
        public static var vertexAdded: AlgorithmEventCase<Event, Vertex> {
            .init {
                guard case .vertexAdded(let vertex) = $0 else { return nil }
                return vertex
            }
        }

        /// Selects added edges.
        public static var edgeAdded: AlgorithmEventCase<Event, (source: Vertex, destination: Vertex)> {
            .init {
                guard case .edgeAdded(let source, let destination) = $0 else { return nil }
                return (source, destination)
            }
        }

        /// Selects preferential-attachment targets.
        public static var targetSelected: AlgorithmEventCase<Event, (target: Vertex, candidates: [Vertex])> {
            .init {
                guard case .targetSelected(let target, let candidates) = $0 else { return nil }
                return (target, candidates)
            }
        }

        /// Selects degree updates.
        public static var degreeUpdated: AlgorithmEventCase<Event, (vertex: Vertex, degree: Int)> {
            .init {
                guard case .degreeUpdated(let vertex, let degree) = $0 else { return nil }
                return (vertex, degree)
            }
        }
    }

    /// The result of the Barabasi-Albert algorithm.
    @usableFromInline
    struct Result {
        @usableFromInline
        let graph: Graph
        @usableFromInline
        let vertices: [Vertex]
        @usableFromInline
        let edges: [(Vertex, Vertex)]
        @usableFromInline
        let degreeDistribution: [Vertex: Int]
    }

    /// The number of earlier vertices that each new vertex joins.
    @usableFromInline
    let edgesPerVertex: Int

    /// Creates a new Barabasi-Albert algorithm.
    ///
    /// - Parameter edgesPerVertex: The number of distinct earlier vertices that each new vertex joins, at least one.
    ///   The first vertices join every earlier vertex. A large graph has an average degree of about twice this number,
    ///   because each edge counts at both ends.
    @inlinable
    public init(edgesPerVertex: Int) {
        self.edgesPerVertex = edgesPerVertex
    }

    /// Appends a random Barabasi-Albert graph to an existing graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to append to (modified in place)
    ///   - vertexCount: The number of vertices to add
    ///   - generator: The random number generator to use
    ///   - observation: An optional observation of algorithm progress.
    @inlinable
    public func appendRandomGraph<RNG: RandomNumberGenerator>(
        into graph: inout Graph,
        vertexCount: Int,
        using generator: inout RNG,
        observation: AlgorithmObservation<Event>? = nil
    ) {
        #if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
            guard vertexCount > 0 else { return }

            // Only vertices created by this call participate in attachment.
            var vertices: [Vertex] = []
            var weights = AttachmentWeights(capacity: vertexCount)
            var selected: [(position: Int, degree: Int)] = []
            for index in 0 ..< vertexCount {
                let newVertex = graph.addVertex()
                observation?.receive(.vertexAdded(newVertex))

                // Draw without replacement. Even a refused edge consumes one attempt.
                let attempts = min(index, max(1, edgesPerVertex))
                var candidates: [Vertex] = observation == nil ? [] : vertices
                selected.removeAll(keepingCapacity: true)
                var newDegree = 0
                for attempt in 0 ..< attempts {
                    let (position, candidateIndex, degree) = weights.draw(using: &generator)
                    let target = vertices[position]
                    if let observation {
                        observation.receive(.targetSelected(target, candidates: candidates))
                        if attempt + 1 < attempts { candidates.remove(at: candidateIndex) }
                    }
                    guard graph.addEdge(from: newVertex, to: target) != nil else {
                        selected.append((position, degree))
                        continue
                    }
                    newDegree += 1
                    selected.append((position, degree + 1))
                    observation?.receive(.edgeAdded(source: newVertex, destination: target))
                    observation?.receive(.degreeUpdated(target, degree: degree + 1))
                }

                // Only these vertices can have changed degree during this round.
                guard index + 1 < vertexCount else { break }
                for target in selected {
                    weights.insert(target.position, degree: target.degree)
                }
                vertices.append(newVertex)
                weights.insert(index, degree: newDegree)
            }
        #else
            disabledTrait()
        #endif
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
    /// A sum tree over insertion order. Each subtree also counts available vertices
    /// so a round with only isolated candidates can draw uniformly from that same order.
    @usableFromInline
    struct AttachmentWeights {
        private struct Total {
            var degree = 0
            var count = 0
        }

        private let firstLeaf: Int
        private var tree: [Total]

        @usableFromInline
        init(capacity: Int) {
            var size = 1
            while size < capacity { size *= 2 }
            firstLeaf = size
            tree = Array(repeating: Total(), count: 2 * size)
        }

        @usableFromInline
        mutating func insert(_ index: Int, degree: Int) {
            update(firstLeaf + index, to: Total(degree: degree, count: 1))
        }

        @usableFromInline
        mutating func draw<RNG: RandomNumberGenerator>(
            using generator: inout RNG
        ) -> (position: Int, candidateIndex: Int, degree: Int) {
            let uniform = tree[1].degree == 0
            let total = uniform ? tree[1].count : tree[1].degree
            var rank = Int.random(in: 0 ..< total, using: &generator)
            // The degree rank selects a leaf. Count available leaves skipped
            // on right turns to locate it in the observer's candidate list.
            var candidateIndex = 0
            var node = 1
            while node < firstLeaf {
                node *= 2
                let left = uniform ? tree[node].count : tree[node].degree
                if rank >= left {
                    candidateIndex += tree[node].count
                    rank -= left
                    node += 1
                }
            }
            let degree = tree[node].degree
            update(node, to: Total())
            return (node - firstLeaf, candidateIndex, degree)
        }

        private mutating func update(_ leaf: Int, to value: Total) {
            tree[leaf] = value
            var node = leaf / 2
            while node > 0 {
                let left = tree[node * 2]
                let right = tree[node * 2 + 1]
                tree[node] = Total(degree: left.degree + right.degree, count: left.count + right.count)
                node /= 2
            }
        }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_GENERATION
    @available(*, unavailable, message: "Enable the \"Generation\" trait of swift-graphs in Package.swift.")
#endif
extension BarabasiAlbert.Event: Sendable where Graph.VertexDescriptor: Sendable {}
