#if canImport(SwiftUI)
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    struct RouteInterpolationTests {
        let start = CGRect(x: 0, y: 0, width: 60, height: 40)
        let end = CGRect(x: 160, y: 88, width: 60, height: 40)

        private func route(_ blend: RouteBlend, lane: CGFloat = 0) -> EdgeRoute {
            EdgeRoute(
                source: start,
                destination: end,
                lane: lane,
                isLoop: false,
                axis: .horizontal,
                routing: blend.routing,
                terminals: EdgeTerminals(blend: blend)
            )
        }

        @Test func endpointsAndParallelRoutesKeepTheirOriginalPaths() {
            for mode in [GraphEdgeRouting.direct, .curved, .orthogonal] {
                let from = RouteBlend(from: mode, to: .curved, progress: -0.5)
                let to = RouteBlend(from: .orthogonal, to: mode, progress: 1.5)
                let expected = EdgeRoute(source: start, destination: end, lane: 0, isLoop: false, axis: .horizontal, routing: mode)
                #expect(route(from).path == expected.path)
                #expect(route(to).shaft == expected.shaft)
                let mix = RouteBlend(from: .direct, to: mode, progress: 0.6)
                #expect(route(mix, lane: 0.5).path == route(from, lane: 0.5).path)
            }
        }

        @Test func arrowStaysOnTheIncomingTangentBetweenEveryPairOfRoutes() throws {
            let modes = [GraphEdgeRouting.direct, .curved, .orthogonal]
            for a in modes {
                for b in modes where a != b {
                    for step in 1 ..< 10 {
                        let amount = CGFloat(step) / 10
                        let edge = route(RouteBlend(from: a, to: b, progress: amount))
                        var incoming: CGPoint?
                        edge.shaft.forEach {
                            if case .curve(_, _, let control) = $0 { incoming = control }
                        }
                        let handle = try #require(incoming)
                        let base = try #require(edge.shaft.currentPoint)
                        let dx = edge.end.x - base.x
                        let dy = edge.end.y - base.y
                        #expect(abs(hypot(dx, dy) - 8) < 0.0001)
                        // Path stores coordinates at single precision. Check the
                        // perpendicular distance in points, independent of handle length.
                        let deviation = abs((base.x - handle.x) * dy - (base.y - handle.y) * dx) / hypot(dx, dy)
                        #expect(deviation < 0.0001)
                        #expect((base.x - handle.x) * dx + (base.y - handle.y) * dy > 0)
                        let tip = try #require(edge.path.currentPoint)
                        #expect(hypot(tip.x - edge.end.x, tip.y - edge.end.y) < 0.0001)
                        #expect(edge.path != route(RouteBlend(a)).path)
                        #expect(edge.path != route(RouteBlend(b)).path)
                    }
                }
            }
        }

        @Test func halfTurnInterpolatesBezierControlPointsIncludingInterruptedMotion() {
            let blend = RouteBlend(from: .curved, to: .orthogonal, progress: 0.5)
            let half = route(blend)
            // Equal-weight cubic and right-angle routes share exactly the same center.
            #expect(abs(half.midpoint.x - 110) < 0.0001)
            #expect(abs(half.midpoint.y - 64) < 0.0001)
            let interrupted = route(RouteBlend(blend.weights.scaled(by: 0.5)))
            let straight = route(RouteBlend(.direct))
            #expect(abs(interrupted.start.y - (half.start.y + straight.start.y) / 2) < 0.0001)
            #expect(interrupted.shaft != half.shaft)
        }
    }
#endif
