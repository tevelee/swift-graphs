#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Kruskal's algorithm for finding minimum spanning trees.
    ///
    /// This algorithm finds the MST by sorting edges by weight and adding them
    /// to the MST if they don't create a cycle (using Union-Find data structure).
    ///
    /// - Complexity: O(E log E) where E is the number of edges
    public struct Kruskal<
        Graph: EdgeListGraph & IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor
        /// The event type published by Kruskal's algorithm.
        public typealias Event = MinimumSpanningTreeEvent<Vertex, Edge, Weight>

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

        /// Creates a new Kruskal's algorithm.
        ///
        /// - Parameter edgeWeight: The cost definition for edge weights
        @inlinable
        public init(
            edgeWeight: CostDefinition<Graph, Weight>
        ) {
            self.edgeWeight = edgeWeight
        }

        /// Computes the minimum spanning tree using Kruskal's algorithm.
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
            @usableFromInline let observation: AlgorithmObservation<Event>?
            @usableFromInline var components: DisjointSets<Vertex>
            @inlinable var vertices: Set<Vertex> { Set(components.vertices) }
            @usableFromInline var edges: IndexingIterator<[(edge: Edge, source: Int, destination: Int, weight: Weight)]>

            @inlinable init(_ strategy: Kruskal, graph: Graph, observation: AlgorithmObservation<Event>?) {
                self.observation = observation
                components = DisjointSets(graph.vertices())
                var sorted = components.weightedEdges(in: graph, weight: strategy.edgeWeight)
                sorted.sort { first, second in
                    if first.weight == second.weight { return strategy.tieBreak?(first.edge, second.edge) ?? false }
                    return first.weight < second.weight
                }
                edges = sorted.makeIterator()
            }

            @inlinable mutating func next() -> (edge: Edge, weight: Weight)? {
                while !cancellation.hasRunOut, let item = edges.next() {
                    observation?.receive(.edgeExamined(item.edge))
                    let source = components.forest.root(of: item.source)
                    let destination = components.forest.root(of: item.destination)
                    guard source != destination else {
                        observation?.receive(.edgeSkipped(item.edge, reason: "Would create cycle"))
                        continue
                    }
                    components.forest.joinRoots(source, destination)
                    observation?.receive(.edgeAdded(item.edge, weight: item.weight))
                    observation?.receive(.verticesJoined(components.vertices[item.source], components.vertices[item.destination]))
                    return (item.edge, item.weight)
                }
                return nil
            }
        }
    }

    extension Kruskal: SpanningTreeEdgesAlgorithm {
        /// Sorts edges on the first request, then yields each edge that joins two components.
        @inlinable public func spanningTreeEdges(in graph: Graph) -> AlgorithmResults<Edge, Event> {
            AlgorithmResults { observation in
                var selection = Selection(self, graph: graph, observation: observation)
                return AnyIterator { selection.next()?.edge }
            }
        }
    }

#endif
