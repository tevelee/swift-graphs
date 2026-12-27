#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct ComplementIncomingTests {
        @Test func incomingEdgesUseTheDirectionOfTheMissingPair() {
            let blocked = InlineGraph(vertices: [0, 1, 2], edges: [(0, 1), (0, 1), (1, 1)])
            let allowed = blocked.complement()
            #expect(Array(allowed.incomingEdges(of: 1)) == [.init(source: 2, destination: 1)])
            #expect(Array(allowed.predecessors(of: 1)) == [2])
            #expect(Array(allowed.reversed().adjacentVertices(of: 1)) == [2])
            #expect(allowed.inDegree(of: 1) == 1)
            #expect(allowed.degree(of: 1) == 3)
            #expect(allowed.inDegree(of: 9) == 0)
        }

        private final class Blocked: VertexListGraph, EdgeLookupGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = SimpleEdge<Int>

            private var input = [3, 1, 3, 0, 2, 2, 4].makeIterator()
            var listings = 0
            var pulls = 0
            var sources: [Int] = []

            func vertices() -> AnyIterator<Int> {
                listings += 1
                return AnyIterator {
                    self.pulls += 1
                    return self.input.next()
                }
            }

            var vertexCount: Int { 5 }

            func edge(from source: Int, to destination: Int) -> EdgeDescriptor? {
                sources.append(source)
                return source == 3 && destination == 0 ? .init(source: source, destination: destination) : nil
            }
        }

        @Test func aSingleListingSuppliesSourcesOnBothSidesOfTheDestination() {
            let blocked = Blocked()
            let incoming = blocked.complement().incomingEdges(of: 0)
            #expect(blocked.listings == 0)
            var cursor = incoming.makeIterator()
            #expect(cursor.next() == .init(source: 1, destination: 0))
            #expect(blocked.pulls == 4 && blocked.sources == [3, 1])
            #expect(IteratorSequence(cursor).map(\.source) == [2, 4])
            #expect(blocked.listings == 1 && blocked.sources == [3, 1, 2, 4])
        }

        @Test func missingDestinationSkipsEveryLookup() {
            let blocked = Blocked()
            #expect(blocked.complement().inDegree(of: 9) == 0)
            #expect(blocked.listings == 1 && blocked.sources.isEmpty)
        }
    }
#endif
