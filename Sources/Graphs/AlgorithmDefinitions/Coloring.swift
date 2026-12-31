/// An event stream that reports the color assigned to a vertex.
public protocol ColorAssignedEvent {
    /// The vertex receiving the color.
    associatedtype ColoredVertex
    /// The color chosen by the strategy.
    associatedtype AssignedColor

    /// Returns the vertex and its color for an assignment, or nil for any other event.
    static func colorAssignment(from event: Self) -> (vertex: ColoredVertex, color: AssignedColor)?
}

extension AlgorithmEventCase where Event: ColorAssignedEvent, Payload == (vertex: Event.ColoredVertex, color: Event.AssignedColor) {
    /// Selects successful color assignments from a coloring strategy.
    public static var colorAssigned: Self { .init(Event.colorAssignment) }
}

/// A protocol for algorithms that perform graph coloring.
public protocol ColoringAlgorithm<Graph, Color>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable
    /// The color type used for coloring.
    associatedtype Color: Hashable & Equatable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Colors the graph using this algorithm.
    ///
    /// - Parameters:
    ///   - graph: The graph to color.
    ///   - observation: An optional algorithm observation.
    /// - Returns: A coloring with one assignment for each graph vertex. A vertex stays uncolored if its color type
    ///   has no color left for it. Such a coloring is not proper.
    func coloring(in graph: Graph, observation: AlgorithmObservation<Event>?) -> GraphColoring<Graph.VertexDescriptor, Color>

    /// Writes each vertex’s color to the supplied map.
    func coloring(
        in graph: Graph,
        storingIn colors: inout some MutablePropertyMap<Graph.VertexDescriptor, Color?>,
        observation: AlgorithmObservation<Event>?
    ) -> ColoringSummary
}

/// The number of colors assigned and whether the coloring is proper.
public struct ColoringSummary: Sendable {
    /// The number of distinct colors assigned.
    public let colorCount: Int
    /// Whether every vertex has a color and every edge joins two distinct colors.
    public let isProper: Bool

    /// Creates a summary of a coloring.
    @inlinable
    public init(colorCount: Int, isProper: Bool) {
        self.colorCount = colorCount
        self.isProper = isProper
    }
}

extension ObservedAlgorithm: ColoringAlgorithm where Base: ColoringAlgorithm {
    @inlinable
    public func coloring(in graph: Base.Graph, observation: AlgorithmObservation<Base.Event>?) -> GraphColoring<Base.Graph.VertexDescriptor, Base.Color> {
        withObservation(observation) { base, combined in base.coloring(in: graph, observation: combined) }
    }

    @inlinable
    public func coloring(
        in graph: Base.Graph,
        storingIn colors: inout some MutablePropertyMap<Base.Graph.VertexDescriptor, Base.Color?>,
        observation: AlgorithmObservation<Base.Event>?
    ) -> ColoringSummary {
        withObservation(observation) { base, combined in base.coloring(in: graph, storingIn: &colors, observation: combined) }
    }
}

/// Represents the result of a graph coloring algorithm.
///
/// Use `verify(in:)` to check the saved assignments against a new graph in Core.
public struct GraphColoring<Vertex: Hashable, Color: Hashable & Equatable> {
    /// The mapping of vertices to their assigned colors.
    public let vertexColors: [Vertex: Color]
    /// The total number of colors used.
    public let colorCount: Int
    /// Whether every vertex has a color and no adjacent vertices share one.
    public let isProper: Bool

    // A dictionary iterates in a different order in every process. Listings follow this order instead.
    @usableFromInline let vertices: [Vertex]

    /// The vertices in the result's listing order, including those without a color.
    ///
    /// Built-in algorithms record each vertex the first time they write its color slot,
    /// even when the slot is cleared first. This order can differ from the order of
    /// assignment events. When you supply only a dictionary, the order is unspecified
    /// and includes only its keys.
    /// - Complexity: O(1).
    @inlinable
    public var orderedVertices: [Vertex] { vertices }

    /// Creates a coloring that lists only the keys of `vertexColors`, in unspecified order.
    /// Use `init(vertexColors:vertices:isProper:)` to include uncolored vertices when
    /// copying the result to a caller-owned map.
    ///
    /// - Parameters:
    ///   - vertexColors: The mapping of vertices to colors.
    ///   - isProper: Whether the coloring is proper.
    @inlinable
    public init(vertexColors: [Vertex: Color], isProper: Bool) {
        self.init(vertexColors: vertexColors, vertices: vertexColors.keys, isProper: isProper)
    }

    /// Creates a new graph coloring result that lists vertices in the given order.
    ///
    /// - Parameters:
    ///   - vertexColors: The mapping of vertices to colors.
    ///   - vertices: Each vertex once, including every key in `vertexColors`. The default
    ///     map implementation clears the color of each listed vertex without an assignment.
    ///   - isProper: Whether the coloring is proper.
    @inlinable
    public init(vertexColors: [Vertex: Color], vertices: some Sequence<Vertex>, isProper: Bool) {
        self.vertexColors = vertexColors
        self.vertices = Array(vertices)
        self.colorCount = Set(vertexColors.values).count
        self.isProper = isProper
    }

