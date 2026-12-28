#if canImport(SwiftUI)
    import SwiftUI

    struct EdgeRoute {
        let start: CGPoint
        let end: CGPoint
        let path: Path
        let shaft: Path
        let midpoint: CGPoint
        let shaftMidpoint: CGPoint
        let arrowhead: Path
        let headLength: CGFloat
    }

    extension EdgeRoute {

        init(
            source: CGRect,
            destination: CGRect,
            lane: CGFloat,
            isLoop: Bool,
            bypass: Axis? = nil,
            axis: Axis? = nil,
            routing: GraphEdgeRouting = .direct,
            outline: some Shape = Rectangle(),
            destinationOutline: (any Shape)? = nil,
            terminals: EdgeTerminals = EdgeTerminals()
        ) {
            if let blend = terminals.blend, blend.isIntermediate, !isLoop, lane == 0, bypass == nil {
                var fixed = terminals
                fixed.blend = nil
                self = blend.interpolate(
                    { mode in
                        EdgeRoute(
                            source: source,
                            destination: destination,
                            lane: lane,
                            isLoop: false,
                            axis: axis,
                            routing: mode,
                            outline: outline,
                            destinationOutline: destinationOutline,
                            terminals: fixed
                        )
                    },
                    arrow: terminals.arrow
                )
                return
            }
            let target: CGPoint
            // Build the visible curve and locate its label for either endpoint.
            let append: (inout Path, CGPoint) -> CGPoint
            let control: CGPoint
            if isLoop {
                let height = 40 + 36 * lane
                let width = max(source.width * 0.6, 24) + lane * 10
                start = terminals.start(
                    in: source,
                    fallback: boundary(of: source, toward: CGPoint(x: source.midX - source.width / 4, y: source.minY), outline: outline)
                )
                target = terminals.end(
                    in: destination,
                    fallback: boundary(of: source, toward: CGPoint(x: source.midX + source.width / 4, y: source.minY), outline: outline)
                )
                let left = CGPoint(x: source.midX - width, y: source.minY - height)
                control = CGPoint(x: source.midX + width, y: left.y)
                append = { [start] line, endpoint in
                    line.addCurve(to: endpoint, control1: left, control2: control)
                    return CGPoint(
                        x: (start.x + endpoint.x + 3 * (left.x + control.x)) / 8,
                        y: (start.y + endpoint.y + 6 * left.y) / 8
                    )
                }
            } else if routing != .direct, lane == 0, bypass == nil,
                let direction = separatedAxis(source, destination, preferred: axis)
            {
                let first: CGPoint
                if direction == .horizontal {
                    let forward = source.midX < destination.midX
                    start = terminals.start(in: source, fallback: CGPoint(x: forward ? source.maxX : source.minX, y: source.midY))
                    target = terminals.end(in: destination, fallback: CGPoint(x: forward ? destination.minX : destination.maxX, y: destination.midY))
                    first = CGPoint(x: (start.x + target.x) / 2, y: start.y)
                    control = CGPoint(x: first.x, y: target.y)
                } else {
                    let forward = source.midY < destination.midY
                    start = terminals.start(in: source, fallback: CGPoint(x: source.midX, y: forward ? source.maxY : source.minY))
                    target = terminals.end(in: destination, fallback: CGPoint(x: destination.midX, y: forward ? destination.minY : destination.maxY))
                    first = CGPoint(x: start.x, y: (start.y + target.y) / 2)
                    control = CGPoint(x: target.x, y: first.y)
                }
                if routing == .orthogonal {
                    append = { line, endpoint in
                        line.addLine(to: first)
                        line.addLine(to: control)
                        line.addLine(to: endpoint)
                        return CGPoint(x: (first.x + control.x) / 2, y: (first.y + control.y) / 2)
                    }
                } else {
                    append = { [start] line, endpoint in
                        // Balance the handles across the available span so a
                        // steep curve eases into the arrow from either direction.
                        let dx = direction == .horizontal ? (endpoint.x - start.x) * 2 / 3 : 0
                        let dy = direction == .vertical ? (endpoint.y - start.y) * 2 / 3 : 0
                        let a = CGPoint(x: start.x + dx, y: start.y + dy)
                        let b = CGPoint(x: endpoint.x - dx, y: endpoint.y - dy)
                        line.addCurve(to: endpoint, control1: a, control2: b)
                        return CGPoint(x: (start.x + endpoint.x) / 2, y: (start.y + endpoint.y) / 2)
                    }
                }
            } else {
                let dx = destination.midX - source.midX
                let dy = destination.midY - source.midY
                if let bypass {
                    let distance = 80 + abs(lane) * 56
                    if bypass == .horizontal {
                        let top = lane == 0 || lane * dx < 0
                        start = terminals.start(in: source, fallback: CGPoint(x: source.midX, y: top ? source.minY : source.maxY))
                        target = terminals.end(in: destination, fallback: CGPoint(x: destination.midX, y: top ? destination.minY : destination.maxY))
                        control = CGPoint(x: start.x + dx / 2, y: top ? min(start.y, target.y) - distance : max(start.y, target.y) + distance)
                    } else {
                        let right = lane == 0 || lane * dy < 0
                        start = terminals.start(in: source, fallback: CGPoint(x: right ? source.maxX : source.minX, y: source.midY))
                        target = terminals.end(in: destination, fallback: CGPoint(x: right ? destination.maxX : destination.minX, y: destination.midY))
                        control = CGPoint(x: right ? max(start.x, target.x) + distance : min(start.x, target.x) - distance, y: start.y + dy / 2)
                    }
                } else {
                    // Start with the visible gap. The center-to-center midpoint
                    // can lie inside the wider of two unequal labels.
                    let a = terminals.start(in: source, fallback: boundary(of: source, toward: CGPoint(x: destination.midX, y: destination.midY)))
                    let b = terminals.end(in: destination, fallback: boundary(of: destination, toward: CGPoint(x: source.midX, y: source.midY)))
                    let bend = 56 * lane / max(hypot(dx, dy), 1)
                    control = CGPoint(x: (a.x + b.x) / 2 - bend * dy, y: (a.y + b.y) / 2 + bend * dx)
                    start = terminals.start(in: source, fallback: boundary(of: source, toward: control, outline: outline))
                    if let destinationOutline {
                        target = terminals.end(in: destination, fallback: boundary(of: destination, toward: control, outline: destinationOutline))
                    } else {
                        target = terminals.end(in: destination, fallback: boundary(of: destination, toward: control, outline: outline))
                    }
                }
                append = { [start] line, endpoint in
                    line.addQuadCurve(to: endpoint, control: control)
                    return CGPoint(x: (start.x + endpoint.x + 2 * control.x) / 4, y: (start.y + endpoint.y + 2 * control.y) / 4)
                }
            }
            // Keep the final control point on the axis of the arrow. Ending
            // the stroke at the base prevents it from showing through the fill.
            let arrow = terminals.arrow
            let dx = target.x - control.x
            let dy = target.y - control.y
            let length = max(hypot(dx, dy), 1)
            let gap = min(0.5, arrow.inset / length)
            end = CGPoint(x: target.x - dx * gap, y: target.y - dy * gap)
            let scale = min((1 - gap) * 2 / 3, arrow.size / length)
            let base = CGPoint(x: end.x - dx * scale, y: end.y - dy * scale)
            headLength = hypot(dx, dy) * scale
            let join = arrow.shape.join(tip: end, base: base)
            var line = Path()
            line.move(to: start)
            var stem = line
            midpoint = append(&line, end)
            shaftMidpoint = append(&stem, join)
            path = line
            shaft = stem
            arrowhead = arrow.shape.path(tip: end, base: base)
        }
    }

    private func separatedAxis(_ a: CGRect, _ b: CGRect, preferred: Axis?) -> Axis? {
        let horizontal = abs(a.midX - b.midX) - (a.width + b.width) / 2
        let vertical = abs(a.midY - b.midY) - (a.height + b.height) / 2
        if let preferred, (preferred == .horizontal ? horizontal : vertical) > 0 { return preferred }
        guard max(horizontal, vertical) > 0 else { return nil }
        return horizontal >= vertical ? .horizontal : .vertical
    }

    private func boundary<S: Shape>(of frame: CGRect, toward point: CGPoint, outline: S = Rectangle()) -> CGPoint {
        let dx = point.x - frame.midX
        let dy = point.y - frame.midY
        let tx = dx == 0 ? CGFloat.infinity : frame.width / (2 * abs(dx))
        let ty = dy == 0 ? CGFloat.infinity : frame.height / (2 * abs(dy))
        func position(_ t: CGFloat) -> CGPoint { CGPoint(x: frame.midX + dx * t, y: frame.midY + dy * t) }
        var high = min(1, tx, ty)
        guard S.self != Rectangle.self else { return position(high) }
        let path = outline.path(in: frame)
        if path.contains(position(high)) { return position(high) }
        // Bisect the ray from the center to the frame, to within a fraction of a point.
        var low: CGFloat = 0
        for _ in 0 ..< 16 {
            if (high - low) * max(abs(dx), abs(dy)) < 0.02 { break }
            let middle = (low + high) / 2
            if path.contains(position(middle)) { low = middle } else { high = middle }
        }
        return position(high)
    }
#endif
