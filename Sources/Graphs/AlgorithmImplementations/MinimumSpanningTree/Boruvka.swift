#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Borůvka's algorithm for finding minimum spanning trees.
    ///
    /// This algorithm finds the MST by repeatedly finding the minimum weight edge
    /// for each component and adding them to the MST, then merging components.
    ///
    /// Uses the graph's edge list when available. Otherwise, visits outgoing edges
    /// in vertex order and weighs each undirected link at its first endpoint.
    /// Supply the same weight for both incidences of an undirected edge.
    ///
    /// - Complexity: O((V + E) log(V + 1)) time and O(V + E) space.
    public struct Boruvka<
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
        /// The event type published by Boruvka's algorithm.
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

        /// Creates a new Borůvka's algorithm.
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
            let cancellation = GraphCancellation(Graph.self)
            var components = cancellation.hasRunOut ? DisjointSets() : DisjointSets(graph.vertices())

            var mstEdges: [Edge] = []
            var total = RelaxationDistance<Weight>.zero

            var reverseRows: [Vertex: [Edge]]?
            let allEdges = components.weightedEdges(in: graph, weight: edgeWeight, reverseRows: &reverseRows) {
                observation?.receive(.edgeExamined($0))
            }
            var iteration = 0

            // Two components can choose the same edge, and a later round finds each rejected edge again.
            // Observers hear about every edge once.
            var isUndecided = observation == nil ? [] : [Bool](repeating: true, count: allEdges.count)
            func skip(_ index: Int) {
                guard let observation, isUndecided[index] else { return }
                isUndecided[index] = false
                observation.receive(.edgeSkipped(allEdges[index].edge, reason: "Vertices already in same component"))
            }

            rounds: while components.componentCount > 1 && !allEdges.isEmpty && !cancellation.hasRunOut {
                var cheapest = [Int?](repeating: nil, count: components.vertices.count)
                func prefers(_ index: Int, over current: Int?) -> Bool {
                    guard let current else { return true }
                    let a = allEdges[index]
                    let b = allEdges[current]
                    return cancellation.prefersSpanningEdge(a.edge, weight: a.weight, over: b.edge, weight: b.weight, breakingTiesBy: tieBreak)
                }
                for (index, item) in allEdges.enumerated() {
                    guard !cancellation.hasRunOut else { break rounds }
                    let source = components.forest.root(of: item.source)
                    let destination = components.forest.root(of: item.destination)
                    guard source != destination else {
                        skip(index)
                        continue
                    }
                    if prefers(index, over: cheapest[source]) {
                        cheapest[source] = index
                    }
                    guard !cancellation.hasRunOut else { break rounds }
                    if prefers(index, over: cheapest[destination]) {
                        cheapest[destination] = index
                    }
                }

                let previousCount = components.componentCount
                for case let index? in cheapest {
                    guard !cancellation.hasRunOut else { break rounds }
                    let item = allEdges[index]
                    let source = components.forest.root(of: item.source)
                    let destination = components.forest.root(of: item.destination)
                    guard source != destination else {
                        skip(index)
                        continue
                    }
                    if observation != nil { isUndecided[index] = false }
                    components.forest.joinRoots(source, destination)
                    mstEdges.append(item.edge)
                    total += RelaxationDistance(item.weight)
                    guard !cancellation.hasRunOut else { break rounds }
                    observation?.receive(.edgeAdded(item.edge, weight: item.weight))
                    guard !cancellation.hasRunOut else { break rounds }
                    observation?.receive(.verticesJoined(components.vertices[item.source], components.vertices[item.destination]))
                }
                guard !cancellation.hasRunOut else { break }
                observation?.receive(.componentMergeFinished(iteration))
                iteration += 1
                if components.componentCount == previousCount { break }
            }
            for index in isUndecided.indices {
                guard !cancellation.hasRunOut else { break }
                skip(index)
            }

            return MinimumSpanningForest(unchecked: graph, vertices: components.vertices, edges: mstEdges, total: total, reverseRows: reverseRows)
        }
    }

#endif
