#if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
    /// Reuse a descriptor only after releasing both of its endpoints.
    /// The pair is optional so a live vertex can itself be nil.
    @usableFromInline
    struct EdgeSlots<Vertex> {
        @usableFromInline typealias Endpoints = (source: Vertex, destination: Vertex)
        @usableFromInline var records: [Endpoints?] = []
        @usableFromInline var free: [Int] = []

        @inlinable init() {}

        @inlinable var count: Int { records.count - free.count }

        @inlinable subscript(id: Int) -> Endpoints? {
            records.indices.contains(id) ? records[id] : nil
        }

        @inlinable mutating func insert(from source: Vertex, to destination: Vertex) -> Int {
            if let id = free.popLast() {
                records[id] = (source, destination)
                return id
            }
            records.append((source, destination))
            return records.count - 1
        }

        @inlinable mutating func remove(_ id: Int) -> Endpoints? {
            guard let previous = self[id] else { return nil }
            records[id] = nil
            free.append(id)
            return previous
        }
    }

    extension EdgeSlots: Sendable where Vertex: Sendable {}
#endif
