#if canImport(SwiftUI)
    import SwiftUI

    /// The positions of all vertices, and the routes between them, in the coordinates of one view.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    struct GraphScene {
        private(set) var vertices: [AnyHashable: Vertex] = [:]
        private(set) var frame = CGRect.zero
        private(set) var areas: [CGRect] = []
        private let arrangements: [Arrangement]

        init(_ geometry: GraphGeometry, in reader: GeometryProxy) {
            self.init(
                vertices: geometry.vertices.mapValues { vertex in
                    (reader[vertex.frame], vertex.outline.map { (reader[$0.frame], $0.path) })
                },
                plans: geometry.arrangements.map { ($0.plan, reader[$0.frame]) }
            )
        }

        init(vertices reported: [AnyHashable: (frame: CGRect, outline: (frame: CGRect, path: (CGRect) -> Path)?)], plans: [(GraphPlan, CGRect)]) {
            arrangements = plans.map { Arrangement(plan: $0, frame: $1) }
            areas = arrangements.flatMap { arrangement in arrangement.plan.areas.map(arrangement.place) }
            var bounds = arrangements.reduce(CGRect.null) { $0.union($1.frame) }
            for (id, vertex) in reported {
                // SwiftUI reports whole pixels. Where a layout knows better, take its word, so that lines do not tilt.
                let planned = arrangements.lazy.compactMap { $0.frame(of: id) }.first { $0.isClose(to: vertex.frame) }
                let frame = planned ?? vertex.frame
                let target = vertex.outline.map { $0.frame.isClose(to: vertex.frame) ? frame : $0.frame }
                vertices[id] = Vertex(frame: frame, outline: Outline(frame: target ?? frame, shape: vertex.outline?.path))
                bounds = bounds.union(frame)
            }
            if !bounds.isNull { frame = bounds }
        }

        func route(of edge: GraphDiagramStyleConfiguration.Edge.ID) -> GraphRoute? {
            for arrangement in arrangements { if let route = arrangement.route(of: edge) { return route } }
            return nil
        }

        /// The line between the outlines of two vertices, or nil if one is not on the screen.
        func line(of edge: GraphDiagramStyleConfiguration.Edge) -> GraphLine? {
            guard let source = vertices[edge.source]?.outline, let destination = vertices[edge.destination]?.outline else { return nil }
            let route = route(of: edge.id) ?? GraphRoute()
            let arrowhead = edge.isDirected ? GraphArrowhead.open() : nil
            guard !edge.isLoop else {
                let side = (route.source.side ?? .trailing).direction
                return GraphLine(
                    points: loop(at: source, side: side, lane: edge.lane),
                    directions: [side, nil, nil, side * -1],
                    isLoop: true,
                    arrowhead: arrowhead
                )
            }
            let (head, tail) = (source.stem(route.source), destination.stem(route.destination))
            let isDirect = head == nil && tail == nil && route.points.isEmpty
            let shift = isDirect ? shift(of: edge.lane, from: source, to: destination) : .zero
            let (start, end) = (source.center + shift, destination.center + shift)
            let first = head ?? [source.border(from: start, toward: route.points.first ?? tail?.last ?? end)]
            let last = tail ?? [destination.border(from: end, toward: route.points.last ?? head?.last ?? start)]
            var points = first + route.points + last.reversed()
            if isDirect {
                // If the vertices touch, there is nothing to draw. Keep the place in the middle for a label.
                let ahead = (last[0].x - first[0].x) * (end.x - start.x) + (last[0].y - first[0].y) * (end.y - start.y)
                if ahead <= 0 { points = [first[0].toward(last[0], 0.5)] }
            }
            let departure = head == nil ? nil : route.source.side?.direction
            let arrival = tail == nil ? nil : route.destination.side.map { $0.direction * -1 }
            // If a line leaves and enters in the same direction, it keeps that direction everywhere, as between layers.
            let heading = departure == arrival ? departure : nil
            return GraphLine(
                points: points,
                directions: first.map { _ in departure } + route.points.map { _ in heading } + last.map { _ in arrival },
                arrowhead: arrowhead
            )
        }

        /// Lines between the same vertices are parallel. Measures the shift in one direction for both ways.
        private func shift(of lane: Lane, from source: Outline, to destination: Outline) -> CGSize {
            let distance = source.center.distance(to: destination.center)
            guard lane.count > 1, distance > 0 else { return .zero }
            let across = CGVector(
                dx: (source.center.y - destination.center.y) / distance,
                dy: (destination.center.x - source.center.x) / distance
            )
            // All of them have to fit on the smaller vertex.
            let room = [source, destination].map { outline in
                outline.border(from: outline.center, toward: outline.center + across.size).distance(to: outline.center)
            }
            let step = min(8, 1.6 * min(room[0], room[1]) / CGFloat(lane.count))
            return (across * (lane.offset(step: step) * (lane.isForward ? 1 : -1))).size
        }

        /// The corners of a line that leaves a vertex on one side, and returns there.
        private func loop(at outline: Outline, side: CGVector, lane: Lane) -> [CGPoint] {
            let along = CGVector(dx: abs(side.dy), dy: abs(side.dx))
            let (depth, breadth) =
                side.dx == 0
                ? (outline.frame.height, outline.frame.width) : (outline.frame.width, outline.frame.height)
            // The arrowhead extends below the line by about four points.
            let space = max(2, breadth / 2 - 5) * CGFloat(lane.index + 1) / CGFloat(lane.count)
            let opening = min(8 + 4 * CGFloat(lane.index), space)
            let reach = side * (depth / 2 + lane.reach - 2)
            let (first, last) = (outline.center + (along * -opening).size, outline.center + (along * opening).size)
            return [
                outline.border(from: first, toward: first + side.size), first + reach.size,
                last + reach.size, outline.border(from: last, toward: last + side.size),
            ]
        }
    }

    // MARK: - Vertices

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphScene {
        struct Vertex {
            let frame: CGRect
            let outline: Outline
        }

        /// The shape at which lines end.
        struct Outline {
            let frame: CGRect
            /// Nil stands for the frame itself.
            private let border: CurveChain?

            init(frame: CGRect, shape: ((CGRect) -> Path)?) {
                self.frame = frame
                border = shape.map { CurveChain($0(frame)) }
            }

            var center: CGPoint { CGPoint(x: frame.midX, y: frame.midY) }

            /// The point where a line from inside the shape crosses its border.
            ///
            /// - Parameters:
            ///   - start: Where the line starts.
            ///   - target: Where the line goes. Only the direction counts.
            /// - Returns: The point on the border.
            func border(from start: CGPoint, toward target: CGPoint) -> CGPoint {
                let length = start.distance(to: target)
                guard length > 0 else { return start }
                let direction = CGVector(dx: (target.x - start.x) / length, dy: (target.y - start.y) / length)
                func exit(_ low: CGFloat, _ high: CGFloat, _ position: CGFloat, _ step: CGFloat) -> CGFloat {
                    step == 0 ? .infinity : ((step > 0 ? high : low) - position) / step
                }
                let distance =
                    border?.lastCrossing(toward: direction, from: start)
                    ?? max(0, min(exit(frame.minX, frame.maxX, start.x, direction.dx), exit(frame.minY, frame.maxY, start.y, direction.dy)))
                return start + (direction * distance).size
            }

            /// The straight part of a line next to the vertex, from the border outward, or nil if the line can leave anywhere.
            func stem(_ end: GraphRoute.End) -> [CGPoint]? {
                guard let direction = end.side?.direction else { return nil }
                let base = center + CGSize(width: abs(direction.dy) * end.offset, height: abs(direction.dx) * end.offset)
                let border = border(from: base, toward: base + direction.size)
                let turn = end.length > border.distance(to: base) ? base + (direction * end.length).size : border
                // Always two points, so that lines move without a twist in animations.
                return [border, turn]
            }
        }
    }

    // MARK: - Layouts

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphScene {
        /// The result of a layout, at the place and in the size it has on the screen.
        private struct Arrangement {
            let plan: GraphPlan
            let frame: CGRect
            private let scale: CGSize

            init(plan: GraphPlan, frame: CGRect) {
                self.plan = plan
                self.frame = frame
                func scale(_ actual: CGFloat, _ planned: CGFloat) -> CGFloat { planned > 0 && abs(actual - planned) >= 1 ? actual / planned : 1 }
                self.scale = CGSize(width: scale(frame.width, plan.size.width), height: scale(frame.height, plan.size.height))
            }

            func place(_ point: CGPoint) -> CGPoint {
                CGPoint(x: frame.minX + point.x * scale.width, y: frame.minY + point.y * scale.height)
            }

            func place(_ area: CGRect) -> CGRect {
                CGRect(origin: place(area.origin), size: CGSize(width: area.width * scale.width, height: area.height * scale.height))
            }

            func frame(of vertex: AnyHashable) -> CGRect? { plan.frames[vertex].map(place) }

            func route(of edge: GraphDiagramStyleConfiguration.Edge.ID) -> GraphRoute? {
                guard var route = plan.routes[edge] else { return nil }
                func place(_ end: GraphRoute.End) -> GraphRoute.End {
                    let isHorizontal = end.side?.direction.dx != 0
                    var end = end
                    end.offset *= isHorizontal ? scale.height : scale.width
                    end.length *= isHorizontal ? scale.width : scale.height
                    return end
                }
                route.points = route.points.map(self.place)
                (route.source, route.destination) = (place(route.source), place(route.destination))
                return route
            }
        }
    }

    extension CGRect {
        fileprivate func isClose(to other: CGRect) -> Bool {
            abs(minX - other.minX) < 1 && abs(minY - other.minY) < 1 && abs(maxX - other.maxX) < 1 && abs(maxY - other.maxY) < 1
        }
    }

    extension CGVector {
        fileprivate var size: CGSize { CGSize(width: dx, height: dy) }

        fileprivate static func * (vector: CGVector, factor: CGFloat) -> CGVector { CGVector(dx: vector.dx * factor, dy: vector.dy * factor) }
    }
#endif
