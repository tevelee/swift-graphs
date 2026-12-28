protocol DirectRowInput {
    static var retainsCursor: Bool { get }
}

// Independent single-pass producers can all be interrupted at the same vertex.
// Keep their cursors only while that vertex is in the cache.
@usableFromInline
struct UnfinishedRows<Vertex, Edge> {
    @usableFromInline var outgoing: (() -> [Edge])?
    @usableFromInline var incoming: (() -> [Edge])?
    @usableFromInline var adjacent: (() -> [Vertex])?

    var isEmpty: Bool { outgoing == nil && incoming == nil && adjacent == nil }
}

extension MemoizedGraph.Cache {
    @usableFromInline
    func collect<Input: Sequence, Value>(
        at vertex: Base.VertexDescriptor,
        revision: UInt,
        in direction: WritableKeyPath<UnfinishedRows<Base.VertexDescriptor, Base.EdgeDescriptor>, (() -> [Value])?>,
        reading input: @autoclosure () -> Input,
        convert: @escaping ([Input.Element]) -> [Value]
    ) -> [Value] {
        guard capacity != 0, (Input.self as? any DirectRowInput.Type)?.retainsCursor == true else {
            return convert(Array(input()))
        }
        let saved = unfinished.isEmpty ? nil : unfinished[vertex]?[keyPath: direction]
        guard !Task.isCancelled else { return [] }
        let resume: () -> [Value]
        if let saved {
            resume = saved
        } else {
            let prefix = IncidencePrefix.memoizing(input())
            resume = {
                while !Task.isCancelled, prefix.element(at: prefix.values.count) != nil {}
                return Task.isCancelled ? [] : convert(prefix.values)
            }
        }
        let result = resume()
        guard revision == self.revision, saved != nil || Task.isCancelled else { return result }
        var rows = unfinished[vertex] ?? UnfinishedRows()
        rows[keyPath: direction] = Task.isCancelled ? resume : nil
        guard revision == self.revision else { return result }
        touch(vertex)
        store(rows.isEmpty ? nil : rows, at: vertex, in: \.unfinished, revision: revision)
        return result
    }
}
