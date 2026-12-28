#if GRAPHS_USES_TRAITS && !GRAPHS_DERIVED_GRAPHS
    // The types below cannot be created. Only the declarations that create them are unavailable, so a caller gets one message.

    // MARK: - Products

    /// Stands in for the products of two graphs.
    public struct DisabledProduct<G: IncidenceGraph, H: IncidenceGraph>: BidirectionalGraph, EdgeListGraph, VertexListGraph, EdgeLookupGraph
    where G.VertexDescriptor: Hashable, H.VertexDescriptor: Hashable {
        public typealias VertexDescriptor = Pair<G.VertexDescriptor, H.VertexDescriptor>
        public typealias EdgeDescriptor = SimpleEdge<VertexDescriptor>

        public init(left: G, right: H) { disabledTrait() }
        public func vertices() -> [VertexDescriptor] { disabledTrait() }
        public func edges() -> [EdgeDescriptor] { disabledTrait() }
        public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { disabledTrait() }
        public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { disabledTrait() }
        public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { disabledTrait() }
        public func incomingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"DerivedGraphs\" trait of swift-graphs in Package.swift.")
    public typealias CartesianProductGraph<G: IncidenceGraph, H: IncidenceGraph> = DisabledProduct<G, H>
    where G.VertexDescriptor: Hashable, H.VertexDescriptor: Hashable

    @available(*, unavailable, message: "Enable the \"DerivedGraphs\" trait of swift-graphs in Package.swift.")
    public typealias TensorProductGraph<G: IncidenceGraph, H: IncidenceGraph> = DisabledProduct<G, H>
    where G.VertexDescriptor: Hashable, H.VertexDescriptor: Hashable

    @available(*, unavailable, message: "Enable the \"DerivedGraphs\" trait of swift-graphs in Package.swift.")
    public typealias StrongProductGraph<G: IncidenceGraph, H: IncidenceGraph> = DisabledProduct<G, H>
    where G.VertexDescriptor: Hashable, H.VertexDescriptor: Hashable

    @available(*, unavailable, message: "Enable the \"DerivedGraphs\" trait of swift-graphs in Package.swift.")
    public typealias LexicographicProductGraph<G: IncidenceGraph, H: IncidenceGraph & VertexListGraph> = DisabledProduct<G, H>
    where G.VertexDescriptor: Hashable, H.VertexDescriptor: Hashable

    @available(*, unavailable, message: "Enable the \"DerivedGraphs\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func products<Other: IncidenceGraph>(with other: Other) -> GraphProducts<Self, Other>
        where Other.VertexDescriptor: Hashable { disabledTrait() }
    }

    /// Preserves the product choices after a diagnostic about the missing DerivedGraphs trait.
    public struct GraphProducts<Left: IncidenceGraph, Right: IncidenceGraph>
    where Left.VertexDescriptor: Hashable, Right.VertexDescriptor: Hashable {
        private init() {}
        public consuming func cartesian() -> DisabledProduct<Left, Right> { disabledTrait() }
        public consuming func tensor() -> DisabledProduct<Left, Right> { disabledTrait() }
        public consuming func strong() -> DisabledProduct<Left, Right> { disabledTrait() }
        public consuming func lexicographic() -> DisabledProduct<Left, Right> where Right: VertexListGraph { disabledTrait() }
    }

    // MARK: - Complement

    /// Stands in for the view that `complement()` returns.
    public struct DisabledComplement<Base: EdgeLookupGraph & VertexListGraph>: IncidenceGraph, EdgeListGraph, VertexListGraph, EdgeLookupGraph
    where Base.VertexDescriptor: Hashable {
        public typealias VertexDescriptor = Base.VertexDescriptor

        public struct EdgeDescriptor: Hashable {
            public let source: VertexDescriptor
            public let destination: VertexDescriptor
            public init(source: VertexDescriptor, destination: VertexDescriptor) { disabledTrait() }
        }

        public init(base: Base) { disabledTrait() }
        public func vertices() -> [VertexDescriptor] { disabledTrait() }
        public func edges() -> [EdgeDescriptor] { disabledTrait() }
        public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { disabledTrait() }
        public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { disabledTrait() }
        public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { disabledTrait() }
        public func complement() -> Base { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"DerivedGraphs\" trait of swift-graphs in Package.swift.")
    public typealias ComplementGraphView<Base: EdgeLookupGraph & VertexListGraph> = DisabledComplement<Base>
    where Base.VertexDescriptor: Hashable

    @available(*, unavailable, message: "Enable the \"DerivedGraphs\" trait of swift-graphs in Package.swift.")
    extension EdgeLookupGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func complement() -> DisabledComplement<Self> { disabledTrait() }
    }

    // MARK: - State expansion

    /// Stands in for the view that `expanded(initialState:transition:)` returns.
    public struct DisabledExpansion<Base: IncidenceGraph, State>: IncidenceGraph {
        public struct VertexDescriptor {
            public let vertex: Base.VertexDescriptor
            public let state: State
            public init(vertex: Base.VertexDescriptor, state: State) { disabledTrait() }
        }

        public struct EdgeDescriptor {
            public let edge: Base.EdgeDescriptor
            public let source: VertexDescriptor
            public let destination: VertexDescriptor
        }

        public let base: Base
        public let initialState: State
        public func start(at vertex: Base.VertexDescriptor) -> VertexDescriptor { disabledTrait() }
        public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] { disabledTrait() }
        public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { disabledTrait() }
        public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { disabledTrait() }
        public func costFromBase<C>(_ cost: CostDefinition<Base, C>) -> CostDefinition<Self, C> { disabledTrait() }
    }

    extension DisabledExpansion.VertexDescriptor: Equatable where Base.VertexDescriptor: Equatable, State: Equatable {}

    extension DisabledExpansion.VertexDescriptor: Hashable where Base.VertexDescriptor: Hashable, State: Hashable {}

    @available(*, unavailable, message: "Enable the \"DerivedGraphs\" trait of swift-graphs in Package.swift.")
    public typealias StateExpandedGraphView<Base: IncidenceGraph, State> = DisabledExpansion<Base, State>

    @available(*, unavailable, message: "Enable the \"DerivedGraphs\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph {
        @_alwaysEmitIntoClient
        public func expanded<State>(
            initialState: State,
            transition: @escaping (State, EdgeDescriptor) -> State?
        ) -> DisabledExpansion<Self, State> { disabledTrait() }
    }
#endif
