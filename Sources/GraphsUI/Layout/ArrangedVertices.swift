#if canImport(SwiftUI)
    import SwiftUI

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphDiagramStyleConfiguration.Vertices {
        /// Puts the vertices where a layout wants them.
        ///
        /// ```swift
        /// configuration.vertices.arranged(by: .layered(toward: .trailing))
        ///     .graphBackground { _ in configuration.edges }
        /// ```
        ///
        /// - Parameter layout: The layout. Use a built-in one, or your own ``GraphLayout``.
        /// - Returns: A view with all vertices. Edges in its background take the routes of the layout.
        @MainActor
        public func arranged(by layout: some GraphLayout) -> some View { arranged(by: layout) { $0 } }

        /// Puts the vertices where a layout wants them, with changes to each one.
        ///
        /// ```swift
        /// configuration.vertices.arranged(by: .layered) { vertex in
        ///     VStack {
        ///         vertex
        ///         Text("Used by \(vertex.incomingCount)").font(.caption)
        ///     }
        ///     .graphOutline(Rectangle())
        ///     .transition(.scale)
        /// }
        /// .graphBackground { _ in configuration.edges }
        /// ```
        ///
        /// Lines end at the vertex, wherever it is in the content. The `graphOutline` in this example lets them end at the whole stack.
        ///
        /// - Parameters:
        ///   - layout: The layout. Use a built-in one, or your own ``GraphLayout``.
        ///   - content: The view of each vertex. The layout gets its size.
        /// - Returns: A view with all vertices. Edges in its background take the routes of the layout.
        @MainActor
        public func arranged(
            by layout: some GraphLayout,
            @ViewBuilder content: @escaping (GraphDiagramStyleConfiguration.Vertex) -> some View
        ) -> some View {
            ArrangedVertices(vertices: self, layout: layout, content: content)
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct ArrangedVertices<Arrangement: GraphLayout, Content: View>: View {
        let vertices: GraphDiagramStyleConfiguration.Vertices
        let layout: Arrangement
        let content: (GraphDiagramStyleConfiguration.Vertex) -> Content

        @State private var planner = GraphPlanner()
        @Environment(\.layoutDirection) private var layoutDirection

        var body: some View {
            let numbers = Dictionary(vertices.enumerated().map { ($1.id, $0) }) { first, _ in first }
            let request = request(numbers)
            PlannedLayout(request: request, planner: planner) {
                ForEach(vertices) { vertex in
                    // SwiftUI compares what the closures below capture, for each vertex. Let that be a number, and not the whole dictionary.
                    let number = numbers[vertex.id] ?? 0
                    // Views without a container keep their transition. If there are several, the layout keeps them together.
                    content(vertex)
                        .environment(\.layoutDirection, layoutDirection)
                        .background(
                            GeometryReader { Color.clear.preference(key: VertexSizes.self, value: [number: $0.size]) }
                        )
                        .transformAnchorPreference(key: GraphGeometryKey.self, value: .bounds) { geometry, frame in
                            if geometry.vertices[vertex.id] == nil { geometry.vertices[vertex.id] = .init(frame: frame, isSubstitute: true) }
                        }
                        .layoutValue(key: VertexNumber.self, value: number)
                }
            }
            .backgroundPreferenceValue(VertexSizes.self) { sizes in
                if let plan = plan(request, sizes: sizes) {
                    Color.clear.anchorPreference(key: GraphGeometryKey.self, value: .bounds) {
                        GraphGeometry(arrangements: [.init(frame: $0, plan: plan)])
                    }
                }
            }
            .transformPreference(VertexSizes.self) { $0 = [:] }
            // Layouts count from the left in every language.
            .environment(\.layoutDirection, .leftToRight)
        }

        @MainActor
        private func request(_ numbers: [AnyHashable: Int]) -> GraphPlanRequest {
            let links = vertices.edges.compactMap { edge -> GraphPlanRequest.Link? in
                guard let source = numbers[edge.source], let destination = numbers[edge.destination] else { return nil }
                return .init(id: edge.id, source: source, destination: destination, lane: edge.lane)
            }
            return GraphPlanRequest(layout: layout, vertices: vertices.map(\.id), links: links, layoutDirection: layoutDirection)
        }

        @MainActor
        private func plan(_ request: GraphPlanRequest, sizes: [Int: CGSize]) -> GraphPlan? {
            guard !sizes.isEmpty else { return nil }
            var request = request
            request.sizes = request.vertices.indices.map { sizes[$0] ?? .zero }
            return planner.plan(for: request)
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct PlannedLayout: Layout {
        let request: GraphPlanRequest
        let planner: GraphPlanner

        private func plan(_ subviews: Subviews) -> GraphPlan {
            var request = request
            request.sizes = request.vertices.map { _ in .zero }
            for subview in subviews { request.sizes[subview[VertexNumber.self]].include(subview.sizeThatFits(.unspecified)) }
            return planner.plan(for: request)
        }

        func sizeThatFits(proposal _: ProposedViewSize, subviews: Subviews, cache _: inout Void) -> CGSize {
            plan(subviews).size
        }

        func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout Void) {
            let centers = plan(subviews).centers
            for subview in subviews {
                let center = centers[subview[VertexNumber.self]]
                subview.place(at: CGPoint(x: bounds.minX + center.x, y: bounds.minY + center.y), anchor: .center, proposal: .unspecified)
            }
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    private struct VertexNumber: LayoutValueKey {
        static var defaultValue: Int { 0 }
    }

    private struct VertexSizes: PreferenceKey {
        static var defaultValue: [Int: CGSize] { [:] }

        static func reduce(value: inout [Int: CGSize], nextValue: () -> [Int: CGSize]) {
            value.merge(nextValue()) { first, second in
                var size = first
                size.include(second)
                return size
            }
        }
    }

    extension CGSize {
        /// Grows to contain another size.
        fileprivate mutating func include(_ other: CGSize) { self = CGSize(width: max(width, other.width), height: max(height, other.height)) }
    }
#endif
