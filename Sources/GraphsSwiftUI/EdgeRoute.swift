#if canImport(SwiftUI)
    import SwiftUI

    struct EdgeRoute {
        let start: CGPoint
        let end: CGPoint
        let path: Path
        let midpoint: CGPoint
        let arrowhead: Path

        init(
            source: CGRect,
            destination: CGRect,
            lane: CGFloat,
            isLoop: Bool,
            bypass: Axis? = nil,
            axis: Axis? = nil,
            routing: GraphEdgeRouting = .direct,
            outline: some Shape = Rectangle()
        ) {
            var line = Path()
            let control: CGPoint
            if isLoop {
                let height = 40 + 36 * lane
                let width = max(source.width * 0.6, 24) + lane * 10
                start = boundary(of: source, toward: CGPoint(x: source.midX - source.width / 4, y: source.minY), outline: outline)
                end = boundary(of: source, toward: CGPoint(x: source.midX + source.width / 4, y: source.minY), outline: outline)
                let left = CGPoint(x: source.midX - width, y: source.minY - height)
                control = CGPoint(x: source.midX + width, y: left.y)
                line.move(to: start)
                line.addCurve(to: end, control1: left, control2: control)
                midpoint = CGPoint(x: source.midX, y: (start.y + end.y + 6 * left.y) / 8)
            } else if routing != .direct, lane == 0, bypass == nil,
                let direction = separatedAxis(source, destination, preferred: axis)
            {
                let first: CGPoint
                if direction == .horizontal {
                    let forward = source.midX < destination.midX
                    start = CGPoint(x: forward ? source.maxX : source.minX, y: source.midY)
                    end = CGPoint(x: forward ? destination.minX : destination.maxX, y: destination.midY)
                    first = CGPoint(x: (start.x + end.x) / 2, y: start.y)
                    control = CGPoint(x: first.x, y: end.y)
                } else {
                    let forward = source.midY < destination.midY
                    start = CGPoint(x: source.midX, y: forward ? source.maxY : source.minY)
                    end = CGPoint(x: destination.midX, y: forward ? destination.minY : destination.maxY)
                    first = CGPoint(x: start.x, y: (start.y + end.y) / 2)
                    control = CGPoint(x: end.x, y: first.y)
                }
                if routing == .orthogonal {
                    line.addLines([start, first, control, end])
                } else {
                    line.move(to: start)
                    line.addCurve(to: end, control1: first, control2: control)
                }
                midpoint = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
            } else {
                let dx = destination.midX - source.midX
                let dy = destination.midY - source.midY
                if let bypass {
                    let distance = 80 + abs(lane) * 56
                    if bypass == .horizontal {
                        let top = lane == 0 || lane * dx < 0
                        start = CGPoint(x: source.midX, y: top ? source.minY : source.maxY)
                        end = CGPoint(x: destination.midX, y: top ? destination.minY : destination.maxY)
                        control = CGPoint(x: start.x + dx / 2, y: top ? min(start.y, end.y) - distance : max(start.y, end.y) + distance)
                    } else {
                        let right = lane == 0 || lane * dy < 0
                        start = CGPoint(x: right ? source.maxX : source.minX, y: source.midY)
                        end = CGPoint(x: right ? destination.maxX : destination.minX, y: destination.midY)
                        control = CGPoint(x: right ? max(start.x, end.x) + distance : min(start.x, end.x) - distance, y: start.y + dy / 2)
                    }
                } else {
                    // Start with the visible gap. The center-to-center midpoint
                    // can lie inside the wider of two unequal labels.
                    let a = boundary(of: source, toward: CGPoint(x: destination.midX, y: destination.midY))
                    let b = boundary(of: destination, toward: CGPoint(x: source.midX, y: source.midY))
                    let bend = 56 * lane / max(hypot(dx, dy), 1)
                    control = CGPoint(x: (a.x + b.x) / 2 - bend * dy, y: (a.y + b.y) / 2 + bend * dx)
                    start = boundary(of: source, toward: control, outline: outline)
                    end = boundary(of: destination, toward: control, outline: outline)
                }
                line.move(to: start)
                line.addQuadCurve(to: end, control: control)
                midpoint = CGPoint(x: (start.x + end.x + 2 * control.x) / 4, y: (start.y + end.y + 2 * control.y) / 4)
            }
            path = line
            let angle = atan2(end.y - control.y, end.x - control.x)
            var arrow = Path()
            arrow.move(to: end)
            for offset in [-0.46, 0.46] as [CGFloat] {
                arrow.addLine(to: CGPoint(x: end.x - 9 * cos(angle + offset), y: end.y - 9 * sin(angle + offset)))
            }
            arrow.closeSubpath()
            arrowhead = arrow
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
