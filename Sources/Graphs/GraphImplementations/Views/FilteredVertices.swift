extension FilteredGraphView: VertexListGraph where Base: VertexListGraph {
    public struct Vertices: Sequence {
        @usableFromInline var cancellation = GraphCancellation(Base.self)
        @usableFromInline
        let baseVertices: Base.Vertices?
        @usableFromInline
        var retained: IndexingIterator<[VertexDescriptor]>?
        @usableFromInline
        let predicate: (Base.VertexDescriptor) -> Bool

        @inlinable
        init(baseVertices: Base.Vertices, predicate: @escaping (Base.VertexDescriptor) -> Bool) {
            self.baseVertices = baseVertices
            self.predicate = predicate
        }
        @inlinable
        init(retained: [VertexDescriptor], predicate: @escaping (VertexDescriptor) -> Bool) {
            self.retained = retained.makeIterator()
            baseVertices = nil
            self.predicate = predicate
        }

        @inlinable
        public func makeIterator() -> Iterator {
            Iterator(baseIterator: baseVertices?.makeIterator(), retained: retained, predicate: predicate, cancellation: cancellation)
        }

        // `contains(_:)` asks for this shortcut before it filters every vertex, so a hashed base stays fast behind the view.
        @inlinable
        public func _customContainsEquatableElement(_ element: Base.VertexDescriptor) -> Bool? {
            storedVertexMembership(element, in: self, cancellation: cancellation)
        }

        public struct Iterator: IteratorProtocol {
            @usableFromInline var baseIterator: Base.Vertices.Iterator?
            @usableFromInline var retained: IndexingIterator<[VertexDescriptor]>?
            @usableFromInline let predicate: (Base.VertexDescriptor) -> Bool
            @usableFromInline let cancellation: GraphCancellation

            @inlinable
            init(
                baseIterator: Base.Vertices.Iterator?,
                retained: IndexingIterator<[VertexDescriptor]>?,
                predicate: @escaping (VertexDescriptor) -> Bool,
                cancellation: GraphCancellation
            ) {
                self.cancellation = cancellation
                self.baseIterator = baseIterator
                self.retained = retained
                self.predicate = predicate
            }

            @inlinable
            public mutating func next() -> Base.VertexDescriptor? {
                // A cancelled predicate can leave the underlying cursor ready for another task.
                guard let vertex = advance() else {
                    retained = nil
                    baseIterator = nil
                    return nil
                }
                return vertex
            }

            @inlinable
            mutating func advance() -> Base.VertexDescriptor? {
                while !cancellation.hasRunOut, let v = retained?.next() ?? baseIterator?.next(), !cancellation.hasRunOut {
                    if predicate(v) { return cancellation.hasRunOut ? nil : v }
                }
                return nil
            }
        }
    }
    @inlinable
    public func vertices() -> Vertices {
        var listing =
            inputs?.vertices.map { Vertices(retained: $0, predicate: includeVertex) }
            ?? Vertices(baseVertices: inputs?.suppliedVertices(base) ?? base.vertices(), predicate: includeVertex)
        listing.cancellation = cancellation
        return listing
    }

    @inlinable
    public var vertexCount: Int { cancellation.readCount(vertices().count) ?? 0 }
}
