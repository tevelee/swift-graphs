// Both BFS levels and topological order finalize a vertex's count before
// forwarding it. Parallel edges contribute once per occurrence.
@inlinable
func countRoutes<Vertex: Hashable, Count: Numeric>(
    from source: Vertex,
    to destination: Vertex,
    as type: Count.Type,
    propagate: (_ add: (Vertex, Vertex) -> Void) -> Bool
) -> Count? {
    func checked<Integer: FixedWidthInteger>(_ type: Integer.Type) -> Count? {
        // Zero means unreachable. A nil label means the count no longer fits.
        // Another branch may still reach the requested goal with a small count.
        var counts = DictionaryPropertyMap<Vertex, Integer?>(defaultValue: 0)
        counts[source] = 1
        func add(_ contribution: Integer?, to count: inout Integer?) {
            guard let previous = count, let contribution else {
                count = nil
                return
            }
            let (total, overflow) = previous.addingReportingOverflow(contribution)
            count = overflow ? nil : total
        }
        let complete = propagate { from, to in add(counts[from], to: &counts[to]) }
        guard complete, let result = counts[destination] else { return nil }
        return result as? Count
    }

    // Open the integer type once per query, outside the edge loop.
    if let integer = type as? any FixedWidthInteger.Type { return checked(integer) }
    var counts = DictionaryPropertyMap<Vertex, Count>(defaultValue: 0)
    counts[source] = 1
    let complete = propagate { from, to in counts[to] += counts[from] }
    return complete ? counts[destination] : nil
}