    /// Gets the color assigned to a specific vertex.
    ///
    /// - Parameter vertex: The vertex to get the color for.
    /// - Returns: The color assigned to the vertex, or nil if not colored.
    @inlinable
    public func color(for vertex: Vertex) -> Color? {
        vertexColors[vertex]
    }

    /// Gets all vertices that are assigned a specific color.
    ///
    /// - Parameter color: The color to find vertices for.
    /// - Returns: The vertices with the specified color, in the same order as ``orderedVertices``.
    @inlinable
    public func vertices(with color: Color) -> [Vertex] {
        vertices.filter { vertexColors[$0] == color }
    }
}

extension GraphColoring: Sendable where Vertex: Sendable, Color: Sendable {}

extension GraphColoring: PropertyMap {
    /// The assigned color, or `nil` for an uncolored or unknown vertex.
    @inlinable
    public subscript(vertex: Vertex) -> Color? { color(for: vertex) }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Colors the graph using the specified algorithm.
    ///
    /// - Parameter algorithm: The coloring algorithm to use.
    /// - Returns: The graph coloring result.
    @inlinable
    public func coloring<Color: Hashable & Equatable>(
        using algorithm: some ColoringAlgorithm<Self, Color>
    ) -> GraphColoring<VertexDescriptor, Color> {
        algorithm.coloring(in: self, observation: nil)
    }

    /// Colors this graph with the selected algorithm and replaces colors for its vertices.
    @inlinable
    public func coloring<Color>(
        storingIn colors: inout some MutablePropertyMap<VertexDescriptor, Color?>,
        using algorithm: some ColoringAlgorithm<Self, Color>
    ) -> ColoringSummary {
        algorithm.coloring(in: self, storingIn: &colors, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Colors the graph using the Greedy algorithm as the default.
        /// This is a simple and efficient algorithm that works well for most graphs.
        ///
        /// - Returns: The graph coloring result using integer colors.
        @inlinable
        public func coloring() -> GraphColoring<VertexDescriptor, Int> {
            coloring(using: .greedy())
        }
    }
#endif

/// A color type whose colors are numbered from zero, without gaps.
///
/// A type can have a color for every number, as `Int` does, or be a palette with a few colors, as ``NamedColor`` is.
public protocol IntegerBasedColor: Hashable & Equatable {
    /// Creates the color with the given number, or returns nil if the palette has no such color.
    init?(integerValue value: Int)
    /// The integer representation of this color.
    var integerValue: Int { get }
}

extension Int: IntegerBasedColor {
    @inlinable
    public init(integerValue value: Int) {
        self = value
    }

    @inlinable
    public var integerValue: Int {
        self
    }
}

extension IntegerBasedColor where Self: RawRepresentable, Self.RawValue == Int {
    @inlinable
    public init?(integerValue value: Int) {
        self.init(rawValue: value)
    }

    @inlinable
    public var integerValue: Int {
        self.rawValue
    }
}

/// A palette of four named colors.
///
/// Four colors are enough for some graphs only. When a vertex already has neighbors in every color, it stays uncolored
/// and the coloring's `isProper` is false.
public enum NamedColor: Int, CaseIterable, IntegerBasedColor, Sendable {
    /// Red color.
    case red = 0
    /// Green color.
    case green = 1
    /// Blue color.
    case blue = 2
    /// Yellow color.
    case yellow = 3
}

extension ColoringAlgorithm {
    /// Colors a graph without observing algorithm events.
    @inlinable
    public func coloring(in graph: Graph) -> GraphColoring<Graph.VertexDescriptor, Color> {
        coloring(in: graph, observation: nil)
    }

    /// Copies the assignments of a result-producing algorithm to a caller-owned map.
    ///
    /// Writes in the result’s vertex order without reopening the graph’s vertex list.
    /// Listed vertices without an assignment receive `nil`. Entries outside the result
    /// keep their previous values.
    @inlinable
    public func coloring(
        in graph: Graph,
        storingIn colors: inout some MutablePropertyMap<Graph.VertexDescriptor, Color?>,
        observation: AlgorithmObservation<Event>?
    ) -> ColoringSummary {
        let cancellation = GraphCancellation(Graph.self)
        guard !cancellation.hasRunOut else { return ColoringSummary(colorCount: 0, isProper: false) }
        let result = coloring(in: graph, observation: observation)
        cancellation.forEach(result.vertices) { vertex in
            let color = result.color(for: vertex)
            if !cancellation.hasRunOut { colors[vertex] = color }
        }
        return ColoringSummary(colorCount: result.colorCount, isProper: result.isProper && !cancellation.hasRunOut)
    }
}
