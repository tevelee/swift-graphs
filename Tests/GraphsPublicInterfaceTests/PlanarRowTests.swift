#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    import Graphs
    import Testing

    struct PlanarRowTests {
        private final class Lines: IncidenceGraph, VertexListGraph {
            struct Service {
                let from: Int
                let to: Int
            }

            let stops: [[Int]]
            var listings = 0
            var rows: [Int] = []
            var links = 0

            init(_ stops: [[Int]]) {
                self.stops = stops
            }

            func vertices() -> [Int] {
                listings += 1
                return Array(stops.indices) + [0]
            }

            func outgoingEdges(of v: Int) -> AnyIterator<Service> {
                rows.append(v)
                var iterator = stops[v].makeIterator()
                return AnyIterator {
                    guard let end = iterator.next() else { return nil }
                    self.links += 1
                    return Service(from: v, to: end)
                }
            }

            func outDegree(of v: Int) -> Int { stops[v].count }
            func source(of edge: Service) -> Int? { edge.from }
            func destination(of edge: Service) -> Int? { edge.to }
        }

        @Test func aRingAndAnIsolateNeedOnePassOverTheRows() throws {
            let stops = [[0, 1, 1, 3], [0, 2], [3], [], []]
            let input = Lines(stops)
            let ring = try #require(input.planarEmbedding().embedding)
            #expect(ring.isValid && ring.vertexCount == 5 && ring.edgeCount == 4)
            #expect(Set(ring.neighbors(of: 0)) == [1, 3])
            #expect(ring.rotationSystem[4]?.isEmpty == true)
            #expect(ring.straightLineDrawing()?.positions.count == 5)
            #expect(input.listings == 1 && input.rows == Array(stops.indices))

            let second = Lines(stops)
            var observed: PlanarEmbedding<Int>?
            typealias Embedding = LeftRightPlanarEmbedding<Lines>
            let strategy = Embedding().observing(Embedding.EventCases.planarFound) { observed = $0 }
            let drawing = second.planarDrawing(using: .chrobakPayne().embedding(using: strategy))
            #expect(observed?.rotationSystem == ring.rotationSystem)
            #expect(drawing?.positions.count == 5)
            #expect(second.listings == 1 && second.rows == Array(stops.indices))
        }

        @Test func tenDistinctLinksProveNonplanarityBeforeTheLastRow() throws {
            let stops = [[0, 1, 1, 2, 3, 4], [0, 2, 3, 4], [3, 4], [4, 0], [1]]
            let input = Lines(stops)
            let proof = try #require(input.planarEmbedding().kuratowskiSubgraph)
            #expect(proof.kind == .k5 && proof.edgeCount == 10)
            #expect(input.rows == [0, 1, 2, 3] && input.links == 13)
            let second = Lines(stops)
            #expect(second.planarDrawing() == nil)
            #expect(second.rows == [0, 1, 2, 3] && second.links == 13)
        }
    }
#endif
