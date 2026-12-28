protocol DirectRowInput {
    static var retainsCursor: Bool { get }
}

// Independent single-pass producers can all be interrupted at the same vertex.
// Keep their cursors only while that vertex is in the cache.
@usableFromInline
struct UnfinishedRows<Vertex, Edge> {
    @usableFromInline var outgoing: ((GraphCancellation) -> [Edge])?
    @usableFromInline var incoming: ((GraphCancellation) -> [Edge])?
    @usableFromInline var adjacent: ((GraphCancellation) -> [Vertex])?

    var isEmpty: Bool { outgoing == nil && incoming == nil && adjacent == nil }
}

extension MemoizedGraph.Cache {
    @usableFromInline
    func collect<Input: Sequence, Value>(
        at vertex: Base.VertexDescriptor,
        revision: UInt,
        policy: GraphCancellation,
        in direction: WritableKeyPath<UnfinishedRows<Base.VertexDescriptor, Base.EdgeDescriptor>, ((GraphCancellation) -> [Value])?>,
        reading input: @autoclosure () -> Input,
        convert: @escaping ([Input.Element]) -> [Value]
    ) -> [Value] {
        if cancellation.enabled, capacity == 0 || (Input.self as? any DirectRowInput.Type)?.retainsCursor != true {
            return convert(Array(input()))
        }
        let saved = unfinished.isEmpty ? nil : unfinished[vertex]?[keyPath: direction]
        guard !policy.hasRunOut else { return [] }
        let resume: (GraphCancellation) -> [Value]
        if let saved {
            resume = saved
        } else if !policy.enabled || inputChecksCancellation {
            return convert(Array(input()))
        } else if !cancellation.enabled {
            resume = directReader(input(), convert: convert)
        } else {
            let prefix = IncidencePrefix.memoizing(input())
            resume = { _ in
                while !Task.isCancelled, prefix.element(at: prefix.values.count) != nil {}
                return Task.isCancelled ? [] : convert(prefix.values)
            }
        }
        let result = resume(policy)
        guard capacity != 0, revision == self.revision, saved != nil || policy.hasRunOut else { return result }
        var rows = unfinished[vertex] ?? UnfinishedRows()
        rows[keyPath: direction] = policy.hasRunOut ? resume : nil
        guard revision == self.revision else { return result }
        touch(vertex)
        store(rows.isEmpty ? nil : rows, at: vertex, in: \.unfinished, revision: revision)
        return result
    }
}

// A cache created outside withTaskCancellation has two kinds of readers.
// Decide at each attempt whether to stop, even if the previous reader was
// cancelled before it could construct an iterator.
private func directReader<Input: Sequence, Value>(
    _ input: Input,
    convert: @escaping ([Input.Element]) -> [Value]
) -> (GraphCancellation) -> [Value] {
    if Input.self == [Input.Element].self { return { _ in convert(Array(input)) } }
    var pending: Input? = input
    var iterator: Input.Iterator?
    var values: [Input.Element] = []
    return { policy in
        if let source = pending, !policy.hasRunOut {
            pending = nil
            iterator = source.makeIterator()
        }
        while !policy.hasRunOut {
            guard let element = iterator?.next() else {
                iterator = nil
                break
            }
            values.append(element)
        }
        return policy.hasRunOut ? [] : convert(values)
    }
}
