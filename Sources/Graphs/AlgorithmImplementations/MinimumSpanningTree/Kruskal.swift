#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Kruskal's algorithm for finding minimum spanning trees.
    ///
    /// This algorithm finds the MST by sorting edges by weight and adding them
    /// to the MST if they don't create a cycle (using Union-Find data structure).
    ///
    /// Uses the graph's edge list when available. Otherwise, visits outgoing edges
    /// in vertex order and weighs each undirected link at its first endpoint.
    /// Supply the same weight for both incidences of an undirected edge.
    ///
    /// - Complexity: O(V + E log(E + 1)) time and O(V + E) space.
    public struct Kruskal<
        Graph: IncidenceGraph & VertexListGraph,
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
        @inlinable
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
        /// - Parameter weight: The cost definition for edge weights
        @inlinable
        public init(
            weight: CostDefinition<Graph, Weight>
        ) {
            self.edgeWeight = weight
        }

        /// Selects the minimum spanning forest in algorithm order.
        @inlinable
        public func minimumSpanningForest(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MinimumSpanningForest<Graph, Weight> {
            var selection = Selection(self, graph: graph, observation: observation)
            var edges: [Edge] = []
            // Signed weights can leave the range of the type and return before the last edge.
            var total = RelaxationDistance<Weight>.zero
            while let item = selection.next() {
                edges.append(item.edge)
                total += RelaxationDistance(item.weight)
            }
            return MinimumSpanningForest(unchecked: graph, vertices: selection.vertices, edges: edges, total: total, reverseRows: selection.reverseRows)
        }

        @usableFromInline struct Selection {
            @usableFromInline let cancellation = GraphCancellation(Graph.self)
            @usableFromInline let observation: AlgorithmObservation<Event>?
            @usableFromInline var components: DisjointSets<Vertex>
            @inlinable var vertices: [Vertex] { components.vertices }
            @usableFromInline var reverseRows: [Vertex: [Edge]]?
            @usableFromInline var edges: IndexingIterator<[(edge: Edge, source: Int, destination: Int, weight: Weight)]>

            @inlinable init(_ strategy: Kruskal, graph: Graph, observation: AlgorithmObservation<Event>?) {
                self.observation = observation
                components = cancellation.hasRunOut ? DisjointSets() : DisjointSets(graph.vertices())
                var sorted = components.weightedEdges(in: graph, weight: strategy.edgeWeight, reverseRows: &reverseRows)
                let check = cancellation
                check.sort(&sorted) { first, second in
                    check.prefersSpanningEdge(
                        first.edge,
                        weight: first.weight,
                        over: second.edge,
                        weight: second.weight,
                        breakingTiesBy: strategy.tieBreak
                    )
                }
                edges = sorted.makeIterator()
            }

            @inlinable mutating func next() -> (edge: Edge, weight: Weight)? {
                // Once connected, all remaining edges close cycles. Observers still
                // receive examined and skipped events for the sorted suffix.
                if observation == nil && components.componentCount <= 1 { return nil }
                while !cancellation.hasRunOut, let item = edges.next() {
                    observation?.receive(.edgeExamined(item.edge))
                    guard !cancellation.hasRunOut else { return nil }
                    let source = components.forest.root(of: item.source)
                    let destination = components.forest.root(of: item.destination)
                    guard source != destination else {
                        observation?.receive(.edgeSkipped(item.edge, reason: "Would create cycle"))
                        continue
                    }
                    components.forest.joinRoots(source, destination)
                    observation?.receive(.edgeAdded(item.edge, weight: item.weight))
                    guard !cancellation.hasRunOut else { return nil }
                    observation?.receive(.verticesJoined(components.vertices[item.source], components.vertices[item.destination]))
                    return cancellation.hasRunOut ? nil : (item.edge, item.weight)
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
