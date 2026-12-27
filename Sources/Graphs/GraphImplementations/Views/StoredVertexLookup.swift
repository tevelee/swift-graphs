// A filter can distinguish equal values, such as two spellings of a name.
// Pass it the value from the listing. A Boolean lookup alone cannot recover it.
private protocol StoredVertexLookup: Sequence {
    func containsStored(_ vertex: Element, matching keep: (Element) -> Bool, cancellation: GraphCancellation) -> Bool?
}

extension StoredVertexLookup where Self: Collection, Element: Equatable {
    // These collections list each vertex once and can find its index directly.
    func containsStored(_ vertex: Element, matching keep: (Element) -> Bool, cancellation: GraphCancellation) -> Bool? {
        guard let index = firstIndex(of: vertex), !cancellation.hasRunOut else { return false }
        return keep(self[index])
    }
}

// These listings contain distinct vertices and can check membership without
// a scan. Products can look up stored vertices but may repeat them. A filter
// with a buffered listing can decline the shortcut and fall back to iteration.
@usableFromInline
protocol IndexedVertexListing {}

extension UniqueElements: StoredVertexLookup, IndexedVertexListing {}
extension Set: StoredVertexLookup, IndexedVertexListing {}
extension Dictionary.Keys: StoredVertexLookup, IndexedVertexListing {}
extension Range: StoredVertexLookup, IndexedVertexListing where Bound == Int {}
extension ClosedRange: StoredVertexLookup, IndexedVertexListing where Bound == Int {}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    extension GridGraph.Vertices: StoredVertexLookup, IndexedVertexListing {
        fileprivate func containsStored(_ vertex: GridGraph.Vertex, matching keep: (GridGraph.Vertex) -> Bool, cancellation: GraphCancellation) -> Bool? {
            _customContainsEquatableElement(vertex).map { $0 && keep(vertex) }
        }
    }
#endif

extension FilteredGraphView.Vertices: IndexedVertexListing where Base.Vertices: IndexedVertexListing {}
extension CancellableGraphView.Elements: IndexedVertexListing where Source: IndexedVertexListing {}

extension CancellableGraphView.Elements: StoredVertexLookup where Source: StoredVertexLookup {
    fileprivate func containsStored(_ vertex: Element, matching keep: (Element) -> Bool, cancellation: GraphCancellation) -> Bool? {
        guard let source, !Task.isCancelled else { return false }
        return source.containsStored(vertex, matching: keep, cancellation: cancellation)
    }
}

extension FilteredGraphView.Vertices: StoredVertexLookup where Base.Vertices: StoredVertexLookup {
    fileprivate func containsStored(_ vertex: Element, matching keep: (Element) -> Bool, cancellation: GraphCancellation) -> Bool? {
        baseVertices?.containsStored(
            vertex,
            matching: {
                !cancellation.hasRunOut && predicate($0) && !cancellation.hasRunOut && keep($0)
            },
            cancellation: cancellation
        )
    }
}

// Carry the outer cancellation policy through the lookup. A product can
// visit multiple matching pairs before returning even one visible vertex.
@usableFromInline
func storedVertexMembership<Listing: Sequence>(
    _ vertex: Listing.Element,
    in listing: Listing,
    cancellation: GraphCancellation,
    fallback: @autoclosure () -> Bool? = nil
) -> Bool? {
    guard !cancellation.hasRunOut else { return false }
    guard let stored = listing as? any StoredVertexLookup else { return fallback() }

    func check<S: StoredVertexLookup>(_ source: S) -> Bool? {
        guard let query = vertex as? S.Element else { return nil }
        let found = source.containsStored(query, matching: { _ in true }, cancellation: cancellation)
        return cancellation.hasRunOut ? false : found
    }
    return check(stored)
}

#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    private protocol ProductVertexLookup: StoredVertexLookup where Element == Pair<Left, Right> {
        associatedtype Left: Hashable
        associatedtype Right: Hashable
        var pairs: ProductVertexPairs<Left, Right> { get }
    }

    extension ProductVertexLookup {
        func containsStored(_ vertex: Element, matching keep: (Element) -> Bool, cancellation: GraphCancellation) -> Bool? {
            guard case .factors(let left, let right) = pairs else { return nil }
            guard !right.isEmpty else { return false }

            // Compare each factor once. Replay only matching right coordinates
            // when the left factor lists another equal value.
            var matches: [Right] = []
            for a in cancellation.elements(left) where a == vertex.first {
                guard !cancellation.hasRunOut else { return false }
                if matches.isEmpty {
                    for b in cancellation.elements(right) where b == vertex.second {
                        guard !cancellation.hasRunOut else { return false }
                        if keep(Pair(a, b)) { return true }
                        matches.append(b)
                    }
                    if matches.isEmpty { return false }
                } else {
                    for b in cancellation.elements(matches) where keep(Pair(a, b)) { return true }
                }
            }
            return false
        }
    }

    extension CartesianProductGraph.Vertices: ProductVertexLookup, StoredVertexLookup {}
    extension TensorProductGraph.Vertices: ProductVertexLookup, StoredVertexLookup {}
    extension StrongProductGraph.Vertices: ProductVertexLookup, StoredVertexLookup {}
    extension LexicographicProductGraph.Vertices: ProductVertexLookup, StoredVertexLookup {}
#endif
