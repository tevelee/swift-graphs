#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING

    extension ContractionHierarchy {

        // MARK: - Path Building

        /// Builds the final unpacked path through the meeting vertex using forward and backward predecessor maps.
        @inlinable
        func buildPath(
            from source: Vertex,
            to destination: Vertex,
            meetingVertex: Vertex,
            fwdPred: [Vertex: CHEdge],
            bwdPred: [Vertex: CHEdge]?
        ) -> GraphPath<Vertex, Edge>? {
            var edges: [Int] = []

            // Forward half: source → meetingVertex
            buildForwardEdges(to: meetingVertex, from: source, pred: fwdPred, into: &edges)
            guard !input.cancellation.hasRunOut else { return nil }

            // Only the two upward searches can overlap inside unpacked shortcuts.
            // Forward-only queries follow original arcs with strict improvements.
            var positions: [Vertex: Int]?
            if let bwdPred {
                buildBackwardEdges(from: meetingVertex, to: destination, pred: bwdPred, into: &edges)
                guard !input.cancellation.hasRunOut else { return nil }
                positions = Dictionary(minimumCapacity: edges.count + 1)
                positions?[source] = 0
            }

            var vertices = [source]
            vertices.reserveCapacity(edges.count + 1)
            var route: [Edge] = []
            route.reserveCapacity(edges.count)
            for offset in edges {
                guard !input.cancellation.hasRunOut else { return nil }
                let arc = input.arcs[offset]
                guard arc.source == vertices.last, !input.cancellation.hasRunOut else { return nil }
                let next = arc.target
                if let index = positions?.updateValue(vertices.count, forKey: next) {
                    guard !input.cancellation.hasRunOut else { return nil }
                    // Erase the zero-cost loop and retain the first occurrence.
                    positions?[next] = index
                    while route.count > index {
                        guard !input.cancellation.hasRunOut else { return nil }
                        let removed = vertices.removeLast()
                        positions?[removed] = nil
                        route.removeLast()
                    }
                } else {
                    vertices.append(next)
                    route.append(arc.edge)
                }
            }
            // Descriptor equality itself can cancel the current task.
            guard !input.cancellation.hasRunOut, vertices.last == destination, !input.cancellation.hasRunOut else { return nil }
            return GraphPath(source: source, destination: destination, vertices: vertices, edges: route)
        }

        // MARK: - Forward Half

        /// Walks forward predecessor map from `current` back to `source`, collecting unpacked original edges.
        @inlinable
        func buildForwardEdges(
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
        @inlinable
        func buildBackwardEdges(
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
        @inlinable
        func unpackShortcutEdge(from u: Vertex, to w: Vertex, via: Vertex, into result: inout [Int]) {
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
