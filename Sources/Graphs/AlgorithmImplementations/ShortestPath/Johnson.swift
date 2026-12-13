#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// Johnson's algorithm for computing shortest paths between all pairs of vertices.
    ///
    /// Johnson's algorithm is a method for finding shortest paths between all pairs of vertices
    /// in a sparse graph. It works by reweighting the graph to eliminate negative edges,
    /// then running Dijkstra's algorithm from each vertex.
    ///
    /// - Complexity: O(V² log V + VE) where V is the number of vertices and E is the number of edges
    public struct Johnson<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >
    where
        Graph.VertexDescriptor: Hashable,
        Weight: AdditiveArithmetic
    {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        public struct EdgeReweighting {
            public let edge: Edge
            public let weight: Weight

            @inlinable
            public init(edge: Edge, weight: Weight) {
                self.edge = edge
                self.weight = weight
            }
        }

        public enum Event {
            case vertexExamined(Vertex)
            case edgeExamined(Edge)
            case edgeReweighted(EdgeReweighting)
            case dijkstraStarted(Vertex)
            case dijkstraCompleted(Vertex)
            case negativeCycleDetected
        }

        public enum EventCases {
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .init {
                    guard case .edgeExamined(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var edgeReweighted: AlgorithmEventCase<Event, EdgeReweighting> {
                .init {
                    guard case .edgeReweighted(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var dijkstraStarted: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .dijkstraStarted(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var dijkstraCompleted: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .dijkstraCompleted(let value) = $0 else { return nil }
                    return value
                }
            }
            public static var negativeCycleDetected: AlgorithmEventCase<Event, Void> {
                .init {
                    guard case .negativeCycleDetected = $0 else { return nil }
                    return ()
                }
            }
        }

        @usableFromInline
        let edgeWeight: CostDefinition<Graph, Weight>

        /// Creates a new Johnson algorithm instance.
        ///
        /// - Parameter edgeWeight: The cost definition for edge weights.
        @inlinable
        public init(
            edgeWeight: CostDefinition<Graph, Weight>
        ) {
            self.edgeWeight = edgeWeight
        }

        /// Computes shortest paths between all pairs of vertices.
        ///
        /// - Parameters:
        ///   - graph: The graph to compute shortest paths for.
        ///   - observation: An optional observation of the algorithm's progress.
        /// - Returns: The shortest paths between all pairs of vertices.
        @inlinable
        public func shortestPathsForAllPairs(in graph: Graph, observation: AlgorithmObservation<Event>? = nil) -> AllPairsShortestPaths<Vertex, Edge, Weight> {
            let vertices = Array(graph.vertices())
            guard let reweightingValues = computeReweightingValues(for: vertices, in: graph) else {
                observation?.receive(.negativeCycleDetected)
                return AllPairsShortestPaths(distances: [:], predecessors: [:])
            }

            let unreachable = Dictionary(uniqueKeysWithValues: vertices.lazy.map { ($0, Cost<Weight>.infinite) })
            func rows<Distance: AdditiveArithmetic & Comparable>(
                reweight: @escaping (Weight, Weight, Weight) -> Distance,
                restore: (Distance, Weight, Weight) -> Weight?
            ) -> AllPairsShortestPaths<Vertex, Edge, Weight> {
                let weight = createReweightedCostDefinition(reweightingValues: reweightingValues, reweight: reweight)
                return AllPairsShortestPaths(vertices: vertices) { _, source in
                    guard !graph.hasRunOut else { return nil }
                    var row = AllPairsShortestPaths<Vertex, Edge, Weight>.Row(source: source, unreachable: unreachable)
                    let sourcePotential = reweightingValues[source] ?? .zero
                    observation?.receive(.dijkstraStarted(source))
                    for result in Dijkstra(on: graph, from: source, edgeWeight: weight) {
                        let destination = result.currentVertex
                        guard destination != source, case .finite(let distance) = result.distance(of: destination),
                            let adjusted = restore(distance, sourcePotential, reweightingValues[destination] ?? .zero)
                        else { continue }
                        _ = row.improve(to: destination, distance: .finite(adjusted), via: result.predecessorEdge(of: destination))
                    }
                    observation?.receive(.dijkstraCompleted(source))
                    return row
                }
            }

            // Potentials are nonpositive. A representable distance can grow by up to
            // |Weight.min| during reweighting, so use the full unsigned range for Dijkstra.
            func integerRows<I: FixedWidthInteger>(_: I.Type) -> AllPairsShortestPaths<Vertex, Edge, Weight> {
                func integer(_ value: Weight) -> I {
                    guard let result = value as? I else { preconditionFailure("Expected the graph's integer weight type") }
                    return result
                }
                return rows(
                    reweight: { cost, source, target in
                        // The difference is nonnegative, but can exceed I.max.
                        I.Magnitude(truncatingIfNeeded: (integer(cost) + integer(source)) &- integer(target))
                    },
                    restore: { distance, source, target in
                        let (total, overflow) = distance.addingReportingOverflow(integer(source).magnitude)
                        let offset = integer(target).magnitude
                        guard !overflow, total <= I.max.magnitude + offset else { return nil }
                        return I(truncatingIfNeeded: total &- offset) as? Weight
                    }
                )
            }
            if let type = Weight.self as? any FixedWidthInteger.Type, type.isSigned, reweightingValues.values.contains(where: { $0 < .zero }) {
                return integerRows(type)
            }
            // Add before subtracting as in the potential relaxation, so rounding cannot produce a negative edge.
            return rows(reweight: { $0 + $1 - $2 }, restore: { $0 - $1 + $2 })
        }

        /// A zero-cost edge from an implicit super-source makes every vertex reachable.
        /// An empty potential map is valid. Only a negative cycle prevents reweighting.
        @inlinable
        func computeReweightingValues(for vertices: [Vertex], in graph: Graph) -> [Vertex: Weight]? {
            var potentials = Dictionary(uniqueKeysWithValues: vertices.map { ($0, Cost<Weight>.finite(.zero)) })
            let edges = vertices.flatMap { source in
                graph.outgoingEdges(of: source).compactMap { edge in graph.destination(of: edge).map { (source, edge, $0) } }
            }
            let cycle = graph.relaxDistances(&potentials, along: edges, weight: { edgeWeight.costToExplore($0, graph) })
            guard cycle == nil else { return nil }
            return potentials.compactMapValues {
                guard case .finite(let weight) = $0 else { return nil }
                return weight
            }
        }

        /// Creates a reweighted cost definition.
        ///
        /// - Parameter reweightingValues: The reweighting values for vertices.
        /// - Returns: A cost definition that applies reweighting.
        @usableFromInline
        func createReweightedCostDefinition<Distance: AdditiveArithmetic & Comparable>(
            reweightingValues: [Vertex: Weight],
            reweight: @escaping (Weight, Weight, Weight) -> Distance
        ) -> CostDefinition<Graph, Nonnegative<Distance>> {
            return CostDefinition { edge, graph in
                guard let source = graph.source(of: edge),
                    let destination = graph.destination(of: edge)
                else {
                    return Nonnegative(.zero)
                }

                let originalWeight = self.edgeWeight.costToExplore(edge, graph)
                let sourceReweighting = reweightingValues[source] ?? .zero
                let destinationReweighting = reweightingValues[destination] ?? .zero
                return Nonnegative(reweight(originalWeight, sourceReweighting, destinationReweighting))
            }
        }
    }

    extension Johnson: ShortestPathsForAllPairsAlgorithm {
        @inlinable
        public func shortestPathsForAllPairs(in graph: Graph) -> AllPairsShortestPaths<Vertex, Edge, Weight> {
            shortestPathsForAllPairs(in: graph, observation: nil)
        }
    }

    extension Johnson: AlgorithmObserving {}
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension Johnson.Event: VertexExaminedEvent, EdgeExaminedEvent {
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }

        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }
    }
#endif
