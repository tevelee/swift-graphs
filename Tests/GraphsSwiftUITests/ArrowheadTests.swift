#if canImport(SwiftUI)
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    struct ArrowheadTests {
        @Test func customHeadsRotateAndScaleWithTheVisibleShaft() throws {
            let bar = GraphArrowhead(shaftEnd: 0.5) { rect in
                Path(rect.insetBy(dx: rect.width * 0.4, dy: 0))
            }
            let frame = CGRect(x: 0, y: 0, width: 40, height: 40)
            for gap: CGFloat in [12, 60] {
                let route = EdgeRoute(
                    source: frame,
                    destination: frame.offsetBy(dx: 0, dy: 40 + gap),
                    lane: 0,
                    isLoop: false,
                    terminals: EdgeTerminals(arrow: ArrowSettings(shape: bar, size: 10, inset: 3))
                )
                let end = try #require(route.shaft.currentPoint)
                let size: CGFloat = gap == 12 ? 2 : 10
                #expect(end == CGPoint(x: 20, y: 40 + gap - 3 - size / 2))
                #expect(route.arrowhead.contains(end))
                #expect(abs(route.arrowhead.boundingRect.width - size) < 0.001)
                #expect(abs(route.arrowhead.boundingRect.height - size / 5) < 0.001)
            }
        }

        @Test func customHeadsKeepTheirIdentityWhenCopied() {
            let first = GraphArrowhead { Path($0) }
            let copy = first
            let second = GraphArrowhead { Path($0) }
            #expect(Set([first, copy, second]).count == 2)
            #expect(!GraphArrowhead.allCases.contains(first))
            #expect(Set(GraphArrowhead.allCases).count == GraphArrowhead.allCases.count)
        }

        @Test(arguments: [GraphArrowhead.hollowTriangle, .hollowDiamond, .hollowCircle])
        func hollowHeadsKeepTheirOutlineAndClearCenter(_ shape: GraphArrowhead) {
            for length: CGFloat in [3, 8, 12] {
                let base = CGPoint(x: 20, y: 10)
                let tip = CGPoint(x: base.x + length, y: base.y)
                let head = shape.path(tip: tip, base: base)
                #expect(abs(head.boundingRect.minX - base.x) < 0.001)
                #expect(abs(head.boundingRect.maxX - tip.x) < 0.001)
                #expect(head.contains(CGPoint(x: base.x + length * 0.05, y: base.y)))
                #expect(!head.contains(CGPoint(x: base.x + length / 2, y: base.y)))
                let rimX = shape == .hollowTriangle ? base.x + length * 0.1 : base.x + length / 2
                #expect(head.contains(CGPoint(x: rimX, y: base.y + length * 0.4)))
            }
        }

        @Test func socketsOpenTowardTheDestination() {
            let socket = GraphArrowhead.halfCircle
            let tip = CGPoint(x: 20, y: 20)
            for (dx, dy): (CGFloat, CGFloat) in [(12, 0), (0, -8), (-3, 0), (3, 4)] {
                let base = CGPoint(x: tip.x - dx, y: tip.y - dy)
                let head = socket.path(tip: tip, base: base)
                #expect(head.contains(socket.join(tip: tip, base: base)))
                #expect(!head.contains(CGPoint(x: tip.x - dx * 0.1, y: tip.y - dy * 0.1)))
                for side: CGFloat in [-0.4, 0.4] {
                    #expect(head.contains(CGPoint(x: tip.x - dx * 0.1 + dy * side, y: tip.y - dy * 0.1 - dx * side)))
                }
            }
        }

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
