#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING

    // Version 2 could exhaust an incidence row while scoring a vertex, leaving
    // no record of a required shortcut. Only reuse shortcuts built from captured rows.
    @usableFromInline
    let hierarchySnapshotVersion = 3

    // MARK: - Snapshot Type

    /// A serializable snapshot of preprocessed contraction hierarchy data.
    ///
    /// Encode with any `Encoder` (e.g. `JSONEncoder`), then restore the full
    /// `ContractionHierarchy` via `ContractionHierarchy.restore(from:graph:weight:)`.
    /// The original graph and weight function are not stored — callers re-supply them.
    public struct ContractionHierarchySnapshot<Vertex: Codable, W: Codable>: Codable {

        /// A single vertex-level entry.
        public struct VertexLevel: Codable {
            /// The vertex descriptor.
            public let vertex: Vertex
            /// The contraction level assigned during preprocessing.
            public let level: Int

            @inlinable
            init(vertex: Vertex, level: Int) {
                self.vertex = vertex
                self.level = level
            }
        }

        /// A single shortcut entry (source, target, weight, via).
        public struct EncodedShortcut: Codable {
            /// The source vertex of the shortcut.
            public let source: Vertex
            /// The destination vertex of the shortcut.
            public let target: Vertex
            /// The total weight of the path this shortcut represents.
            public let weight: W
            /// The contracted vertex this shortcut bypasses.
            public let via: Vertex

            @inlinable
            init(source: Vertex, target: Vertex, weight: W, via: Vertex) {
                self.source = source
                self.target = target
                self.weight = weight
                self.via = via
            }
        }

        // Earlier snapshots may omit required shortcuts or include a shortcut through its own endpoint.
        @usableFromInline let version: Int?

        /// Contraction levels for all vertices.
        public let vertexLevels: [VertexLevel]
        /// All shortcut edges added during preprocessing.
        public let shortcuts: [EncodedShortcut]

        @inlinable
        init(version: Int?, vertexLevels: [VertexLevel], shortcuts: [EncodedShortcut]) {
            self.version = version
            self.vertexLevels = vertexLevels
            self.shortcuts = shortcuts
        }
    }

    extension ContractionHierarchySnapshot.VertexLevel: Sendable where Vertex: Sendable {}
    extension ContractionHierarchySnapshot.EncodedShortcut: Sendable where Vertex: Sendable, W: Sendable {}
    extension ContractionHierarchySnapshot: Sendable where Vertex: Sendable, W: Sendable {}

    // MARK: - ContractionHierarchy ↔ Snapshot

    extension ContractionHierarchy where G.VertexDescriptor: Codable, EdgeWeight.Distance: Codable {

        /// Creates a serializable snapshot of the preprocessed hierarchy.
        ///
        /// Encode the snapshot with any `Encoder`, store it, and later restore via
        /// `ContractionHierarchy.restore(from:graph:weight:)`. The graph and weight
        /// function are not part of the snapshot — re-supply them at restore time.
        /// An interrupted hierarchy produces an empty, unversioned snapshot.
        /// Restoring it recomputes the hierarchy from the supplied graph.
        @inlinable
        public func snapshot() -> ContractionHierarchySnapshot<Vertex, Weight> {
            let levels = vertexLevel.map {
                ContractionHierarchySnapshot<Vertex, Weight>.VertexLevel(vertex: $0.key, level: $0.value)
            }
            let scs = shortcuts.flatMap { source, list in
                list.map {
                    ContractionHierarchySnapshot<Vertex, Weight>.EncodedShortcut(
                        source: source,
                        target: $0.target,
                        weight: $0.weight,
                        via: $0.via
                    )
                }
            }
            return ContractionHierarchySnapshot(version: isComplete ? hierarchySnapshotVersion : nil, vertexLevels: levels, shortcuts: scs)
        }

        // A completed preparation assigns every vertex a distinct position
        // in the contraction order, even when the supplied ranks had ties.
        @inlinable
        static func validOrder(_ levels: [Vertex: Int], input: Input) -> Bool {
            guard levels.count == input.vertices.count else { return false }
            var used = Array(repeating: false, count: levels.count)
            for vertex in input.vertices {
                guard !input.cancellation.hasRunOut, let level = levels[vertex],
                    used.indices.contains(level), !used[level]
                else { return false }
                used[level] = true
            }
            return true
        }

        /// Restores a `ContractionHierarchy` from a previously created snapshot.
        /// Restoration reads the vertex list and each outgoing row once to capture
        /// original edges and costs. Supply a fresh traversal of the same graph.
        /// Earlier snapshots, including version 2, may lack required shortcuts.
        /// Restoration rebuilds those hierarchies in the saved contraction order.
        /// Invalid contraction levels or shortcut segments also trigger a rebuild.
        /// Structural checks do not verify the supplied costs or detect every missing shortcut.
        /// - Complexity: Checking V levels, E original arcs and S shortcuts takes
        ///   expected O(V + E + S) time and O(V + S) temporary space. Rebuilding
        ///   an invalid snapshot also incurs the cost of preparation.
        /// Save the restored hierarchy with `snapshot()` to avoid repeating that work.
        ///
        /// - Parameters:
        ///   - snapshot: The snapshot produced by `snapshot()` and decoded from storage.
        ///   - graph: The original graph (must be the same graph used during preprocessing).
        ///   - weight: The edge weight function used during preprocessing.
        /// - Returns: A hierarchy for repeated queries. If restoration was cancelled,
        ///   queries return `nil` even when issued later from another task.
        @inlinable
        public static func restore(
            from snapshot: ContractionHierarchySnapshot<Vertex, Weight>,
            graph: G,
            weight: CostDefinition<G, EdgeWeight>
        ) -> ContractionHierarchy<G, EdgeWeight> {
            let cancellation = GraphCancellation(G.self)
            var vertexLevel = [Vertex: Int](minimumCapacity: snapshot.vertexLevels.count)
            cancellation.forEach(snapshot.vertexLevels) { entry in
                vertexLevel[entry.vertex] = entry.level
            }

            // Older builds could save an interrupted contraction order as
            // version 3. Check coverage before trusting the shortcut indexes.
            let rowCount = min(vertexLevel.count, snapshot.shortcuts.count)
            let input = Input(graph: graph, weight: weight, estimatedRows: rowCount)
            func rebuild() -> Self {
                prepare(input: input, vertexRank: { vertexLevel[$0, default: 0] })
            }
            guard snapshot.version == hierarchySnapshotVersion, snapshot.vertexLevels.count == vertexLevel.count,
                validOrder(vertexLevel, input: input)
            else { return rebuild() }

            var shortcuts: [Vertex: [Shortcut]] = [:]
            var shortcutsByTarget: [Vertex: [IncomingShortcut]] = [:]
            var shortcutLookup: [Pair<Vertex, Vertex>: Shortcut] = [:]

            shortcuts.reserveCapacity(rowCount)
            shortcutsByTarget.reserveCapacity(rowCount)
            shortcutLookup.reserveCapacity(snapshot.shortcuts.count)

            // Each expansion must descend to an earlier contraction. This
            // also rules out a segment that expands back into itself.
            var segments: Set<Pair<Vertex, Vertex>> = []
            for entry in snapshot.shortcuts {
                guard !cancellation.hasRunOut, let via = vertexLevel[entry.via],
                    let source = vertexLevel[entry.source], let target = vertexLevel[entry.target],
                    source != target, via < source, via < target, entry.weight >= .zero
                else { return rebuild() }
                segments.insert(Pair(entry.source, entry.via))
                segments.insert(Pair(entry.via, entry.target))

                let sc = Shortcut(target: entry.target, weight: entry.weight, via: entry.via)
                shortcuts[entry.source, default: []].append(sc)
                let key = Pair(entry.source, entry.target)
                if shortcutLookup[key].map({ sc.weight < $0.weight }) ?? true {
                    shortcutLookup[key] = sc
                }
                shortcutsByTarget[entry.target, default: []].append(
                    IncomingShortcut(source: entry.source, weight: entry.weight, via: entry.via)
                )
            }

            // Shortcut order in a snapshot is arbitrary. Resolve nested
            // segments first, then check the remaining directed pairs in
            // one pass over the captured arcs without repricing them.
            for pair in shortcutLookup.keys {
                guard !cancellation.hasRunOut else { return rebuild() }
                segments.remove(pair)
            }
            for arc in input.arcs {
                if segments.isEmpty { break }
                guard !cancellation.hasRunOut else { return rebuild() }
                segments.remove(Pair(arc.source, arc.target))
            }
            guard segments.isEmpty else { return rebuild() }

            return ContractionHierarchy(
                input: input,
                vertexLevel: vertexLevel,
                shortcuts: shortcuts,
                shortcutsByTarget: shortcutsByTarget,
                shortcutLookup: shortcutLookup
            )
        }
    }

#endif
