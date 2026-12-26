#if canImport(SwiftUI)
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    struct ArrowheadTests {
        @Test func curvesJoinTheCenterOfTheArrowBase() throws {
            let frame = CGRect(x: 0, y: 0, width: 40, height: 40)
            for axis in [Axis.vertical, .horizontal] {
                for gap: CGFloat in [6, 28, 54] {
                    let other = frame.offsetBy(dx: axis == .vertical ? 140 : 40 + gap, dy: axis == .vertical ? 40 + gap : 140)
                    for (source, destination) in [(frame, other), (other, frame)] {
                        let route = EdgeRoute(source: source, destination: destination, lane: 0, isLoop: false, axis: axis, routing: .curved)
                        let base = try #require(route.shaft.currentPoint)
                        let head = route.arrowhead.boundingRect
                        #expect(route.path.currentPoint == route.end)
                        #expect(route.shaftMidpoint == CGPoint(x: (route.start.x + base.x) / 2, y: (route.start.y + base.y) / 2))
                        try checkTangent(route)
                        if axis == .vertical {
                            #expect(base.x == head.midX)
                            #expect(base.y == (source.midY < destination.midY ? head.minY : head.maxY))
                            #expect(head.height < gap)
                        } else {
                            #expect(base.y == head.midY)
                            #expect(base.x == (source.midX < destination.midX ? head.minX : head.maxX))
                            #expect(head.width < gap)
                        }
                        let overlap = route.shaft.boundingRect.intersection(head)
                        #expect(overlap.isEmpty)
                    }
                }
            }
        }

        @Test func loopsParallelEdgesAndDetoursEnterArrowheadsAlongTheirAxis() throws {
            let a = CGRect(x: 0, y: 0, width: 84, height: 32)
            let b = CGRect(x: 160, y: 24, width: 64, height: 52)
            try checkTangent(EdgeRoute(source: a, destination: a, lane: 0, isLoop: true))
            try checkTangent(EdgeRoute(source: a, destination: b, lane: -0.5, isLoop: false))
            try checkTangent(EdgeRoute(source: b, destination: a, lane: 0.5, isLoop: false))
            try checkTangent(EdgeRoute(source: a, destination: b, lane: 0, isLoop: false, bypass: .horizontal))
        }

        private func checkTangent(_ route: EdgeRoute) throws {
            var lastControl: CGPoint?
            route.shaft.forEach { element in
                switch element {
                    case .curve(_, _, let control), .quadCurve(_, let control): lastControl = control
                    default: break
                }
            }
            let control = try #require(lastControl)
            let base = try #require(route.shaft.currentPoint)
            let tangent = CGVector(dx: base.x - control.x, dy: base.y - control.y)
            let axis = CGVector(dx: route.end.x - base.x, dy: route.end.y - base.y)
            #expect(abs(tangent.dx * axis.dy - tangent.dy * axis.dx) < 0.001)
            #expect(tangent.dx * axis.dx + tangent.dy * axis.dy > 0)
        }
    }
#endif
