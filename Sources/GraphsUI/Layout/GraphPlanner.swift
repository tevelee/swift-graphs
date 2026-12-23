#if canImport(SwiftUI)
    import SwiftUI

    /// Everything that decides where a layout puts vertices and lines.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    struct GraphPlanRequest: @unchecked Sendable, Equatable {
        // The vertices are values that nobody changes. Layouts only compare them, on whatever thread SwiftUI chooses.
        struct Link: Equatable {
            let id: GraphDiagramStyleConfiguration.Edge.ID
            let source, destination: Int
            let lane: Lane
        }

        /// Stands for a layout that cannot be compared.
        final class Token: Sendable {}

        let layout: any GraphLayout
        private let token: Token?
        let vertices: [AnyHashable]
        let links: [Link]
        let layoutDirection: LayoutDirection
        var sizes: [CGSize] = []

        init(layout: some GraphLayout, vertices: [AnyHashable], links: [Link], layoutDirection: LayoutDirection) {
            self.layout = layout
            token = layout is any Equatable ? nil : Token()
            self.vertices = vertices
            self.links = links
            self.layoutDirection = layoutDirection
        }

        static func == (lhs: Self, rhs: Self) -> Bool {
            func isEqual<Value: Equatable>(_ value: Value, _ other: Any) -> Bool { value == other as? Value }
            guard lhs.token === rhs.token, lhs.sizes == rhs.sizes, lhs.links == rhs.links, lhs.vertices == rhs.vertices,
                lhs.layoutDirection == rhs.layoutDirection
            else { return false }
            guard let layout = lhs.layout as? any Equatable else { return lhs.token != nil }
            return isEqual(layout, rhs.layout)
        }
    }

    /// What a layout decided.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    struct GraphPlan {
        private(set) var size = CGSize.zero
        private(set) var centers: [CGPoint] = []
        private(set) var frames: [AnyHashable: CGRect] = [:]
        private(set) var areas: [CGRect] = []
        private(set) var routes: [GraphDiagramStyleConfiguration.Edge.ID: GraphRoute] = [:]

        init(_ request: GraphPlanRequest) {
            guard !request.vertices.isEmpty else { return }
            let vertices = zip(request.vertices, request.sizes).enumerated().map { GraphPlacement.Vertex(id: $1.0, size: $1.1, index: $0) }
            let edges = request.links.enumerated().map { number, link in
                GraphPlacement.Edge(
                    id: link.id,
                    source: vertices[link.source],
                    destination: vertices[link.destination],
                    index: number,
                    lane: link.lane
                )
            }
            var placement = GraphPlacement(vertices: vertices, edges: edges, layoutDirection: request.layoutDirection)
            request.layout.arrange(&placement)
            size = placement.size ?? placement.fittingSize
            centers = placement.positions.map { $0 ?? .zero }
            areas = placement.areas
            for (vertex, center) in zip(vertices, centers) {
                let corner = CGPoint(x: center.x - vertex.size.width / 2, y: center.y - vertex.size.height / 2)
                frames[vertex.id] = CGRect(origin: corner, size: vertex.size)
            }
            for edge in edges { routes[edge.id] = placement.routes[edge.index] }
        }
    }

    /// Keeps the latest plans. SwiftUI asks for them several times per update, and may do so from any thread.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    final class GraphPlanner: @unchecked Sendable {
        private let lock = NSLock()
        /// Two of them, because the sizes of the vertices arrive one after the other while the graph changes.
        private var latest: [(request: GraphPlanRequest, plan: GraphPlan)] = []

        func plan(for request: GraphPlanRequest) -> GraphPlan {
            lock.lock()
            defer { lock.unlock() }
            if let known = latest.first(where: { $0.request == request }) { return known.plan }
            let plan = GraphPlan(request)
            latest = [(request, plan)] + latest.prefix(1)
            return plan
        }
    }
#endif
