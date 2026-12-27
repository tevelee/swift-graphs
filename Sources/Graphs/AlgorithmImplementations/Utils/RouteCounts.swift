// Both BFS levels and topological order finalize a vertex's count before
// forwarding it. Parallel edges contribute once per occurrence.
@inlinable
func countRoutes<Vertex: Hashable, Count: Numeric>(
    from source: Vertex,
    to destination: Vertex,
    as type: Count.Type,
    cancellation: GraphCancellation,
    propagate: (_ add: (Vertex, Vertex) -> Void) -> Bool
) -> Count? {
    guard !cancellation.hasRunOut else { return nil }

    func total<Number: Numeric>(_ type: Number.Type, adding: @escaping (Number, Number) -> Number?) -> Number? {
        // Zero means unreachable. A nil label means the count no longer fits.
        // Another branch may still reach the requested goal with a small count.
        var counts = DictionaryPropertyMap<Vertex, Number?>(defaultValue: 0)
        counts[source] = 1
        guard !cancellation.hasRunOut else { return nil }

        func add(_ contribution: Number?, to count: inout Number?) {
            // Accessing the destination can cancel before the addition starts.
            guard !cancellation.hasRunOut else { return }
            guard let previous = count, let contribution else {
                count = nil
                return
            }
            count = adding(previous, contribution)
        }

        let complete = propagate { from, to in
            guard let contribution = cancellation.checkedRead(counts[from]) else { return }
            add(contribution, to: &counts[to])
        }
        guard complete, let result = cancellation.checkedRead(counts[destination]) else { return nil }
        return result
    }

    // Open the integer type once per query, outside the edge loop.
    func checked<Integer: FixedWidthInteger>(_ type: Integer.Type) -> Count? {
        total(type, adding: addingRouteCounts) as? Count
    }

    if let integer = type as? any FixedWidthInteger.Type { return checked(integer) }
    return total(type) { $0 + $1 }
}

@inlinable
func addingRouteCounts<Count: FixedWidthInteger>(_ previous: Count, _ contribution: Count) -> Count? {
    let (sum, overflow) = previous.addingReportingOverflow(contribution)
    return overflow ? nil : sum
}
