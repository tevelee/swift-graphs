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
            var selection = Selection(self, graph: graph, observation: observation)
            var edges: [Edge] = []
            var total = RelaxationDistance<Weight>.zero
            while let edge = selection.next(accumulating: { total += RelaxationDistance($0) }) {
                edges.append(edge)
            }
            return MinimumSpanningForest(
                unchecked: graph,
                vertices: selection.components.vertices,
                edges: edges,
                total: total,
                reverseRows: selection.reverseRows
            )
        }

        @usableFromInline struct Selection {
            @usableFromInline let cancellation = GraphCancellation(Graph.self)
            @usableFromInline let observation: AlgorithmObservation<Event>?
            @usableFromInline let tieBreak: ((Edge, Edge) -> Bool)?
            @usableFromInline var components: DisjointSets<Vertex>
            @usableFromInline var reverseRows: [Vertex: [Edge]]?
            @usableFromInline let edges: [(edge: Edge, source: Int, destination: Int, weight: Weight)]
            @usableFromInline var isUndecided: [Bool]
            @usableFromInline var candidates = [Int]().makeIterator()
            @usableFromInline var previousCount = 0
            @usableFromInline var iteration = 0

            @inlinable init(_ strategy: Boruvka, graph: Graph, observation: AlgorithmObservation<Event>?) {
                self.observation = observation
                tieBreak = strategy.tieBreak
                components = cancellation.hasRunOut ? DisjointSets() : DisjointSets(graph.vertices())
                edges = components.weightedEdges(in: graph, weight: strategy.edgeWeight, reverseRows: &reverseRows) {
                    observation?.receive(.edgeExamined($0))
                }
                isUndecided = observation == nil ? [] : [Bool](repeating: true, count: edges.count)
            }

            // Two components can choose the same edge. Report its fate just once across all rounds.
            @inlinable mutating func skip(_ index: Int) {
                guard let observation, isUndecided[index] else { return }
                isUndecided[index] = false
                observation.receive(.edgeSkipped(edges[index].edge, reason: "Vertices already in same component"))
            }

            @inlinable func prefers(_ index: Int, over current: Int) -> Bool {
                guard current >= 0 else { return true }
                let a = edges[index]
                let b = edges[current]
                return cancellation.prefersSpanningEdge(a.edge, weight: a.weight, over: b.edge, weight: b.weight, breakingTiesBy: tieBreak)
            }

            // Freeze the choices for the entire round before joining any components.
            @inlinable mutating func beginRound() {
                previousCount = components.componentCount
                // Roots stay fixed during the scan. Cache them when links outnumber
                // vertices, but avoid walking every isolate in a sparse forest.
                var roots: [Int] = []
                if edges.count > components.vertices.count {
                    roots.reserveCapacity(components.vertices.count)
                    for vertex in components.vertices.indices {
                        guard !cancellation.hasRunOut else { return }
                        roots.append(components.forest.root(of: vertex))
                    }
                }
                // A negative index marks a component without a crossing edge.
                var cheapest = [Int](repeating: -1, count: components.vertices.count)
                for (index, item) in edges.enumerated() {
                    guard !cancellation.hasRunOut else { return }
                    let source = roots.isEmpty ? components.forest.root(of: item.source) : roots[item.source]
                    let destination = roots.isEmpty ? components.forest.root(of: item.destination) : roots[item.destination]
                    guard source != destination else {
                        skip(index)
                        continue
                    }
                    if prefers(index, over: cheapest[source]) {
                        cheapest[source] = index
                    }
                    guard !cancellation.hasRunOut else { return }
                    if prefers(index, over: cheapest[destination]) {
                        cheapest[destination] = index
                    }
                }
                candidates = cheapest.makeIterator()
            }

            @inlinable mutating func next(accumulating addWeight: (Weight) -> Void) -> Edge? {
                while !cancellation.hasRunOut {
                    while let index = candidates.next() {
                        guard index >= 0 else { continue }
                        guard !cancellation.hasRunOut else { return nil }
                        let item = edges[index]
                        let source = components.forest.root(of: item.source)
                        let destination = components.forest.root(of: item.destination)
                        guard source != destination else {
                            skip(index)
                            continue
                        }
                        if observation != nil { isUndecided[index] = false }
                        components.forest.joinRoots(source, destination)
                        addWeight(item.weight)
                        guard !cancellation.hasRunOut else { return nil }
                        observation?.receive(.edgeAdded(item.edge, weight: item.weight))
                        guard !cancellation.hasRunOut else { return nil }
                        observation?.receive(.verticesJoined(components.vertices[item.source], components.vertices[item.destination]))
                        return cancellation.hasRunOut ? nil : item.edge
                    }
                    guard !cancellation.hasRunOut else { return nil }
                    if previousCount > 0 {
                        observation?.receive(.componentMergeFinished(iteration))
                        iteration += 1
                        guard !cancellation.hasRunOut else { return nil }
                        if components.componentCount == previousCount { break }
                    }
                    guard components.componentCount > 1, !edges.isEmpty else { break }
                    beginRound()
                }
                for index in isUndecided.indices {
                    guard !cancellation.hasRunOut else { return nil }
                    skip(index)
                }
                return nil
            }
        }
    }

    extension Boruvka: SpanningTreeEdgesAlgorithm {
        /// Weighs all edges on the first request. Each round finds the cheapest edge
        /// for every component, then yields one accepted edge per request.
        @inlinable public func spanningTreeEdges(in graph: Graph) -> AlgorithmResults<Edge, Event> {
            AlgorithmResults { observation in
                var selection = Selection(self, graph: graph, observation: observation)
                return AnyIterator { selection.next(accumulating: { _ in }) }
            }
        }
    }

#endif
