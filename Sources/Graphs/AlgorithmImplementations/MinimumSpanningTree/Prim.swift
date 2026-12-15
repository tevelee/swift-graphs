#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Prim's algorithm for finding minimum spanning trees.
    ///
    /// This algorithm finds the MST by starting from a vertex and greedily adding
    /// the minimum weight edge that connects a vertex in the MST to a vertex not in the MST.
    ///
    /// - Complexity: O(E log V) where E is the number of edges and V is the number of vertices
    public struct Prim<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Equatable
    {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor
        /// The event type published by Prim's algorithm.
        public typealias Event = MinimumSpanningTreeEvent<Vertex, Edge, Weight>

        /// A priority queue item for Prim's algorithm.
        @usableFromInline
        struct PriorityItem {
            @usableFromInline
            let weight: Weight
            @usableFromInline
            let edge: Edge
            @usableFromInline
            let destination: Vertex
            @usableFromInline let tieBreak: ((Edge, Edge) -> Bool)?

            @inlinable
            init(weight: Weight, edge: Edge, destination: Vertex, tieBreak: ((Edge, Edge) -> Bool)?) {
                self.tieBreak = tieBreak
                self.weight = weight
                self.edge = edge
                self.destination = destination
            }
        }

        @usableFromInline var tieBreak: ((Edge, Edge) -> Bool)?

        /// Uses a strict weak ordering to choose between equal-weight edges only.
        public func breakingTies(by precedes: @escaping (Edge, Edge) -> Bool) -> Self {
            var copy = self
            copy.tieBreak = precedes
            return copy
        }

        /// The edge weight definition.
        @usableFromInline
        let edgeWeight: CostDefinition<Graph, Weight>
        /// The starting vertex for the algorithm.
        @usableFromInline
        var startVertex: Vertex?

        /// Spans only the component containing this vertex, using the configured edge weights.
        public func startingAt(_ vertex: Vertex) -> Self {
            var copy = self
            copy.startVertex = vertex
            return copy
        }

        /// Creates a new Prim's algorithm.
        ///
        /// - Parameters:
        ///   - edgeWeight: The cost definition for edge weights
        ///   - startVertex: An explicit root limits coverage to its component. Omit it to span every component.
        @inlinable
        public init(
            edgeWeight: CostDefinition<Graph, Weight>,
            startVertex: Vertex? = nil
        ) {
            self.edgeWeight = edgeWeight
            self.startVertex = startVertex
        }

        /// Computes the minimum spanning tree using Prim's algorithm.
        ///
        /// - Parameters:
        ///   - graph: The graph to find the MST for
        ///   - observation: An optional observation of algorithm progress.
        /// - Returns: The minimum spanning tree result
        @inlinable public func minimumSpanningTree(
            on graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> MinimumSpanningTree<Vertex, Edge, Weight> {
            var selection = Selection(self, graph: graph, observation: observation)
            var edges: [Edge] = []
            var total = Weight.zero
            while let item = selection.next() {
                edges.append(item.edge)
                total += item.weight
            }
            return MinimumSpanningTree(edges: edges, totalWeight: total, vertices: selection.vertices, members: graph.membershipDescriptors(for: edges))
        }

        @usableFromInline struct Selection {
            @usableFromInline let cancellation = GraphCancellation(Graph.self)
            @usableFromInline let graph: Graph
            @usableFromInline let observation: AlgorithmObservation<Event>?
            @usableFromInline let edgeWeight: CostDefinition<Graph, Weight>
            @usableFromInline let tieBreak: ((Edge, Edge) -> Bool)?
            @usableFromInline let vertexCount: Int
            @usableFromInline var queue = PriorityQueue<PriorityItem>()
            @usableFromInline var vertices: Set<Vertex> = []
            @usableFromInline var roots: Graph.Vertices.Iterator?
            @usableFromInline var explicitRoot: Vertex?
            @usableFromInline var pending: Vertex?

            @inlinable init(_ strategy: Prim, graph: Graph, observation: AlgorithmObservation<Event>?) {
                self.graph = graph
                self.observation = observation
                edgeWeight = strategy.edgeWeight
                tieBreak = strategy.tieBreak
                vertexCount = graph.vertexCount
                explicitRoot = strategy.startVertex
                if explicitRoot == nil {
                    roots = graph.vertices().makeIterator()
                    vertices.reserveCapacity(vertexCount)
                }
            }

            @inlinable mutating func next() -> (edge: Edge, weight: Weight)? {
                while !cancellation.hasRunOut {
                    // Defer reading the accepted vertex's edges until the next request.
                    if let vertex = pending {
                        pending = nil
                        observation?.receive(.vertexExamined(vertex))
                        for edge in graph.outgoingEdges(of: vertex) {
                            guard let destination = graph.destination(of: edge), !vertices.contains(destination) else { continue }
                            observation?.receive(.edgeExamined(edge))
                            queue.enqueue(PriorityItem(weight: edgeWeight.costToExplore(edge, graph), edge: edge, destination: destination, tieBreak: tieBreak))
                        }
                    }
                    guard vertices.count < vertexCount else { return nil }
                    if let item = queue.dequeue() {
                        observation?.receive(.edgeExamined(item.edge))
                        guard vertices.insert(item.destination).inserted else {
                            observation?.receive(.edgeSkipped(item.edge, reason: "Destination already in MST"))
                            continue
                        }
                        pending = item.destination
                        observation?.receive(.edgeAdded(item.edge, weight: item.weight))
                        return (item.edge, item.weight)
                    }
                    guard let root = explicitRoot ?? roots?.next() else { return nil }
                    explicitRoot = nil
                    if vertices.insert(root).inserted { pending = root }
                }
                return nil
            }
        }
    }

    extension Prim: SpanningTreeEdgesAlgorithm {
        /// Yields each accepted edge before expanding its destination.
        @inlinable public func spanningTreeEdges(in graph: Graph) -> AlgorithmResults<Edge, Event> {
            AlgorithmResults { observation in
                var selection = Selection(self, graph: graph, observation: observation)
                return AnyIterator { selection.next()?.edge }
            }
        }
    }

    extension Prim.PriorityItem: Comparable {
        @inlinable
        static func < (lhs: Self, rhs: Self) -> Bool {
            if lhs.weight == rhs.weight { return lhs.tieBreak?(lhs.edge, rhs.edge) ?? false }
            return lhs.weight < rhs.weight
        }

        @inlinable
        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.weight == rhs.weight && !(lhs < rhs) && !(rhs < lhs)
        }
    }
#endif
