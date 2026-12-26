#if canImport(SwiftUI)
    import SwiftUI

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagram {
        /// Places a label just outside a measured vertex, centered along the chosen side.
        ///
        /// The label draws above the diagram without changing the layout or intercepting
        /// gestures. Add outer padding to leave room for labels beyond the diagram bounds.
        /// If the vertex is absent, the label is omitted.
        public func graphAnnotation<Label: View>(
            at vertex: Vertex,
            position: SwiftUI.Edge = .top,
            spacing: CGFloat = 6,
            @ViewBuilder _ label: @escaping () -> Label
        ) -> Self {
            guard let index = data.vertices.firstIndex(of: vertex) else { return self }
            var result = self
            let anchor = DiagramAnnotation(index: index, position: position, spacing: spacing)
            result.annotations.append((anchor, { AnyView(label()) }))
            return result.graphOverlay { proxy in
                if let frame = proxy.frame(of: vertex) {
                    let anchor = Color.clear.frame(width: frame.width, height: frame.height)
                    let caption = label().fixedSize()
                    Group {
                        switch position {
                            case .top:
                                anchor.overlay(alignment: .top) { caption.alignmentGuide(.top) { $0.height + spacing } }
                            case .bottom:
                                anchor.overlay(alignment: .bottom) { caption.alignmentGuide(.bottom) { _ in -spacing } }
                            case .leading:
                                anchor.overlay(alignment: .leading) { caption.alignmentGuide(.leading) { $0.width + spacing } }
                            case .trailing:
                                anchor.overlay(alignment: .trailing) { caption.alignmentGuide(.trailing) { _ in -spacing } }
                        }
                    }
                    .position(x: frame.midX, y: frame.midY)
                    .allowsHitTesting(false)
                }
            }
        }

        /// Reserves rectangles for custom annotations when using `edgeLabelPosition`.
        ///
        /// Supply diagram-local coordinates, as in `graphOverlay`. Repeated calls
        /// add more rectangles. The closure also runs during measurement, so use
        /// it only to read geometry.
        public func edgeLabelObstacles(_ regions: @escaping @Sendable (Proxy) -> [CGRect]) -> Self where Vertex: Sendable, Edge: Sendable {
            var result = self
            result.labelObstacles.append { [vertices = data.vertices, edges = data.edges] frames, routes, bounds in
                // Normalize measurements to the proxy's top leading origin, then
                // translate the returned rectangles back into layout coordinates.
                let origin = bounds.origin
                let shift = CGAffineTransform(translationX: -origin.x, y: -origin.y)
                var lookup: [Vertex: CGRect] = [:]
                for (vertex, frame) in zip(vertices, frames) where !frame.isNull {
                    lookup[vertex] = frame.applying(shift)
                }
                let proxy = Proxy(
                    vertices: vertices,
                    edges: edges,
                    bounds: CGRect(origin: .zero, size: bounds.size),
                    frames: lookup,
                    paths: routes.map { $0?.path.applying(shift) },
                    camera: nil
                )
                return regions(proxy).compactMap { rect in
                    guard !rect.isEmpty, !rect.isInfinite, rect.minX.isFinite, rect.minY.isFinite,
                        rect.maxX.isFinite, rect.maxY.isFinite
                    else { return nil }
                    return rect.offsetBy(dx: origin.x, dy: origin.y)
                }
            }
            return result
        }

        /// Draws a background around the measured frames of the given vertices.
        ///
        /// Supply a shape or any view that fills the proposed size. Missing vertices
        /// are ignored. A cluster with no visible members draws nothing. Add outer
        /// clusters last to draw them behind inner clusters. Cluster backgrounds
        /// let gestures pass through. Negative padding is treated as zero.
        public func graphCluster<Content: View>(
            _ vertices: some Sequence<Vertex>,
            padding: CGFloat = 12,
            @ViewBuilder _ content: @escaping () -> Content
        ) -> Self {
            let members = Array(vertices)
            return graphBackground { proxy in
                if let frame = proxy.frame(of: members) {
                    content().clusterFrame(frame, padding: padding)
                }
            }
        }

        /// Draws one cluster background per key, in order of first appearance.
        ///
        /// Grouping leaves the layout unchanged. Order siblings or choose positions
        /// that keep the members of each group together.
        public func graphClusters<Key: Hashable, Content: View>(
            by key: @escaping (Vertex) -> Key,
            padding: CGFloat = 12,
            @ViewBuilder _ content: @escaping (Key) -> Content
        ) -> Self {
            graphBackground { proxy in
                ForEach(proxy.clusterFrames(by: key), id: \.key) { group in
                    content(group.key).clusterFrame(group.frame, padding: padding)
                }
            }
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagramProxy {
        fileprivate func clusterFrames<Key: Hashable>(by key: (Vertex) -> Key) -> [(key: Key, frame: CGRect)] {
            var indices: [Key: Int] = [:]
            var groups: [(key: Key, frame: CGRect)] = []
            for vertex in vertices {
                guard let frame = frame(of: vertex) else { continue }
                let group = key(vertex)
                if let index = indices[group] {
                    groups[index].frame = groups[index].frame.union(frame)
                } else {
                    indices[group] = groups.count
                    groups.append((group, frame))
                }
            }
            return groups
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    struct DiagramAnnotation: Sendable {
        let index: Int
        let position: SwiftUI.Edge
        let spacing: CGFloat

        func frame(beside vertex: CGRect, size: CGSize) -> CGRect {
            var origin = CGPoint(x: vertex.midX - size.width / 2, y: vertex.midY - size.height / 2)
            switch position {
                case .top: origin.y = vertex.minY - spacing - size.height
                case .bottom: origin.y = vertex.maxY + spacing
                case .leading: origin.x = vertex.minX - spacing - size.width
                case .trailing: origin.x = vertex.maxX + spacing
            }
            return CGRect(origin: origin, size: size)
        }
    }

    extension View {
        fileprivate func clusterFrame(_ bounds: CGRect, padding: CGFloat) -> some View {
            let extra = 2 * max(0, padding)
            return frame(width: bounds.width + extra, height: bounds.height + extra)
                .position(x: bounds.midX, y: bounds.midY)
                .allowsHitTesting(false)
        }
    }
#endif
