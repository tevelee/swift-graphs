// Strategies that already enumerate every vertex can reuse the outer source
// listing. Streaming searches such as BFS still read just one source at a time.
protocol RowListingStrategy {
    associatedtype RowVertex
    func sharingListing(_ vertices: [RowVertex]) -> Self
}

extension ObservedAlgorithm: RowListingStrategy where Base: RowListingStrategy {
    func sharingListing(_ vertices: [Base.RowVertex]) -> Self {
        .init(base: base.sharingListing(vertices), observation: observation)
    }
}

// Open the strategy without requiring constrained existential casts.
// Keep the listing lazy for strategies that stream one source at a time.
func rowListingBinding<Strategy, Vertex>(for strategy: Strategy, of _: Vertex.Type) -> (([Vertex]) -> Strategy)? {
    func prepare<S: RowListingStrategy>(_ value: S) -> (([Vertex]) -> Strategy)? {
        value.sharingListing as? ([Vertex]) -> Strategy
    }
    guard let shared = strategy as? any RowListingStrategy else { return nil }
    return prepare(shared)
}

@usableFromInline
struct RowSources<G: VertexListGraph, Strategy, Row>: Sequence {
    let graph: G
    let strategy: Strategy
    let row: (Strategy, G.VertexDescriptor) -> Row

    @usableFromInline
    init(_ graph: G, using strategy: Strategy, row: @escaping (Strategy, G.VertexDescriptor) -> Row) {
        self.graph = graph
        self.strategy = strategy
        self.row = row
    }

    @usableFromInline
    struct Iterator: IteratorProtocol {
        typealias Vertex = G.VertexDescriptor
        let rows: RowSources
        var strategy: Strategy
        var sources: G.Vertices.Iterator?
        var listing: IndexingIterator<[Vertex]>?
        let cancellation = GraphCancellation(G.self)

        @usableFromInline
        mutating func next() -> Row? {
            guard !cancellation.hasRunOut else { return nil }
            if sources == nil && listing == nil {
                if let bind = rowListingBinding(for: strategy, of: Vertex.self) {
                    let vertices = cancellation.collected(rows.graph.vertices())
                    strategy = bind(vertices)
                    listing = vertices.makeIterator()
                } else {
                    sources = rows.graph.vertices().makeIterator()
                }
            }
            guard !cancellation.hasRunOut, let source = listing?.next() ?? sources?.next(), !cancellation.hasRunOut else { return nil }
            let result = rows.row(strategy, source)
            return cancellation.hasRunOut ? nil : result
        }
    }

    @usableFromInline
    func makeIterator() -> Iterator {
        Iterator(rows: self, strategy: strategy)
    }
}
