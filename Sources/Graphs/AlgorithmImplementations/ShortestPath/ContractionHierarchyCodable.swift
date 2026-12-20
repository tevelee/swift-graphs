#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING

    // Version 2 could exhaust an incidence row while scoring a vertex, leaving
    // no record of a required shortcut. Only reuse shortcuts built from captured rows.
    private let hierarchySnapshotVersion = 3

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
        }

        // Earlier snapshots may omit required shortcuts or include a shortcut through its own endpoint.
        fileprivate let version: Int?

        /// Contraction levels for all vertices.
        public let vertexLevels: [VertexLevel]
        /// All shortcut edges added during preprocessing.
        public let shortcuts: [EncodedShortcut]
    }

    // MARK: - ContractionHierarchy ↔ Snapshot

    extension ContractionHierarchy where G.VertexDescriptor: Codable, EdgeWeight.Distance: Codable {

        /// Creates a serializable snapshot of the preprocessed hierarchy.
        ///
        /// Encode the snapshot with any `Encoder`, store it, and later restore via
        /// `ContractionHierarchy.restore(from:graph:weight:)`. The graph and weight
        /// function are not part of the snapshot — re-supply them at restore time.
        /// An interrupted hierarchy produces an empty, unversioned snapshot.
        /// Restoring it recomputes the hierarchy from the supplied graph.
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

        /// Restores a `ContractionHierarchy` from a previously created snapshot.
        /// Restoration reads the vertex list and each outgoing row once to capture
        /// original edges and costs. Supply a fresh traversal of the same graph.
        /// Earlier snapshots, including version 2, may lack required shortcuts.
        /// Restoration rebuilds those hierarchies in the saved contraction order.
        /// Save the restored hierarchy with `snapshot()` to avoid repeating that work.
        ///
        /// - Parameters:
        ///   - snapshot: The snapshot produced by `snapshot()` and decoded from storage.
        ///   - graph: The original graph (must be the same graph used during preprocessing).
        ///   - weight: The edge weight function used during preprocessing.
        /// - Returns: A hierarchy for repeated queries. If restoration was cancelled,
        ///   queries return `nil` even when issued later from another task.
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
            guard snapshot.version == hierarchySnapshotVersion,
                vertexLevel.count == input.vertices.count,
                input.vertices.allSatisfy({ !cancellation.hasRunOut && vertexLevel[$0] != nil })
            else {
                return prepare(input: input, vertexRank: { vertexLevel[$0, default: 0] })
            }

            var shortcuts: [Vertex: [Shortcut]] = [:]
            var shortcutsByTarget: [Vertex: [IncomingShortcut]] = [:]
            var shortcutLookup: [Pair<Vertex, Vertex>: Shortcut] = [:]

            shortcuts.reserveCapacity(rowCount)
            shortcutsByTarget.reserveCapacity(rowCount)
            shortcutLookup.reserveCapacity(snapshot.shortcuts.count)

            cancellation.forEach(snapshot.shortcuts) { entry in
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
