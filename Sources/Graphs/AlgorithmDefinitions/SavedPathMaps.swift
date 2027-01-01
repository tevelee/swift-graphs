/// A read-only view of the distances or predecessor edges saved by a single-source search.
///
/// The map shares storage with one table and does not retain the graph. It can cross
/// task boundaries when the vertex and the selected label are both `Sendable`.
/// A map from a cancellation-aware graph checks the task that reads each label.
public struct SavedPathMap<Vertex: Hashable, Label>: PropertyMap {
    // Preserve the original dictionary layout, including an optional edge descriptor.
    @usableFromInline
    enum Storage {
        case labels([Vertex: Label])
        case optionalLabels([Vertex: Label?])
    }

    @usableFromInline let storage: Storage
    @usableFromInline var cancellation = GraphCancellation(enabled: false)

    /// Reads a saved label, returning nil for a missing or interrupted lookup.
    /// - Complexity: O(1) expected time.
    @inlinable
    public subscript(vertex: Vertex) -> Label? {
        guard !cancellation.hasRunOut else { return nil }
        let label: Label?
        switch storage {
            case .labels(let values): label = values[vertex]
            case .optionalLabels(let values): label = values[vertex, default: nil]
        }
        return cancellation.hasRunOut ? nil : label
    }
}

extension SavedPathMap.Storage: Sendable where Vertex: Sendable, Label: Sendable {}
extension SavedPathMap: Sendable where Vertex: Sendable, Label: Sendable {}

extension SingleSourceShortestPaths {
    /// Reads saved distances. A negative cycle invalidates every entry. An unlisted vertex returns nil, distinct from a recorded infinite cost.
    public var distanceMap: SavedPathMap<Vertex, Cost<Weight>> {
        SavedPathMap(storage: .labels(hasNegativeCycle ? [:] : distances))
    }

    /// Reads predecessor edges. A negative cycle invalidates every entry. The root and unreachable vertices have no predecessor.
    public var predecessorMap: SavedPathMap<Vertex, Edge> {
        SavedPathMap(storage: .optionalLabels(hasNegativeCycle ? [:] : predecessors))
    }
}

extension ShortestPathsWithAllPredecessors {
    /// Reads saved costs without enumerating routes. Listed unreachable vertices have
    /// infinite cost. A missing vertex or an interrupted search returns nil.
    public var distanceMap: SavedPathMap<Vertex, Cost<Weight>> {
        SavedPathMap(storage: .labels(distances))
    }

    /// Reads all optimal incoming edges in discovery order, including parallel edges.
    /// Returns nil for a missing entry or an interrupted search.
    public var predecessorMap: SavedPathMap<Vertex, [Edge]> {
        SavedPathMap(storage: .labels(predecessors))
    }
}

extension BoundPaths {
    /// Reads saved costs with the same missing, infinite and interrupted results as `distance(to:)`.
    public var distanceMap: SavedPathMap<Base.VertexDescriptor, Cost<Weight>> {
        SavedPathMap(storage: paths.distanceMap.storage, cancellation: GraphCancellation(Base.self))
    }

    /// Reads saved predecessor edges without reconstructing a path. Returns nil at the source,
    /// for missing predecessors, after a negative cycle or when a cancellable lookup is interrupted.
    public var predecessorMap: SavedPathMap<Base.VertexDescriptor, Base.EdgeDescriptor> {
        SavedPathMap(storage: paths.predecessorMap.storage, cancellation: GraphCancellation(Base.self))
    }
}

extension BoundPathsWithAllPredecessors {
    /// Reads saved costs without reconstructing a route. Missing or cancelled reads return nil.
    public var distanceMap: SavedPathMap<Base.VertexDescriptor, Cost<Weight>> {
        SavedPathMap(storage: saved.distanceMap.storage, cancellation: GraphCancellation(Base.self))
    }

    /// Reads all optimal incoming edges, preserving parallel edges and discovery order.
    /// Missing or cancelled reads return nil.
    public var predecessorMap: SavedPathMap<Base.VertexDescriptor, [Base.EdgeDescriptor]> {
        SavedPathMap(storage: saved.predecessorMap.storage, cancellation: GraphCancellation(Base.self))
    }
}
