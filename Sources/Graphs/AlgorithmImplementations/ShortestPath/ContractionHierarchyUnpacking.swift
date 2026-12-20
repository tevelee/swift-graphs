#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING

    extension ContractionHierarchy {

        // MARK: - Path Building

        /// Builds the final unpacked path through the meeting vertex using forward and backward predecessor maps.
        func buildPath(
            from source: Vertex,
            to destination: Vertex,
            meetingVertex: Vertex,
            fwdPred: [Vertex: CHEdge],
            bwdPred: [Vertex: CHEdge]
        ) -> Path<Vertex, Edge>? {
            var edges: [Int] = []

            // Forward half: source → meetingVertex
            buildForwardEdges(to: meetingVertex, from: source, pred: fwdPred, into: &edges)
            guard !input.cancellation.hasRunOut else { return nil }

            // Backward half: meetingVertex → destination
            buildBackwardEdges(from: meetingVertex, to: destination, pred: bwdPred, into: &edges)
            guard !input.cancellation.hasRunOut else { return nil }

            // The two upward searches can overlap inside unpacked shortcuts.
            // Any loop on a shortest nonnegative route has zero cost.
            var vertices = [source]
            var positions = [source: 0]
            var route: [Edge] = []
            for offset in edges {
                guard !input.cancellation.hasRunOut else { return nil }
                let arc = input.arcs[offset]
                guard arc.source == vertices.last, !input.cancellation.hasRunOut else { return nil }
                let next = arc.target
                if let index = positions[next] {
                    while route.count > index {
                        guard !input.cancellation.hasRunOut else { return nil }
                        positions[vertices.removeLast()] = nil
                        route.removeLast()
                    }
                } else {
                    positions[next] = vertices.count
                    vertices.append(next)
                    route.append(arc.edge)
                }
            }
            // Descriptor equality itself can cancel the current task.
            guard !input.cancellation.hasRunOut, vertices.last == destination, !input.cancellation.hasRunOut else { return nil }
            return Path(source: source, destination: destination, vertices: vertices, edges: route)
        }

        // MARK: - Forward Half

        /// Walks forward predecessor map from `current` back to `source`, collecting unpacked original edges.
        private func buildForwardEdges(
            to current: Vertex,
            from source: Vertex,
            pred: [Vertex: CHEdge],
            into result: inout [Int]
        ) {
            // Collect the forward chain by walking back from meetingVertex to source
            var chain: [CHEdge] = []
            var v = current
            while !input.cancellation.hasRunOut, v != source {
                guard !input.cancellation.hasRunOut, let chEdge = pred[v] else { return }
                chain.append(chEdge)
                switch chEdge {
                    case .original(let e):
                        v = input.arcs[e].source
                    case .shortcut(let from, _):
                        v = from
                }
            }
            // Reverse chain to get source→meetingVertex order, then unpack each
            for chEdge in chain.reversed() {
                guard !input.cancellation.hasRunOut else { return }
                switch chEdge {
                    case .original(let e):
                        result.append(e)
                    case .shortcut(let from, let sc):
                        unpackShortcutEdge(from: from, to: sc.target, via: sc.via, into: &result)
                }
            }
        }

        // MARK: - Backward Half

        /// Walks backward predecessor map forward from `current` to `destination`, collecting unpacked edges.
        private func buildBackwardEdges(
            from current: Vertex,
            to destination: Vertex,
            pred: [Vertex: CHEdge],
            into result: inout [Int]
        ) {
            var v = current
            while !input.cancellation.hasRunOut, v != destination {
                guard !input.cancellation.hasRunOut, let chEdge = pred[v] else { return }
                switch chEdge {
                    case .original(let e):
                        result.append(e)
                        v = input.arcs[e].target
                    case .shortcut(_, let sc):
                        // sc.target is the next vertex in the path toward destination
                        unpackShortcutEdge(from: v, to: sc.target, via: sc.via, into: &result)
                        v = sc.target
                }
            }
        }

        // MARK: - Shortcut Unpacking

        /// Expands shortcut halves in travel order. Each nested shortcut was created
        /// before either endpoint was contracted, so its intermediate vertex has lower rank.
        private func unpackShortcutEdge(from u: Vertex, to w: Vertex, via: Vertex, into result: inout [Int]) {
            var segments = [(via, w), (u, via)]
            while !input.cancellation.hasRunOut, let (source, target) = segments.popLast() {
                if let shortcut = shortcutLookup[Pair(source, target)] {
                    segments.append((shortcut.via, target))
                    segments.append((source, shortcut.via))
                } else if let edge = input.cheapestArc(from: source, to: target) {
                    result.append(edge)
                }
            }
        }
    }

#endif
