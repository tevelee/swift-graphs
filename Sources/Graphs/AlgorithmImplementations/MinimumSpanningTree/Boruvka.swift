#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Borůvka's algorithm for finding minimum spanning trees.
    ///
    /// This algorithm finds the MST by repeatedly finding the minimum weight edge
    /// for each component and adding them to the MST, then merging components.
    ///
    /// - Complexity: O(E log V) where E is the number of edges and V is the number of vertices
    public struct Boruvka<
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
        /// The event type published by Boruvka's algorithm.
        public typealias Event = MinimumSpanningTreeEvent<Vertex, Edge, Weight>

        /// The edge weight definition.
        @usableFromInline
        let edgeWeight: CostDefinition<Graph, Weight>

        /// Creates a new Borůvka's algorithm.
        ///
        /// - Parameter edgeWeight: The cost definition for edge weights
        @inlinable
        public init(
            edgeWeight: CostDefinition<Graph, Weight>
        ) {
            self.edgeWeight = edgeWeight
        }

        /// Computes the minimum spanning tree using Borůvka's algorithm.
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

            var mstEdges: [Edge] = []
            var totalWeight = Weight.zero

            let allEdges = components.weightedEdges(in: graph, weight: edgeWeight) { observation?.receive(.edgeExamined($0)) }
            var iteration = 0

            while components.componentCount > 1 && !allEdges.isEmpty {
                var cheapest = [Int?](repeating: nil, count: components.vertices.count)
                for (index, item) in allEdges.enumerated() {
                    let source = components.forest.root(of: item.source)
                    let destination = components.forest.root(of: item.destination)
                    guard source != destination else { continue }
                    if cheapest[source].map({ item.weight < allEdges[$0].weight }) ?? true {
                        cheapest[source] = index
                    }
                    if cheapest[destination].map({ item.weight < allEdges[$0].weight }) ?? true {
                        cheapest[destination] = index
                    }
                }

                let previousCount = components.componentCount
                for case let index? in cheapest {
                    let item = allEdges[index]
                    let source = components.forest.root(of: item.source)
                    let destination = components.forest.root(of: item.destination)
                    guard source != destination else {
                        observation?.receive(.edgeSkipped(item.edge, reason: "Vertices already in same component"))
                        continue
                    }
                    components.forest.joinRoots(source, destination)
                    mstEdges.append(item.edge)
                    totalWeight += item.weight
                    observation?.receive(.edgeAdded(item.edge, weight: item.weight))
                    observation?.receive(.verticesJoined(components.vertices[item.source], components.vertices[item.destination]))
                }
                observation?.receive(.componentMergeFinished(iteration))
                iteration += 1
                if components.componentCount == previousCount { break }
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
