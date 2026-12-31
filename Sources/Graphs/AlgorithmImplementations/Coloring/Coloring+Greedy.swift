#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Conflicts are symmetric and distinct. Observers also need the original
        /// outgoing incidences in row order, including parallel edges.
        @inlinable
        func coloringIndex(
            over vertices: [VertexDescriptor],
            observed: Bool
        ) -> (
            neighbors: [VertexDescriptor: OrderedSet<VertexDescriptor>],
            edges: [VertexDescriptor: [EdgeDescriptor]]
        ) {
            guard observed else { return (weakNeighborIndex(over: vertices), [:]) }
            var edges: [VertexDescriptor: [EdgeDescriptor]] = [:]
            let neighbors = weakNeighborIndex(over: vertices) { vertex, edge in
                edges[vertex, default: []].append(edge)
            }
            return (neighbors, edges)
        }
    }

    extension GraphColoring {
        @inlinable
        init(assigning assign: (inout KeyOrderRecorder<SparsePropertyMap<Vertex, Color>>) -> ColoringSummary) {
            var colors = KeyOrderRecorder(SparsePropertyMap<Vertex, Color>())
            let summary = assign(&colors)
            self.init(vertexColors: colors.base.values, vertices: colors.keys, isProper: summary.isProper)
        }
    }

    extension Set where Element: IntegerBasedColor {
        /// The lowest available color and its number, or nil on exhaustion or cancellation.
        @inlinable
        func firstAvailableColor(checking cancellation: GraphCancellation) -> (color: Element, number: Int)? {
            var index = 0
            while let color = Element(integerValue: index) {
                guard let taken = cancellation.checkedRead(contains(color)) else { return nil }
                if !taken { return (color, index) }
                index += 1
            }
            return nil
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Assigns colors to both endpoints of directed conflicts using a weak neighbor index.
        @inlinable
        public func coloring<Color: IntegerBasedColor>(
            storingIn colors: inout some MutablePropertyMap<VertexDescriptor, Color?>
        ) -> ColoringSummary {
            coloring(storingIn: &colors, using: GreedyColoring<Self, Color>())
        }
    }

    extension BidirectionalGraph where Self: VertexListGraph {
        /// Greedily assigns the lowest available color to each vertex, replacing prior assignments.
        ///
        /// Both endpoints of a directed edge conflict. A self-loop makes the coloring improper.
        /// With hashable vertex descriptors the first occurrence determines assignment order.
        /// Only graph vertices are written. Colors are numbered starting at zero. A vertex stays uncolored, and the
        /// coloring is improper, if the color type has no color left for it.
        @inlinable
        public func coloring<Color: IntegerBasedColor>(
            storingIn colors: inout some MutablePropertyMap<VertexDescriptor, Color?>
        ) -> ColoringSummary {
            greedyColor(
                in: coloringOrder(),
                storingIn: &colors,
                neighbors: { vertex in
                    if Self.self is any UndirectedIncidenceGraph.Type {
                        var conflicts: [VertexDescriptor] = []
                        if visitPairedNeighbors(of: vertex, { conflicts.append($0) }) { return conflicts }
                    }
                    return coloringNeighbors(of: vertex) { _ in }
                },
                assigned: { _, _ in }
            )
        }

        // This entry point also accepts descriptors with no equality requirement.
        // When an index is available, use it before assigning any colors. A nil
        // map entry alone cannot distinguish a new vertex from an exhausted palette.
        @usableFromInline
        func coloringOrder() -> [VertexDescriptor] {
            let cancellation = GraphCancellation(Self.self)
            let listing = cancellation.collected(vertices())
            func distinct<Vertex: Hashable>(_: Vertex.Type) -> [VertexDescriptor]? {
                guard let vertices = listing as? [Vertex] else { return nil }
                return cancellation.descriptorIndex(vertices).descriptors.elements as? [VertexDescriptor]
            }
            guard let type = VertexDescriptor.self as? any Hashable.Type else { return listing }
            return distinct(type) ?? listing
        }

        /// Resolve both rows once, even when descriptors cannot be compared or hashed.
        @inlinable
        func coloringNeighbors(of vertex: VertexDescriptor, examine: (EdgeDescriptor) -> Void) -> [VertexDescriptor] {
            let cancellation = GraphCancellation(Self.self)
            var neighbors = cancellation.collected(predecessors(of: vertex))
            cancellation.forEach(outgoingEdges(of: vertex)) { edge in
                examine(edge)
                if !cancellation.hasRunOut, let other = destination(of: edge) { neighbors.append(other) }
            }
            return neighbors
        }
    }

    extension IncidenceGraph where Self: VertexListGraph {
        @inlinable
        func greedyColor<Color: IntegerBasedColor, Neighbors: Collection<VertexDescriptor>>(
            in order: [VertexDescriptor],
            storingIn colors: inout some MutablePropertyMap<VertexDescriptor, Color?>,
            sameVertex: ((VertexDescriptor, VertexDescriptor) -> Bool)? = nil,
            neighbors: (VertexDescriptor) -> Neighbors,
            assigned: (VertexDescriptor, Color) -> Void
        ) -> ColoringSummary {
            let cancellation = GraphCancellation(Self.self)
            cancellation.forEach(order) { colors[$0] = nil }
            var count = 0
            var proper = true
            for vertex in order {
                guard !cancellation.hasRunOut else { break }
                let adjacent = neighbors(vertex)
                guard !cancellation.hasRunOut else { break }
                var unavailable: Set<Color> = []
                cancellation.forEach(adjacent) { neighbor in
                    guard let stored = cancellation.checkedRead(colors[neighbor]) else { return }
                    if let color = stored {
                        unavailable.insert(color)
                    } else if proper && sameVertex?(vertex, neighbor) == true {
                        proper = false
                    }
                }
                guard !cancellation.hasRunOut else { break }
                guard let (color, number) = unavailable.firstAvailableColor(checking: cancellation) else {
                    proper = false
                    continue
                }
                colors[vertex] = color
                guard !cancellation.hasRunOut else { break }
                assigned(vertex, color)
                count = max(count, number + 1)
                // Without descriptor equality, a loop is visible through the map
                // only after the new color has been written.
                if sameVertex == nil && proper {
                    for neighbor in adjacent {
                        guard let stored = cancellation.checkedRead(colors[neighbor]) else { break }
                        if stored == color {
                            proper = false
                            break
                        }
                    }
                }
            }
            return ColoringSummary(colorCount: count, isProper: proper && !cancellation.hasRunOut)
        }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
#endif
extension ColoringAlgorithm where Color == Int {
    /// Greedily assigns `Int` colors. Use `GreedyColoring()` to infer a different palette.
    ///
    /// - Returns: A greedy coloring algorithm instance.
    @inlinable
    public static func greedy<Graph: IncidenceGraph & VertexListGraph>() -> Self
    where Self == GreedyColoring<Graph, Int>, Graph.VertexDescriptor: Hashable {
        .init()
    }
}
