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
        @inlinable
        public func minimumSpanningTree(
            on graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> MinimumSpanningTree<Vertex, Edge, Weight> {
            var components = DisjointSets(graph.vertices())

            var sortedEdges = components.weightedEdges(in: graph, weight: edgeWeight)
            sortedEdges.sort { $0.weight < $1.weight }
            var mstEdges: [Edge] = []
            var totalWeight = Weight.zero

            for item in sortedEdges {
                observation?.receive(.edgeExamined(item.edge))
                let source = components.forest.root(of: item.source)
                let destination = components.forest.root(of: item.destination)
                if source != destination {
                    components.forest.joinRoots(source, destination)
                    mstEdges.append(item.edge)
                    totalWeight += item.weight
                    observation?.receive(.edgeAdded(item.edge, weight: item.weight))
                    observation?.receive(.verticesJoined(components.vertices[item.source], components.vertices[item.destination]))
                } else {
                    observation?.receive(.edgeSkipped(item.edge, reason: "Would create cycle"))
                }
            }

            return MinimumSpanningTree(
                edges: mstEdges,
                totalWeight: totalWeight,
                vertices: Set(components.vertices),
                members: graph.membershipDescriptors(for: mstEdges)
            )
        }
    }

#endif
