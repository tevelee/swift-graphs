#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagram {
        /// Toggles individual vertices. Replaces the initializer's single selection.
        /// With `marquee` enabled, dragging the background replaces the set with
        /// vertices whose frames overlap the rectangle. On tvOS only taps apply.
        public func vertexSelection(_ selection: Binding<Set<Vertex>>, marquee: Bool = false) -> Self {
            var result = self
            result.interaction.vertexSelection = nil
            result.interaction.multiple = selection
            result.interaction.marquee = marquee
            return result
        }

        /// Toggles one edge independently of the vertex selection.
        /// Equal edge descriptors share a selection, including repeated inline edges.
        public func edgeSelection(_ selection: Binding<Edge?>) -> Self where Edge: Equatable {
            var result = self
            result.interaction.edgeSelected = { selection.wrappedValue == $0 }
            result.interaction.toggleEdge = { selection.wrappedValue = selection.wrappedValue == $0 ? nil : $0 }
            return result
        }

        /// Performs an action after any vertex selection change, including keyboard activation.
        public func onVertexTap(perform action: @escaping (Vertex) -> Void) -> Self {
            var result = self
            result.interaction.vertices.tap = action
            return result
        }

        /// Performs an action on the tapped edge after any edge selection change.
        public func onEdgeTap(perform action: @escaping (Edge) -> Void) -> Self {
            var result = self
            result.interaction.edges.tap = action
            return result
        }

        /// Binds keyboard or remote focus to a vertex. Selection and focus are independent.
        /// Use a selection binding, a tap action, or a focusable vertex label.
        public func focusedVertex(_ focus: FocusState<Vertex?>.Binding) -> Self {
            var result = self
            result.interaction.focus = focus
            return result
        }

        #if !os(watchOS)
            /// Supplies a context menu for a vertex.
            public func vertexContextMenu<Menu: View>(@ViewBuilder _ menu: @escaping (Vertex) -> Menu) -> Self {
                var result = self
                result.interaction.vertices.menu = { AnyView(menu($0)) }
                return result
            }

            /// Supplies a context menu along each edge's route.
            public func edgeContextMenu<Menu: View>(@ViewBuilder _ menu: @escaping (Edge) -> Menu) -> Self {
                var result = self
                result.interaction.edges.menu = { AnyView(menu($0)) }
                return result
            }
        #endif

        #if !os(tvOS) && !os(watchOS)
            /// Reports when the pointer enters or leaves a vertex.
            public func onVertexHover(perform action: @escaping (Vertex, Bool) -> Void) -> Self {
                var result = self
                result.interaction.vertices.hover = action
                return result
            }

            /// Reports when the pointer enters or leaves an edge's route.
            public func onEdgeHover(perform action: @escaping (Edge, Bool) -> Void) -> Self {
                var result = self
                result.interaction.edges.hover = action
                return result
            }
        #endif
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    @MainActor
    struct GraphInteraction<Vertex: Hashable, Edge> {
        var vertexSelection: Binding<Vertex?>?
        var multiple: Binding<Set<Vertex>>?
        var marquee = false
        var edgeSelected: ((Edge) -> Bool)?
        var toggleEdge: ((Edge) -> Void)?
        var vertices = Actions<Vertex>()
        var edges = Actions<Edge>()
        var focus: FocusState<Vertex?>.Binding?
        #if !os(tvOS)
            var offsets: Binding<[Vertex: CGSize]>?
            var pinned: Set<Vertex> = []
            var dragChanged: ((Vertex, DragGesture.Value) -> Void)?
            var dragEnded: ((Vertex, DragGesture.Value) -> Void)?
            var connection: ((Vertex, Vertex) -> Void)?
            var reconnection: ((Edge, GraphEdgeEndpoint, Vertex) -> Void)?
            var gridSpacing: CGFloat?
            var alignmentTolerance: CGFloat?
        #endif

        func isSelected(_ vertex: Vertex) -> Bool {
            multiple?.wrappedValue.contains(vertex) ?? (vertexSelection?.wrappedValue == vertex)
        }

        func isEdgeSelected(_ edge: Edge) -> Bool {
            edgeSelected?(edge) == true
        }

        func tapVertex(_ vertex: Vertex) {
            if let multiple {
                multiple.wrappedValue.formSymmetricDifference([vertex])
            } else if let vertexSelection {
                vertexSelection.wrappedValue = isSelected(vertex) ? nil : vertex
            }
            vertices.tap?(vertex)
        }

        func tapEdge(_ edge: Edge) {
            toggleEdge?(edge)
            edges.tap?(edge)
        }

        @ViewBuilder
        func vertex(_ vertex: Vertex, @ViewBuilder label: () -> some View) -> some View {
            let content = Group {
                if vertexSelection != nil || multiple != nil || vertices.tap != nil {
                    Button {
                        tapVertex(vertex)
                    } label: {
                        label()
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected(vertex) ? .isSelected : [])
                } else {
                    ZStack { label() }
                }
            }
            .modifier(vertices.modifier(for: vertex))
            if let focus {
                content.focused(focus, equals: vertex)
            } else {
                content
            }
        }

        @ViewBuilder
        func edge(_ edge: Edge, path: Path, @ViewBuilder label: () -> some View) -> some View {
            if toggleEdge != nil || edges.tap != nil || edges.menu != nil || edges.hover != nil {
                // Each edge receives the whole canvas. Only its route should intercept a tap.
                let hitArea = path.strokedPath(StrokeStyle(lineWidth: 18, lineCap: .round, lineJoin: .round))
                Group {
                    if toggleEdge != nil || edges.tap != nil {
                        Button {
                            tapEdge(edge)
                        } label: {
                            label().contentShape(hitArea)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isEdgeSelected(edge) ? .isSelected : [])
                    } else {
                        label()
                    }
                }
                .contentShape(hitArea)
                .modifier(edges.modifier(for: edge))
            } else {
                label()
            }
        }

        struct Actions<Descriptor> {
            var tap: ((Descriptor) -> Void)?
            var menu: ((Descriptor) -> AnyView)?
            var hover: ((Descriptor, Bool) -> Void)?

            @MainActor
            func modifier(for descriptor: Descriptor) -> some ViewModifier {
                Interactions(descriptor: descriptor, actions: self)
            }

            private struct Interactions: ViewModifier {
                let descriptor: Descriptor
                let actions: Actions

                func body(content: Content) -> some View {
                    #if !os(watchOS)
                        if let menu = actions.menu {
                            hovering(content).contextMenu { menu(descriptor) }
                        } else {
                            hovering(content)
                        }
                    #else
                        content
                    #endif
                }

                @ViewBuilder
                private func hovering(_ content: Content) -> some View {
                    #if !os(tvOS) && !os(watchOS)
                        if let hover = actions.hover {
                            content.onHover { hover(descriptor, $0) }
                        } else {
                            content
                        }
                    #else
                        content
                    #endif
                }
            }
        }
    }
#endif
