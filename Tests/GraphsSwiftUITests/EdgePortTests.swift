#if canImport(SwiftUI)
    @testable import GraphsSwiftUI
    import SwiftUI
    import Testing

    struct EdgePortTests {
        @Test func portsFollowTheMeasuredFrameAcrossRoutes() throws {
            let from = CGRect(x: 10, y: 10, width: 80, height: 40)
            let to = CGRect(x: 190, y: 100, width: 40, height: 60)
            let port = UnitPoint(x: 1, y: 0.25)
            let layout = GraphDiagramLayout<String>.layered().connections(from: port, to: .leading).reversed()
            let placement = layout.prepare(["Desk", "Mix"], [GraphDiagramConnection(source: 0, destination: 1)], true)
            for routing in [GraphEdgeRouting.direct, .curved, .orthogonal] {
                let edge = EdgeRoute(
                    source: from,
                    destination: to,
                    lane: 0,
                    isLoop: false,
                    axis: .horizontal,
                    routing: routing,
                    terminals: EdgeTerminals(ports: placement.ports)
                )
                #expect(edge.start == CGPoint(x: 90, y: 20))
                #expect(edge.end == CGPoint(x: 190, y: 130))
                #expect(edge.path.currentPoint == edge.end)
            }
        }

        @Test func arrowInsetsAndShaftLengthsRespectTheTip() throws {
            let frame = CGRect(x: 0, y: 0, width: 40, height: 40)
            for shape in GraphArrowhead.allCases {
                let settings = ArrowSettings(shape: shape, size: 12, inset: 5)
                let edge = EdgeRoute(
                    source: frame,
                    destination: frame.offsetBy(dx: 120, dy: 0),
                    lane: 0,
                    isLoop: false,
                    terminals: EdgeTerminals(arrow: settings)
                )
                #expect(edge.end == CGPoint(x: 115, y: 20))
                let shaft = try #require(edge.shaft.currentPoint)
                switch shape {
                    case .none, .open: #expect(shaft == edge.end)
                    case .chevron: #expect(shaft.x == 107)
                    case .halfCircle: #expect(shaft.x == 109)
                    default: #expect(shaft.x == 103)
                }
                #expect(edge.arrowhead.isEmpty == (shape == .none))
            }
        }
    }
#endif
