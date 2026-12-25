#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    extension IncidenceGraph {
        /// Pairs each vertex with the state carried along the route.
        ///
        /// The transition receives the current state and an outgoing edge of this graph.
        /// Return the state at the destination, or nil to reject that step. Keep the
        /// graph and transition stable during a search. A transition may run again
        /// when a caller reads the same row twice.
        ///
        /// Use the view's `start(at:)` to seed a search. A goal predicate can match
        /// the original vertex regardless of the state at arrival.
        @inlinable
        public func expanded<State>(
            initialState: State,
            transition: @escaping (State, EdgeDescriptor) -> State?
        ) -> StateExpandedGraphView<Self, State> {
            StateExpandedGraphView(base: self, initialState: initialState, transition: transition)
        }
    }

    /// A directed incidence view that computes state transitions on demand.
    ///
    /// Two arrivals at the same base vertex can have different legal continuations.
    /// Include all information needed for future steps in the state. With at most
    /// S states per vertex, a finite graph has at most S × V expanded vertices.
    /// Each outgoing incidence contributes at most S directed steps. An undirected
    /// edge has two incidences. Use a search limit if the reachable state space can grow
    /// without bound. The view does not enumerate states or infer reverse transitions.
    public struct StateExpandedGraphView<Base: IncidenceGraph, State>: IncidenceGraph {
        /// The location and state together identify a vertex in the view.
        public struct VertexDescriptor {
            /// The corresponding vertex of the base graph.
            public let vertex: Base.VertexDescriptor
            /// The state at this location, after arriving.
            public let state: State

            /// Creates a vertex with explicit state, for example a specific goal.
            @inlinable
            public init(vertex: Base.VertexDescriptor, state: State) {
                self.vertex = vertex
                self.state = state
            }
        }

        /// A step retains the original edge and both expanded endpoints.
        public struct EdgeDescriptor: EdgeProtocol {
            /// The original edge, including its identity among parallel edges.
            public let edge: Base.EdgeDescriptor
            /// The location and state before taking the edge.
            public let source: VertexDescriptor
            /// The location and state after taking the edge.
            public let destination: VertexDescriptor

            @inlinable
            init(edge: Base.EdgeDescriptor, source: VertexDescriptor, destination: VertexDescriptor) {
                self.edge = edge
                self.source = source
                self.destination = destination
            }
        }

        /// The graph that supplies outgoing edges.
        public let base: Base
        /// The state used by `start(at:)`.
        public let initialState: State
        @usableFromInline let transition: (State, Base.EdgeDescriptor) -> State?

        @inlinable
        init(base: Base, initialState: State, transition: @escaping (State, Base.EdgeDescriptor) -> State?) {
            self.base = base
            self.initialState = initialState
            self.transition = transition
        }

        /// Pairs a starting vertex with the initial state, without taking a step.
        @inlinable
        public func start(at vertex: Base.VertexDescriptor) -> VertexDescriptor {
            VertexDescriptor(vertex: vertex, state: initialState)
        }

        /// Yields allowed steps in the original outgoing order.
        /// On a cancellable base, a step interrupted during destination lookup or
        /// transition is discarded. Steps already yielded remain valid.
        @inlinable
        public func outgoingEdges(of vertex: VertexDescriptor) -> some Sequence<EdgeDescriptor> {
            Steps(view: self, vertex: vertex)
        }

        @usableFromInline
        struct Steps: Sequence {
            @usableFromInline let view: StateExpandedGraphView
            @usableFromInline let vertex: VertexDescriptor
            @usableFromInline let row: Base.OutgoingEdges
            @usableFromInline let cancellation: GraphCancellation
            @usableFromInline let needsIteratorChecks: Bool

            @inlinable
            init(view: StateExpandedGraphView, vertex: VertexDescriptor) {
                self.view = view
                self.vertex = vertex
                cancellation = GraphCancellation(Base.self)
                needsIteratorChecks = cancellation.enabled && !(Base.OutgoingEdges.self is any CancellationCheckedSequence.Type)
                row = view.base.outgoingEdges(of: vertex.vertex)
            }

            @inlinable
            func makeIterator() -> Iterator {
                Iterator(steps: self)
            }

            @usableFromInline
            struct Iterator: IteratorProtocol {
                @usableFromInline let steps: Steps
                @usableFromInline var row: Base.OutgoingEdges.Iterator
                @usableFromInline var finished = false

                @inlinable
                init(steps: Steps) {
                    self.steps = steps
                    self.row = steps.row.makeIterator()
                }

                @inlinable
                mutating func next() -> EdgeDescriptor? {
                    // A checked row protects its own pulls. Even then, destination
                    // lookup and the outer transition can independently cancel.
                    if !steps.cancellation.enabled { return advance(checkIterator: false, checkCallbacks: false) }
                    guard !finished else { return nil }
                    let step =
                        steps.needsIteratorChecks
                        ? advance(checkIterator: true, checkCallbacks: true)
                        : advance(checkIterator: false, checkCallbacks: true)
                    if step == nil { finished = true }
                    return step
                }

                // Inline the constant flags so ordinary rows pay no per-edge polling cost.
                @inlinable @inline(__always)
                mutating func advance(checkIterator: Bool, checkCallbacks: Bool) -> EdgeDescriptor? {
                    guard !checkIterator || !Task.isCancelled else { return nil }
                    while let edge = row.next() {
                        guard !checkIterator || !Task.isCancelled else { return nil }
                        let step = steps.view.step(from: steps.vertex, along: edge, checkCallbacks: checkCallbacks)
                        guard !checkCallbacks || !Task.isCancelled else { return nil }
                        if let step { return step }
                    }
                    return nil
                }
            }
        }

        @inlinable @inline(__always)
        func step(from vertex: VertexDescriptor, along edge: Base.EdgeDescriptor, checkCallbacks: Bool) -> EdgeDescriptor? {
            let target = base.destination(of: edge)
            guard !checkCallbacks || !Task.isCancelled else { return nil }
            guard let next = target else { return nil }
            // Both readers check cancellation after this callback, including
            // when it rejects the edge and the iterator must stop before pulling again.
            guard let state = transition(vertex.state, edge) else { return nil }
            return EdgeDescriptor(edge: edge, source: vertex, destination: VertexDescriptor(vertex: next, state: state))
        }

        /// Reads the stored source without running the transition again.
        @inlinable public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.source }

        /// Reads the stored destination without running the transition again.
        @inlinable public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.destination }

        /// Counts allowed steps by scanning the base vertex's outgoing edges.
        @inlinable public func outDegree(of vertex: VertexDescriptor) -> Int {
            GraphCancellation(Base.self).readCount(outgoingEdges(of: vertex).count) ?? 0
        }

        /// Reuses a cost on the original edge. For state-dependent costs, use
        /// `.edge` with the expanded edge's source and destination instead.
        @inlinable public func costFromBase<C>(_ cost: CostDefinition<Base, C>) -> CostDefinition<Self, C> {
            .init { edge, view in cost.costToExplore(edge.edge, view.base) }
        }
    }

    extension StateExpandedGraphView.VertexDescriptor: Equatable where Base.VertexDescriptor: Equatable, State: Equatable {}
    extension StateExpandedGraphView.VertexDescriptor: Hashable where Base.VertexDescriptor: Hashable, State: Hashable {}
    extension StateExpandedGraphView.VertexDescriptor: Sendable where Base.VertexDescriptor: Sendable, State: Sendable {}
    extension StateExpandedGraphView.EdgeDescriptor: Equatable where Base.VertexDescriptor: Equatable, Base.EdgeDescriptor: Equatable, State: Equatable {}
    extension StateExpandedGraphView.EdgeDescriptor: Hashable where Base.VertexDescriptor: Hashable, Base.EdgeDescriptor: Hashable, State: Hashable {}
    extension StateExpandedGraphView.EdgeDescriptor: Sendable where Base.VertexDescriptor: Sendable, Base.EdgeDescriptor: Sendable, State: Sendable {}

    extension StateExpandedGraphView: EdgeLookupGraph where Base.VertexDescriptor: Equatable, State: Equatable {
        /// Returns the first matching outgoing edge while the query is active.
        @inlinable
        public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            firstEdgeInView(from: source, to: destination)
        }
    }
    extension StateExpandedGraphView: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}

    extension StateExpandedGraphView: VertexPropertyGraph where Base: VertexPropertyGraph {
        /// Reads the same base properties in every state at this location.
        @inlinable public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex.vertex] }
    }

    extension StateExpandedGraphView: EdgePropertyGraph where Base: EdgePropertyGraph {
        /// Reads the properties of the underlying edge.
        @inlinable public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge.edge] }
    }

    extension StateExpandedGraphView: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}

    extension StateExpandedGraphView: EdgeValuedGraph where Base: EdgeValuedGraph {
        /// The type stored on the base edge.
        public typealias Payload = Base.Payload
        /// Reads the stored value of the underlying edge.
        @_disfavoredOverload
        @inlinable public subscript(edge: EdgeDescriptor) -> Payload { base[edge.edge] }
    }

    /// On a cancellable graph these iterators check before pulling an edge and
    /// discard it if a read or callback cancels. Buffered rows need their own checks.
    @usableFromInline
    protocol CancellationCheckedSequence: Sequence {}
    extension CancellableGraphView.Elements: CancellationCheckedSequence {}
    extension StateExpandedGraphView.Steps: CancellationCheckedSequence where Base: TaskCancellableGraph {}
    extension FilteredGraphView.OutgoingEdges: CancellationCheckedSequence where Base: TaskCancellableGraph {}
#endif
