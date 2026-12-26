#if canImport(SwiftUI)
    import SwiftUI

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    struct DiagramPlacementLayout: Layout {
        let placement: GraphDiagramPlacement
        var labels: EdgeLabelPlan?

        struct Measurements {
            var frames: [CGRect]
            var bounds: CGRect
        }

        func makeCache(subviews: Subviews) -> Measurements {
            let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
            let count = labels.map { $0.positions.count + $0.annotations.count } ?? 0
            var frames = placement.frames(sizes: Array(sizes.dropLast(count)))
            var bounds = frames.reduce(CGRect.null) { $0.union($1) }
            for edge in placement.routes where edge.lane != 0 || edge.source == edge.destination || edge.bypass != nil {
                let route = edge.route(from: frames[edge.source], to: frames[edge.destination])
                bounds = bounds.union(route.path.boundingRect.insetBy(dx: -2, dy: -2))
            }
            if let labels {
                let placements = labels.resolve(placement, frames: frames, sizes: Array(sizes.suffix(count)), bounds: bounds)
                for label in placements {
                    bounds = bounds.union(label.bounds.insetBy(dx: -2, dy: -2))
                    frames.append(label.bounds)
                }
                for size in sizes.suffix(labels.annotations.count) { frames.append(CGRect(origin: bounds.origin, size: size)) }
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
