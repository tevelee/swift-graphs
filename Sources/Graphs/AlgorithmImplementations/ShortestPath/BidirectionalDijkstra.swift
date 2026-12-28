#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import HeapModule

    extension BidirectionalDijkstra {

        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// A vertex and the side that reached it.
        public struct DirectedVertex {
            /// The vertex.
            public let vertex: Vertex
            /// The side of the search.
            public let direction: Direction

            @inlinable
            init(vertex: Vertex, direction: Direction) {
                self.vertex = vertex
                self.direction = direction
            }
        }

        /// An edge and the side that examined it.
        public struct DirectedEdge {
            /// The edge.
            public let edge: Edge
            /// The side of the search.
            public let direction: Direction

            @inlinable
            init(edge: Edge, direction: Direction) {
                self.edge = edge
                self.direction = direction
            }
        }

        /// Details about a successful directional edge relaxation.
        public struct Relaxation {
            /// The relaxed edge.
            public let edge: Edge
            /// The search frontier that relaxed the edge.
            public let direction: Direction
            /// The edge destination's new cost in that search frontier.
            public let newCost: Weight

            /// Creates directional edge-relaxation details.
            @inlinable
            init(edge: Edge, direction: Direction, newCost: Weight) {
                self.edge = edge
                self.direction = direction
                self.newCost = newCost
            }
        }

        /// A vertex that both sides reached.
        public struct Meeting {
            /// The vertex.
            public let vertex: Vertex
            /// The distance from source to destination through this vertex.
            public let distance: Cost<Weight>

            @inlinable
            init(vertex: Vertex, distance: Cost<Weight>) {
                self.vertex = vertex
                self.distance = distance
            }
        }

        /// An event emitted while bidirectional Dijkstra runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// The shortest distance to a vertex is known on one side, and its edges are about to be read.
            case vertexExamined(DirectedVertex)
            /// An edge is about to be compared with the best route to its other end.
            case edgeExamined(DirectedEdge)
            /// An edge gave a shorter route on one side.
            case edgeRelaxed(Relaxation)
            /// An edge gave no shorter route on one side.
            case edgeNotRelaxed(DirectedEdge)
            /// Both sides meet at a vertex on the shortest route so far. The last one is the shortest route.
            ///
            /// If adding the two halves can round differently than adding costs in travel order, the last one is the destination.
            case meetingFound(Meeting)
        }

        /// Selects one kind of event, as in `.observing(.vertexExamined)`.
        public enum EventCases {
            /// Selects vertices as one side settles them.
            public static var vertexExamined: AlgorithmEventCase<Event, DirectedVertex> {
                .vertexExamined
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, DirectedEdge> {
                .edgeExamined
            }
            /// Selects edges that shorten a route.
            public static var edgeRelaxed: AlgorithmEventCase<Event, Relaxation> {
                .edgeRelaxed
            }
            /// Selects edges that shorten no route.
            public static var edgeNotRelaxed: AlgorithmEventCase<Event, DirectedEdge> {
                .edgeNotRelaxed
            }
            /// Selects each better meeting point.
            public static var meetingFound: AlgorithmEventCase<Event, Meeting> {
                .init {
                    guard case .meetingFound(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// The direction of search in bidirectional Dijkstra.
        public enum Direction {
            /// Forward search from source to destination.
            case forward
            /// Backward search from destination to source.
            case backward
        }
    }

    extension BidirectionalDijkstra.Direction: Sendable {}
    extension BidirectionalDijkstra.DirectedVertex: Sendable where Graph.VertexDescriptor: Sendable {}
    extension BidirectionalDijkstra.DirectedEdge: Sendable where Graph.EdgeDescriptor: Sendable {}
    extension BidirectionalDijkstra.Relaxation: Sendable where Graph.EdgeDescriptor: Sendable, EdgeWeight.Distance: Sendable {}
    extension BidirectionalDijkstra.Meeting: Sendable where Graph.VertexDescriptor: Sendable, EdgeWeight.Distance: Sendable {}
    extension BidirectionalDijkstra.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, EdgeWeight.Distance: Sendable {}

    /// One run of ``BidirectionalDijkstra`` over a graph.
    @usableFromInline
    struct BidirectionalDijkstraRun<
        Graph: IncidenceGraph & BidirectionalGraph,
        EdgeWeight: NonnegativeWeight
    >
    where
        Graph.VertexDescriptor: Hashable
    {
        @usableFromInline typealias Vertex = BidirectionalDijkstra<Graph, EdgeWeight>.Vertex
        @usableFromInline typealias Edge = BidirectionalDijkstra<Graph, EdgeWeight>.Edge
        @usableFromInline typealias DirectedVertex = BidirectionalDijkstra<Graph, EdgeWeight>.DirectedVertex
        @usableFromInline typealias DirectedEdge = BidirectionalDijkstra<Graph, EdgeWeight>.DirectedEdge
        @usableFromInline typealias Relaxation = BidirectionalDijkstra<Graph, EdgeWeight>.Relaxation
        @usableFromInline typealias Meeting = BidirectionalDijkstra<Graph, EdgeWeight>.Meeting
        @usableFromInline typealias Event = BidirectionalDijkstra<Graph, EdgeWeight>.Event
        @usableFromInline typealias Direction = BidirectionalDijkstra<Graph, EdgeWeight>.Direction
        @usableFromInline typealias Weight = BidirectionalDijkstra<Graph, EdgeWeight>.Weight

        /// The result of a bidirectional Dijkstra search.
        @usableFromInline struct Result {
            /// The shortest path, if one exists.
            @usableFromInline let path: GraphPath<Vertex, Edge>?
            /// The total distance of the shortest path.
            @usableFromInline let totalDistance: Cost<Weight>
            /// The vertex where the forward and backward searches met.
            @usableFromInline let meetingVertex: Vertex?

            /// Creates a new result.
            @inlinable
            init(path: GraphPath<Vertex, Edge>?, totalDistance: Cost<Weight>, meetingVertex: Vertex?) {
                self.path = path
                self.totalDistance = totalDistance
                self.meetingVertex = meetingVertex
            }
        }

        @usableFromInline
        let graph: Graph
        @usableFromInline
        let edgeWeight: CostDefinition<Graph, EdgeWeight>

        /// A priority queue item for bidirectional Dijkstra.
        @usableFromInline struct PriorityItem {
            /// The vertex.
            @usableFromInline let vertex: Vertex
            /// The cost to reach this vertex.
            @usableFromInline let cost: Cost<Weight>
            /// The search direction.
            @usableFromInline let direction: Direction

            /// Creates a new priority item.
            @inlinable
            init(vertex: Vertex, cost: Cost<Weight>, direction: Direction) {
                self.vertex = vertex
                self.cost = cost
                self.direction = direction
            }
        }

        /// Creates a new bidirectional Dijkstra algorithm instance.
        ///
        /// - Parameters:
        ///   - graph: The graph to search in.
        ///   - edgeWeight: The cost definition for edge weights.
        @inlinable
        init(
            on graph: Graph,
            edgeWeight: CostDefinition<Graph, EdgeWeight>
        ) {
            self.graph = graph
            self.edgeWeight = edgeWeight
        }

        /// Finds the shortest path between two vertices.
        ///
        /// - Parameters:
        ///   - source: The source vertex.
        ///   - destination: The destination vertex.
        ///   - observation: An optional observation of the algorithm's progress.
        /// - Returns: The shortest path result.
        @inlinable
        func shortestPath(from source: Vertex, to destination: Vertex, observation: AlgorithmObservation<Event>? = nil) -> Result {
            let cancellation = GraphCancellation(Graph.self)
            let empty = Result(path: nil, totalDistance: .infinite, meetingVertex: nil)
            guard !cancellation.hasRunOut else { return empty }

            var forward: [Vertex: Label] = [source: (.zero, nil)]
            var backward: [Vertex: Label] = [destination: (.zero, nil)]
            var queue = Heap<PriorityItem>()
            queue.insert(PriorityItem(vertex: source, cost: .finite(.zero), direction: .forward))
            queue.insert(PriorityItem(vertex: destination, cost: .finite(.zero), direction: .backward))

            var bestDistance: Cost<Weight> = .infinite
            var meetingVertex: Vertex?
            var precision = Weight.self is any FloatingPoint.Type ? ReverseSumPrecision() : nil
            // The backward search has settled every vertex that is closer to the destination than this.
            var backwardRadius: Weight?

            while !cancellation.hasRunOut, let item = queue.popMin() {
                guard case .finite(let cost) = item.cost else { break }
                // A route not seen yet runs beyond the vertices each search has settled, so each of its halves costs at
                // least `cost`. Subtracting cannot overflow the way doubling a large cost can.
                if backwardRadius == nil, case .finite(let best) = bestDistance, cost >= best || best - cost <= cost {
                    guard precision?.requiresForward == true else { break }
                    backwardRadius = cost
                }
                let ahead = item.direction == .forward
                guard ahead || backwardRadius == nil else { continue }

                // Only strict improvements enter the queue. With nonnegative costs, the
                // current label settles once and any older entries can be skipped.
                let vertex = item.vertex
                let known = ahead ? forward[vertex]?.distance : backward[vertex]?.distance
                guard known == cost, !cancellation.hasRunOut else { continue }

                // Adding the two halves rounds differently than adding costs in travel order, so continue forward to
                // the destination. Only vertices on a route that can still cost as little as the best one matter.
                if let backwardRadius, case .finite(let best) = bestDistance,
                    let limit = ReverseSumPrecision.limit(for: best, additions: forward.count + backward.count)
                {
                    let rest = min(backward[vertex]?.distance ?? backwardRadius, backwardRadius)
                    guard !cancellation.hasRunOut, item.cost.addingNonnegative(rest) <= .finite(limit) else { continue }
                }
                observation?.receive(.vertexExamined(.init(vertex: vertex, direction: item.direction)))
                guard !cancellation.hasRunOut else { return empty }

                // A settled forward destination is final even when partial sums
                // from the two directions cannot safely be combined.
                if vertex == destination, ahead || source == destination {
                    if item.cost < bestDistance || precision?.requiresForward == true {
                        bestDistance = item.cost
                        meetingVertex = vertex
                        observation?.receive(.meetingFound(.init(vertex: vertex, distance: item.cost)))
                    }
                    break
                }

                // A tentative distance from the other direction already describes a route.
                // Waiting for both directions to settle can miss a meeting across an edge.
                if backwardRadius == nil, let other = ahead ? backward[vertex]?.distance : forward[vertex]?.distance {
                    let total = item.cost.addingNonnegative(other)
                    guard !cancellation.hasRunOut else { return empty }
                    precision?.record(other, total: total)
                    if total < bestDistance {
                        guard !cancellation.hasRunOut else { return empty }
                        bestDistance = total
                        meetingVertex = vertex
                        observation?.receive(.meetingFound(.init(vertex: vertex, distance: total)))
                        guard !cancellation.hasRunOut else { return empty }
                    }
                }

                guard !cancellation.hasRunOut else { return empty }
                if ahead {
                    explore(
                        graph.outgoingEdges(of: vertex),
                        from: item,
                        neighbor: graph.destination(of:),
                        labels: &forward,
                        queue: &queue,
                        precision: &precision,
                        cancellation: cancellation,
                        observation: observation
                    )
                } else {
                    explore(
                        graph.incomingEdges(of: vertex),
                        from: item,
                        neighbor: graph.source(of:),
                        labels: &backward,
                        queue: &queue,
                        precision: &precision,
                        cancellation: cancellation,
                        observation: observation
                    )
                }
            }

            guard !cancellation.hasRunOut, let meetingVertex,
                let path = GraphPath<Vertex, Edge>(
                    from: source,
                    to: destination,
                    meetingAt: meetingVertex,
                    cancellation: cancellation,
                    forward: { forward[$0]?.via },
                    backward: { backward[$0]?.via }
                )
            else { return empty }
            return Result(path: path, totalDistance: bestDistance, meetingVertex: meetingVertex)
        }

        /// Store the adjacent vertex with the original edge so joining the two halves
        /// never needs to resolve an endpoint again.
        @usableFromInline
        typealias Label = (distance: Weight, via: (vertex: Vertex, edge: Edge)?)

        @inlinable
        func explore(
            _ edges: some Sequence<Edge>,
            from item: PriorityItem,
            neighbor: (Edge) -> Vertex?,
            labels: inout [Vertex: Label],
            queue: inout Heap<PriorityItem>,
            precision: inout ReverseSumPrecision?,
            cancellation: GraphCancellation,
            observation: AlgorithmObservation<Event>?
        ) {
            guard !cancellation.hasRunOut else { return }
            var iterator = edges.makeIterator()
            while !cancellation.hasRunOut, let edge = iterator.next() {
                guard !cancellation.hasRunOut else { return }
                guard let next = neighbor(edge) else { continue }
                guard !cancellation.hasRunOut else { return }
                observation?.receive(.edgeExamined(.init(edge: edge, direction: item.direction)))
                guard !cancellation.hasRunOut else { return }
                let weight = edgeWeight.costToExplore(edge, graph)
                guard !cancellation.hasRunOut else { return }
                let distance = weight.distance
                guard !cancellation.hasRunOut else { return }
                let candidate = item.cost.addingNonnegative(distance)
                guard !cancellation.hasRunOut else { return }
                precision?.record(distance, total: candidate)
                if case .finite(let cost) = candidate, labels[next].map({ cost < $0.distance }) ?? true {
                    guard !cancellation.hasRunOut else { return }
                    labels[next] = (cost, (item.vertex, edge))
                    guard !cancellation.hasRunOut else { return }
                    queue.insert(PriorityItem(vertex: next, cost: candidate, direction: item.direction))
                    guard !cancellation.hasRunOut else { return }
                    observation?.receive(.edgeRelaxed(.init(edge: edge, direction: item.direction, newCost: cost)))
                } else {
                    guard !cancellation.hasRunOut else { return }
                    observation?.receive(.edgeNotRelaxed(.init(edge: edge, direction: item.direction)))
                }
            }
        }
    }

    extension BidirectionalDijkstraRun.PriorityItem: Equatable {
        @inlinable
        public static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.cost == rhs.cost
        }
    }

    extension BidirectionalDijkstraRun.PriorityItem: Comparable {
        @inlinable
        public static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.cost < rhs.cost
        }
    }

    extension BidirectionalDijkstra.Event: VertexExaminedEvent, EdgeExaminedEvent, EdgeRelaxedEvent, EdgeNotRelaxedEvent {
        /// Returns the examined directional vertex carried by the event.
        @inlinable
        public static func examinedVertex(from event: Self) -> BidirectionalDijkstra.DirectedVertex? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }

        /// Returns the examined directional edge carried by the event.
        @inlinable
        public static func examinedEdge(from event: Self) -> BidirectionalDijkstra.DirectedEdge? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }

        /// Returns the edge that did not improve the distance.
        @inlinable
        public static func unrelaxedEdge(from event: Self) -> BidirectionalDijkstra.DirectedEdge? {
            guard case .edgeNotRelaxed(let edge) = event else { return nil }
            return edge
        }

        /// Returns successful directional edge-relaxation details carried by the event.
        @inlinable
        public static func relaxation(from event: Self) -> BidirectionalDijkstra.Relaxation? {
            guard case .edgeRelaxed(let relaxation) = event else { return nil }
            return relaxation
        }
    }
#endif
