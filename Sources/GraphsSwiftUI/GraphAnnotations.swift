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
            graphOverlay { proxy in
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

    extension View {
        fileprivate func clusterFrame(_ bounds: CGRect, padding: CGFloat) -> some View {
            let extra = 2 * max(0, padding)
            return frame(width: bounds.width + extra, height: bounds.height + extra)
                .position(x: bounds.midX, y: bounds.midY)
                .allowsHitTesting(false)
        }
    }
#endif
