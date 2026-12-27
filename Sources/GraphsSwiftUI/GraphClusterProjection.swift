#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    /// A diagram's visible graph when some groups are collapsed.
    ///
    /// Each collapsed group appears once at its first member's position in the
    /// vertex list. Internal edges of collapsed groups disappear. All other
    /// edges keep their original descriptors, order, and multiplicity.
    ///
    /// Edge costs and properties refer to the original edges. A path through
    /// a summary can leave from any member without paying for travel inside
    /// the group. Use `base` to find routes between individual members.
    public struct GraphClusterProjection<Base: VertexListGraph & EdgeListGraph & IncidenceGraph, Key: Hashable>:
        VertexListGraph, EdgeListGraph, IncidenceGraph, AdjacencyGraph, EdgeProjectingGraph
    where Base.VertexDescriptor: Hashable {
        /// A visible group summary or one original vertex of an expanded group.
        ///
        /// Custom layouts can use these vertices whenever the original vertex and
        /// group key are `Sendable`, even if the graph itself stays on the main actor.
        public enum VertexDescriptor: Hashable {
            /// The single representative of a collapsed group.
            case summary(Key)
            /// A visible member and the key of its expanded group.
            case member(Base.VertexDescriptor, group: Key)

            /// The key used to expand, collapse, or style this group.
            public var group: Key {
                switch self {
                    case .summary(let key), .member(_, let key): key
                }
            }
        }

        /// Each visible edge still identifies the original edge.
        public typealias EdgeDescriptor = Base.EdgeDescriptor

        /// The original graph before grouping or hiding edges.
        public let base: Base
        private var visible: [VertexDescriptor] = []
        private var mapped: [Base.VertexDescriptor: VertexDescriptor] = [:]
        private var groups: [Key: [Base.VertexDescriptor]] = [:]

        /// Groups each distinct vertex once in first encounter order for this expansion state.
        public init(_ graph: Base, groupedBy key: (Base.VertexDescriptor) -> Key, expanded: Set<Key>) {
            base = graph
            for vertex in graph.vertices() where mapped[vertex] == nil {
                let group = key(vertex)
                let open = expanded.contains(group)
                let item: VertexDescriptor = open ? .member(vertex, group: group) : .summary(group)
                if open || groups[group] == nil { visible.append(item) }
                mapped[vertex] = item
                groups[group, default: []].append(vertex)
            }
        }

        /// Original vertices belonging to the group, even when collapsed.
        public func members(of group: Key) -> [Base.VertexDescriptor] { groups[group, default: []] }

        /// Summaries and expanded members in vertex list order.
        public func vertices() -> [VertexDescriptor] { visible }

        /// Every visible edge occurrence in the original order.
        public func edges() -> [EdgeDescriptor] { base.edges().filter { endpoints(of: $0) != nil } }

        /// Visible outgoing incidences of a member or all members of a summary.
        /// A vertex hidden by the current expansion state has no outgoing incidences.
        public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] {
            visibleIncidences(of: vertex) { edge, _ in edge }
        }

        /// The visible destination of each outgoing edge, including parallel occurrences.
        /// A summary visits its members in vertex list order and skips edges within the group.
        public func adjacentVertices(of vertex: VertexDescriptor) -> [VertexDescriptor] {
            visibleIncidences(of: vertex) { _, destination in destination }
        }

        // A hidden member or stale summary must not consume a single-pass row.
        private func originals(of vertex: VertexDescriptor) -> [Base.VertexDescriptor] {
            switch vertex {
                case .summary(let key):
                    let group = members(of: key)
                    guard let first = group.first, mapped[first] == vertex else { return [] }
                    return group
                case .member(let member, _):
                    return mapped[member] == vertex ? [member] : []
            }
        }

        private func visibleIncidences<Value>(
            of vertex: VertexDescriptor,
            _ transform: (EdgeDescriptor, VertexDescriptor) -> Value
        ) -> [Value] {
            var result: [Value] = []
            for origin in originals(of: vertex) {
                for edge in base.outgoingEdges(of: origin) {
                    guard let pair = endpoints(of: edge), pair.source == vertex else { continue }
                    result.append(transform(edge, pair.destination))
                }
            }
            return result
        }

        /// The projected source, or nil if the edge is hidden.
        public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { endpoints(of: edge)?.source }

        /// The projected destination, or nil if the edge is hidden.
        public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { endpoints(of: edge)?.destination }

        private func endpoints(of edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)? {
            guard let source = base.source(of: edge).flatMap({ mapped[$0] }),
                let destination = base.destination(of: edge).flatMap({ mapped[$0] })
            else { return nil }
            if case .summary = source, source == destination { return nil }
            return (source, destination)
        }
    }

    extension GraphClusterProjection.VertexDescriptor: Sendable where Base.VertexDescriptor: Sendable, Key: Sendable {}
    extension GraphClusterProjection: Sendable where Base: Sendable, Base.VertexDescriptor: Sendable, Key: Sendable {}

    extension GraphClusterProjection: BidirectionalGraph where Base: BidirectionalGraph {
        /// Returns the visible incoming edges in member order, preserving each member’s incoming order.
        /// Hidden vertices have no incoming incidences.
        public func incomingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] {
            originals(of: vertex).flatMap { member in
                base.incomingEdges(of: member).filter { destination(of: $0) == vertex }
            }
        }
    }

    extension GraphClusterProjection: EdgeLookupGraph {
        /// Returns the first matching edge in visible outgoing order.
        /// Stops at the match without reading later members of a summary.
        public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            guard !originals(of: destination).isEmpty else { return nil }
            if case .summary = source, source == destination { return nil }
            for member in originals(of: source) {
                for edge in base.outgoingEdges(of: member) {
                    if let pair = endpoints(of: edge), pair.source == source, pair.destination == destination {
                        return edge
                    }
                }
            }
            return nil
        }
    }

    extension GraphClusterProjection: EdgePropertyGraph where Base: EdgePropertyGraph {
        /// Reads the properties of the original edge.
        public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
    }

    extension GraphClusterProjection: EdgeValuedGraph where Base: EdgeValuedGraph {
        /// Reads the stored value of the original edge.
        @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
    }

    extension GraphClusterProjection: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
        /// Preserves the underlying undirected edge identity.
        public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

        /// Whether the original graph exposes both incidences.
        public var exposesBothIncidences: Bool { base.exposesBothIncidences }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagram {
        /// Binds the set of expanded groups. Tap a summary to expand its members
        /// or any member to collapse that group. A later `onVertexTap` replaces
        /// this action. By default, each group lays out its own members automatically.
        ///
        ///     GraphDiagram(routes, groupedBy: region, expanded: $openRegions)
        public init<Base, Key>(
            _ graph: Base,
            groupedBy key: (Base.VertexDescriptor) -> Key,
            expanded: Binding<Set<Key>>,
            layout: GraphDiagramLayout<Vertex> = .clustered(by: \.group)
        ) where G == GraphClusterProjection<Base, Key> {
            self.init(graph, groupedBy: key, expanded: expanded, layout: layout) { member in
                Text(verbatim: String(describing: member))
            } summary: { group, members in
                Label("\(String(describing: group)) (\(members.count))", systemImage: "plus.circle")
            }
        }

        /// Supplies views for expanded members and collapsed summaries. The summary
        /// receives the group key and its original members in vertex list order.
        public init<Base, Key, Member: View, Summary: View>(
            _ graph: Base,
            groupedBy key: (Base.VertexDescriptor) -> Key,
            expanded: Binding<Set<Key>>,
            layout: GraphDiagramLayout<Vertex> = .clustered(by: \.group),
            @ViewBuilder vertex: @escaping (Base.VertexDescriptor) -> Member,
            @ViewBuilder summary: @escaping (Key, [Base.VertexDescriptor]) -> Summary
        ) where G == GraphClusterProjection<Base, Key> {
            self.init(graph, groupedBy: key, expanded: expanded, layout: layout, vertex: vertex, summary: summary, edge: { _ in EmptyView() })
        }

        /// Supplies views for members, summaries, and each visible edge.
        /// The edge builder receives the original edge descriptor.
        public init<Base, Key, Member: View, Summary: View, EdgeLabel: View>(
            _ graph: Base,
            groupedBy key: (Base.VertexDescriptor) -> Key,
            expanded: Binding<Set<Key>>,
            layout: GraphDiagramLayout<Vertex> = .clustered(by: \.group),
            @ViewBuilder vertex: @escaping (Base.VertexDescriptor) -> Member,
            @ViewBuilder summary: @escaping (Key, [Base.VertexDescriptor]) -> Summary,
            @ViewBuilder edge: @escaping (Base.EdgeDescriptor) -> EdgeLabel
        ) where G == GraphClusterProjection<Base, Key> {
            let projection = G(graph, groupedBy: key, expanded: expanded.wrappedValue)
            self = GraphDiagram(projection, layout: layout) { item in
                switch item {
                    case .summary(let group): summary(group, projection.members(of: group))
                    case .member(let member, _): vertex(member)
                }
            } edge: {
                edge($0)
            }
            .onVertexTap { expanded.wrappedValue.formSymmetricDifference([$0.group]) }
        }
    }
#endif
