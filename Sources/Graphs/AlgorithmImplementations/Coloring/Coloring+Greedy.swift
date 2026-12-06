#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension ColoringAlgorithm where Color == Int {
        /// Creates a greedy coloring algorithm.
        ///
        /// - Returns: A greedy coloring algorithm instance.
        @inlinable
        public static func greedy<Graph: IncidenceGraph & VertexListGraph>() -> Self
        where Self == GreedyColoringAlgorithm<Graph, Int>, Graph.VertexDescriptor: Hashable {
            .init()
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Assigns colors to both endpoints of directed conflicts using an incoming-neighbor index.
        @inlinable
        public func colorGraph<Color: IntegerBasedColor>(
            storingIn colors: inout some MutablePropertyMap<VertexDescriptor, Color?>
        ) -> ColoringSummary {
            colorGraph(storingIn: &colors, using: GreedyColoringAlgorithm<Self, Color>())
        }
    }

    extension BidirectionalGraph where Self: VertexListGraph {
        /// Greedily assigns the lowest available color to each vertex, replacing prior assignments.
        ///
        /// Both endpoints of a directed edge conflict. A self-loop makes the coloring improper.
        /// Only graph vertices are written. Colors are numbered starting at zero.
        @inlinable
        public func colorGraph<Color: IntegerBasedColor>(
            storingIn colors: inout some MutablePropertyMap<VertexDescriptor, Color?>
        ) -> ColoringSummary {
            greedyColor(storingIn: &colors, predecessors: predecessors(of:), examine: { _ in }, examineEdge: { _ in }, assigned: { _, _ in })
        }
    }

    extension IncidenceGraph where Self: VertexListGraph {
        @inlinable
        func greedyColor<Color: IntegerBasedColor, Incoming: Sequence<VertexDescriptor>>(
            storingIn colors: inout some MutablePropertyMap<VertexDescriptor, Color?>,
            predecessors: (VertexDescriptor) -> Incoming,
            examine: (VertexDescriptor) -> Void,
            examineEdge: (EdgeDescriptor) -> Void,
            assigned: (VertexDescriptor, Color) -> Void
        ) -> ColoringSummary {
            for vertex in vertices() { colors[vertex] = nil }
            var count = 0
            var proper = true
            for vertex in vertices() {
                examine(vertex)
                var unavailable = Set(predecessors(vertex).compactMap { colors[$0] })
                for edge in outgoingEdges(of: vertex) {
                    examineEdge(edge)
                    if let neighbor = destination(of: edge), let color = colors[neighbor] { unavailable.insert(color) }
                }
                var index = 0
                while unavailable.contains(Color(integerValue: index)) { index += 1 }
                let color = Color(integerValue: index)
                colors[vertex] = color
                assigned(vertex, color)
                count = max(count, index + 1)
                // After assignment, only a self-loop can lead to this color.
                if proper && successors(of: vertex).contains(where: { colors[$0] == color }) { proper = false }
            }
            return ColoringSummary(colorCount: count, isProper: proper)
        }
    }

    extension GreedyColoringAlgorithm: ColoringAlgorithm {}
#endif
