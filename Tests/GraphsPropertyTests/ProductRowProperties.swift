#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct ProductRowProperties {
        // A saved row can outlive an edge. Each slot is absent, removed or
        // present. The fourth slot repeats the first neighbor with a new edge.
        private final class Factor: BidirectionalGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            let neighbors: [Int?]
            let incoming: Bool
            var opened = 0
            var checked = 0

            init(_ code: Int, incoming: Bool) {
                self.incoming = incoming
                var row: [Int?] = []
                var remaining = code
                for neighbor in [1, 2, 3, 1] {
                    switch remaining % 3 {
                        case 1: row.append(nil)
                        case 2: row.append(neighbor)
                        default: break
                    }
                    remaining /= 3
                }
                neighbors = row
            }

            func outgoingEdges(of vertex: Int) -> Range<Int> {
                opened += 1
                return neighbors.indices
            }

            func incomingEdges(of vertex: Int) -> Range<Int> {
                opened += 1
                return neighbors.indices
            }

            func source(of edge: Int) -> Int? {
                checked += 1
                return incoming ? neighbors[edge] : 0
            }

            func destination(of edge: Int) -> Int? {
                checked += 1
                return incoming ? 0 : neighbors[edge]
            }
        }

        @Test func tensorRowsMatchEverySurvivingPair() {
            for incoming in [false, true] {
                for a in 0 ..< 81 {
                    for b in 0 ..< 81 {
                        let left = Factor(a, incoming: incoming)
                        let right = Factor(b, incoming: incoming)
                        let product = left.products(with: right).tensor()
                        let x = left.neighbors.compactMap { $0 }
                        let y = right.neighbors.compactMap { $0 }
                        let expected = x.flatMap { u in y.map { Pair(u, $0) } }
                        let origin = Pair(0, 0)
                        let actual =
                            incoming
                            ? product.incomingEdges(of: origin).map(\.source)
                            : product.outgoingEdges(of: origin).map(\.destination)
                        let first = left.neighbors.firstIndex { $0 != nil }
                        let limit = y.isEmpty ? first.map { $0 + 1 } : nil
                        guard actual == expected, left.opened == 1, right.opened == (x.isEmpty ? 0 : 1),
                            left.checked <= (limit ?? left.neighbors.count)
                        else {
                            let context = "Tensor rows \(a) and \(b), incoming \(incoming)"
                            let work = "right opens \(right.opened), left checks \(left.checked)"
                            Issue.record("\(context), \(work), got \(actual), expected \(expected)")
                            return
                        }

                        // Strong products also emit both single-coordinate rows, even
                        // when there are no simultaneous moves.
                        let strong = left.products(with: right).strong()
                        let moves =
                            incoming
                            ? strong.incomingEdges(of: origin).map(\.source)
                            : strong.outgoingEdges(of: origin).map(\.destination)
                        let singles = x.map { Pair($0, 0) } + y.map { Pair(0, $0) }
                        guard moves == singles + expected else {
                            let context = "Strong rows \(a) and \(b), incoming \(incoming)"
                            Issue.record("\(context), got \(moves), expected \(singles + expected)")
                            return
                        }
                    }
                }
            }
        }
    }
#endif
