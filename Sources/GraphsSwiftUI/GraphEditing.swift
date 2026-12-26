#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    #if !os(tvOS)
        @available(macOS 13, iOS 16, watchOS 9, *)
        extension GraphDiagram {
            /// Lets people drag vertices relative to the chosen layout.
            ///
            /// Missing offsets start at zero. The diagram previews a drag and writes
            /// the cumulative offset in points when the drag ends. Positive values
            /// move right and down. Pinned vertices retain their offsets and ignore
            /// drags. Offsets leave the diagram's ideal size unchanged.
            public func vertexOffsets(_ offsets: Binding<[Vertex: CGSize]>, pinned: Set<Vertex> = []) -> Self {
                var result = self
                result.interaction.offsets = offsets
                result.interaction.pinned = pinned
                return result
            }

            /// Observes unpinned vertex drags in the diagram's coordinate space.
            /// Use alone for custom editing, or alongside `vertexOffsets(_:pinned:)`.
            /// The final callback runs after the offset has been committed.
            public func onVertexDrag(
                onChanged: @escaping (Vertex, DragGesture.Value) -> Void,
                onEnded: @escaping (Vertex, DragGesture.Value) -> Void = { _, _ in }
            ) -> Self {
                var result = self
                result.interaction.dragChanged = onChanged
                result.interaction.dragEnded = onEnded
                return result
            }

            /// Adds a handle to each vertex. Dropping it over another vertex
            /// sends the source and destination to the caller, who owns the graph.
            public func onConnectVertices(perform action: @escaping (Vertex, Vertex) -> Void) -> Self {
                var result = self
                result.interaction.connection = action
                return result
            }
        }
    #endif

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphInteraction {
        func movement(of vertex: Vertex, in space: Namespace.ID) -> some ViewModifier {
            Movement(interaction: self, vertex: vertex, space: space)
        }

        private struct Movement: ViewModifier {
            let interaction: GraphInteraction
            let vertex: Vertex
            let space: Namespace.ID
            @GestureState private var translation: CGSize = .zero
            @Environment(\.layoutDirection) private var direction

            func body(content: Content) -> some View {
                #if !os(tvOS)
                    if interaction.offsets != nil || interaction.dragChanged != nil {
                        let origin = interaction.offsets?.wrappedValue[vertex] ?? .zero
                        let sign: CGFloat = direction == .rightToLeft ? -1 : 1
                        let positioned = content.offset(x: sign * (origin.width + translation.width), y: origin.height + translation.height)
                        if interaction.pinned.contains(vertex) {
                            positioned
                        } else {
                            positioned.highPriorityGesture(
                                DragGesture(minimumDistance: 5, coordinateSpace: .named(space))
                                    .updating($translation) { value, state, _ in
                                        if interaction.offsets != nil { state = value.translation }
                                    }
                                    .onChanged { interaction.dragChanged?(vertex, $0) }
                                    .onEnded { value in
                                        interaction.move(vertex, by: value.translation)
                                        interaction.dragEnded?(vertex, value)
                                    }
                            )
                        }
                    } else {
                        content
                    }
                #else
                    content
                #endif
            }
        }

        var hasOverlay: Bool {
            #if !os(tvOS)
                connection != nil
            #else
                false
            #endif
        }

        @ViewBuilder
        func background(_ proxy: GraphDiagramProxy<Vertex, Edge>, in space: Namespace.ID) -> some View {
            #if !os(tvOS)
                if marquee {
                    Marquee(interaction: self, proxy: proxy, space: space)
                }
            #endif
        }

        @ViewBuilder
        func overlay(_ proxy: GraphDiagramProxy<Vertex, Edge>, in space: Namespace.ID) -> some View {
            #if !os(tvOS)
                if hasOverlay {
                    ForEach(proxy.vertices, id: \.self) { vertex in
                        if let frame = proxy.frame(of: vertex) {
                            Handle(interaction: self, proxy: proxy, space: space, vertex: vertex, origin: CGPoint(x: frame.maxX, y: frame.minY))

                        }
                    }
                }
            #endif
        }

        #if !os(tvOS)
            func move(_ vertex: Vertex, by translation: CGSize) {
                guard let offsets, !pinned.contains(vertex) else { return }
                let origin = offsets.wrappedValue[vertex] ?? .zero
                offsets.wrappedValue[vertex] = CGSize(width: origin.width + translation.width, height: origin.height + translation.height)
            }

            func select(in rect: CGRect, vertices: [Vertex], frame: (Vertex) -> CGRect?) {
                multiple?.wrappedValue = Set(vertices.filter { frame($0)?.intersects(rect.standardized) == true })
            }

            func connect(_ vertex: Vertex, to destination: Vertex?) {
                guard let destination, destination != vertex else { return }
                connection?(vertex, destination)
            }

            private struct Marquee: View {
                let interaction: GraphInteraction
                let proxy: GraphDiagramProxy<Vertex, Edge>
                let space: Namespace.ID
                @GestureState private var rectangle: CGRect?
                @Environment(\.layoutDirection) private var direction

                private func bounds(_ value: DragGesture.Value) -> CGRect {
                    let start = proxy.leading(value.startLocation, direction: direction)
                    let end = proxy.leading(value.location, direction: direction)
                    return CGRect(x: start.x, y: start.y, width: end.x - start.x, height: end.y - start.y).standardized
                }

                var body: some View {
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 5, coordinateSpace: .named(space))
                                .updating($rectangle) { value, state, _ in
                                    state = bounds(value)
                                }
                                .onEnded { value in
                                    interaction.select(in: bounds(value), vertices: proxy.vertices, frame: proxy.frame(of:))
                                }
                        )
                        .overlay {
                            if let rectangle {
                                Path(rectangle).fill(.tint.opacity(0.1))
                                Path(rectangle).stroke(.tint)
                            }
                        }
                }
            }

            private struct Handle: View {
                let interaction: GraphInteraction
                let proxy: GraphDiagramProxy<Vertex, Edge>
                let space: Namespace.ID
                let vertex: Vertex
                let origin: CGPoint
                @GestureState private var location: CGPoint?
                @Environment(\.layoutDirection) private var direction

                var body: some View {
                    ZStack {
                        if let location {
                            Path { path in
                                path.move(to: origin)
                                path.addLine(to: location)
                            }
                            .stroke(.tint, style: StrokeStyle(lineWidth: 2, dash: [5, 3]))
                            .allowsHitTesting(false)
                        }
                        Circle()
                            .fill(.tint)
                            .overlay { Circle().strokeBorder(.background, lineWidth: 2) }
                            .frame(width: 14, height: 14)
                            .padding(6)
                            .contentShape(Circle())
                            .gesture(
                                DragGesture(minimumDistance: 3, coordinateSpace: .named(space))
                                    .updating($location) { value, state, _ in state = proxy.leading(value.location, direction: direction) }
                                    .onEnded { value in
                                        let point = proxy.leading(value.location, direction: direction)
                                        interaction.connect(vertex, to: proxy.vertex(at: point))
                                    }
                            )
                            .position(origin)
                    }
                }
            }
        #endif
    }
#endif
