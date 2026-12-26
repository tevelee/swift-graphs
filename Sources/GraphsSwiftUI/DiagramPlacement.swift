#if canImport(SwiftUI)
    import SwiftUI

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    struct DiagramPlacementLayout: Layout {
        let placement: GraphDiagramPlacement
        struct Measurements {
            var frames: [CGRect]
            var bounds: CGRect
        }

        func makeCache(subviews: Subviews) -> Measurements {
            let frames = placement.frames(sizes: subviews.map { $0.sizeThatFits(.unspecified) })
            var bounds = frames.reduce(CGRect.null) { $0.union($1) }
            for edge in placement.routes where edge.lane != 0 || edge.source == edge.destination || edge.bypass != nil {
                let route = edge.route(from: frames[edge.source], to: frames[edge.destination])
                bounds = bounds.union(route.path.boundingRect.insetBy(dx: -2, dy: -2))
            }
            return Measurements(frames: frames, bounds: bounds.isNull ? .zero : bounds)
        }

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Measurements) -> CGSize {
            cache.bounds.size
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Measurements) {
            for (subview, frame) in zip(subviews, cache.frames) {
                let center = CGPoint(x: bounds.midX + frame.midX - cache.bounds.midX, y: bounds.midY + frame.midY - cache.bounds.midY)
                subview.place(at: center, anchor: .center, proposal: .unspecified)
            }
        }
    }
#endif
